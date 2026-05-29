# Technical Report — Python Syntax Highlighter in Racket

| | |
|---|---|
| **Project** | Syntax Highlighter for a Python Subset (implemented in functional Racket) |
| **Course** | Implementation of Computational Methods |
| **Instructor** | Dr. Katie Brodhead |
| **Author** | [Your Name] |
| **Date** | [Date] |
| **Assignment** | Situated Problem: Part 1 (15% of final course grade) |

---

## 1. Introduction & Scope

This project implements a **syntax highlighter** for a limited subset of **Python**, written entirely in the functional language **Racket** (`#lang racket`). Given any text file containing source code in the supported subset, the program:

1. **reads** the file,
2. **tokenizes** it (lexical analysis),
3. **parses** it with a recursive-descent parser and flags syntax errors,
4. **evaluates** arithmetic / comparison / logical expressions (a small interpreter), and
5. **writes** a self-contained **HTML5 + CSS** file in which every lexical category is color-highlighted, syntax errors are underlined in red, and the value of each top-level expression is shown as a small badge.

The implementation is **purely functional**: there is no `set!`, no mutable state, and no imperative loop anywhere in the source. All data (tokens, environment, AST) is built from immutable lists, and all logic is expressed with recursion and higher-order functions (`map`, `filter`, `foldl`, `apply`). The only side effects are reading the input file and writing the output file.

### Supported subset (closed list)

- **Keywords:** `if`, `elif`, `else`, `while`, `for`, `in`, `def`, `return`, `True`, `False`, `None`, `and`, `or`, `not`, `print`
- **Built-in functions:** `print`, `range`, `len`, `int`, `float`, `str`, `abs`
- **Arithmetic operators:** `+`, `-`, `*`, `/`, `//`, `%`, `**`
- **Comparison operators:** `==`, `!=`, `<`, `<=`, `>`, `>=`
- **Assignment operator:** `=`
- **Logical operators:** `and`, `or`, `not`
- **Delimiters:** `(`, `)`, `[`, `]`, `:`, `,`, `;`
- **Literals:** integers `[0-9]+`, floats `[0-9]+.[0-9]+`, single- or double-quoted single-line strings
- **Comments:** `#` to end of line
- **Identifiers:** `[A-Za-z_][A-Za-z0-9_]*`
- **Whitespace / indentation:** preserved verbatim in the output via `<pre>` (no INDENT/DEDENT logic; indentation is visual only)

---

## 2. Lexical Definition

The lexer (`lexer.rkt`) recognizes one token per lexical category. A **token** is an immutable two-element list `(list type value)`: a category symbol plus the exact source text. Whitespace and newlines are kept as tokens so indentation survives into the HTML.

| Category | Recognition rule (regex-style) | Token type | CSS class | Example |
|---|---|---|---|---|
| Comment | `#[^\n]*` | `'comment` | `.comment` | `# note` |
| String | `'[^'\n]*'` or `"[^"\n]*"` | `'string` | `.string` | `"hello"` |
| Number | `[0-9]+(\.[0-9]+)?` | `'number` | `.number` | `42`, `3.5` |
| Keyword | identifier that is in the keyword set | `'keyword` | `.keyword` | `if`, `def` |
| Built-in | identifier that is in the built-in set | `'builtin` | `.builtin` | `range`, `abs` |
| Identifier | `[A-Za-z_][A-Za-z0-9_]*` (otherwise) | `'identifier` | `.identifier` | `total` |
| Operator | `== != <= >= // **` then `+ - * / % < > = !` | `'operator` | `.operator` | `**`, `<=` |
| Delimiter | one of `( ) [ ] : , ;` | `'delimiter` | `.delimiter` | `(`, `:` |
| Whitespace | `[ \t\r]+` | `'whitespace` | (raw) | `····` |
| Newline | `\n` | `'newline` | (raw) | |
| Error | any character no rule accepts | `'error` | `.error` | `@` |

**Recognition order matters.** The driver tries recognizers in this priority: comment → string → number → identifier → operator → delimiter → whitespace → newline. Two consequences:

- **Two-character operators are matched before one-character ones** (`==` is one token, not two `=`), achieved by testing the 6 two-char operators (`== != <= >= // **`) before the single-char set.
- **Identifiers are classified after being read.** A run of identifier characters is matched first, then checked against the built-in set (so `print`/`range`/`abs` color as built-ins, highlighted distinctly), then the keyword set, otherwise it is an ordinary identifier.

Two subtle cases are handled explicitly: a number consumes a `.` only when **followed by a digit** (so `3.5` is a float but a stray `.` is not silently swallowed), and a string closes on the matching quote, or — for an unterminated string — at a newline or end-of-input, still emitting a `'string` token.

---

## 3. Syntactic Definition

The parser (`parser.rkt`) is a hand-written recursive-descent parser driven by the grammar below. The grammar is already disambiguated by precedence, so each non-terminal maps to one parsing function.

```
program     → statement*
statement   → assignment | expression | comment | funcdef | ifstmt | whilestmt | forstmt
assignment  → identifier "=" expression
funcdef     → "def" identifier "(" params ")" ":" block
params      → ε | identifier ("," identifier)*
ifstmt      → "if" expression ":" block ("elif" expression ":" block)* ("else" ":" block)?
whilestmt   → "while" expression ":" block
forstmt     → "for" identifier "in" expression ":" block
block       → statement+        (grouped by indentation; visual only)

expression  → comparison
comparison  → arith (("==" | "!=" | "<" | "<=" | ">" | ">=") arith)*
arith       → term (("+" | "-") term)*
term        → factor (("*" | "/" | "//" | "%") factor)*
factor      → power
power       → unary ("**" power)?         (right-associative)
unary       → ("-" | "not") unary | primary
primary     → number | string | identifier | funccall | "(" expression ")"
funccall    → identifier "(" args ")"
args        → ε | expression ("," expression)*
```

**Operator precedence (lowest → highest):** `comparison` < `+ -` < `* / // %` < `**` < `unary` < `primary`. This guarantees `3 + 4 * 2 = 11`, `(3 + 4) * 2 = 14`, and `2 ** 3 ** 2 = 512` (right-associative).

### Syntax diagrams (ASCII railroad)

```
expression
  ──▶── comparison ──▶──

comparison
  ──▶── arith ──┬─────────────────────────────────────────────┬──▶──
                │                                             │
                └◀── arith ◀── ("=="|"!="|"<"|"<="|">"|">=") ◀─┘
                                   (zero or more)

arith
  ──▶── term ──┬───────────────────────────────┬──▶──
               │                               │
               └◀── term ◀── ( "+" | "-" ) ◀───┘
                                (zero or more)

term
  ──▶── factor ──┬───────────────────────────────────────────┬──▶──
                 │                                           │
                 └◀── factor ◀── ( "*" | "/" | "//" | "%" ) ◀─┘
                                       (zero or more)

factor
  ──▶── power ──▶──

power           (right-associative: the optional tail recurses on power)
  ──▶── unary ──┬──────────────────────────────┬──▶──
                │                              │
                └──▶── "**" ──▶── power ──▶────┘
                          (optional)

unary
  ──┬──▶── ( "-" | "not" ) ──▶── unary ──┬──▶──
    │                                   │
    └──────────▶── primary ─────────────┘

funcdef
  ──▶── "def" ──▶── identifier ──▶── "(" ──┬──────────────┬──▶── ")" ──▶── ":" ──▶── block ──▶──
                                          │              │
                                          └──▶─ params ──┘
                                              (optional)
```

### Error handling without exceptions

No parsing function ever raises. On a mismatch it returns an **error AST node** `(list 'error message offending-token)`. Each significant token carries its index into the original token stream, so an error node knows exactly which character span to highlight. After parsing, the program walks the AST, collects those indices, and re-tags the corresponding tokens as `'error` for rendering. Recovery happens at the **line boundary**: the parser processes the program one logical line at a time, so one malformed line (e.g. `x = 3 +`) never prevents the remaining lines from being parsed and highlighted.

---

## 4. Design & Architecture

The project is six pure modules plus a thin I/O entry point.

| Module | Responsibility |
|---|---|
| `tokens.rkt` | Token constructor/accessors; the keyword, built-in, operator and delimiter sets; membership predicates. |
| `lexer.rkt` | Tokenization. One recognizer per category; a tail-recursive driver `lex` with an accumulator. |
| `parser.rkt` | Recursive-descent parsing and syntax validation. Produces an AST and the set of error token indices. |
| `evaluator.rkt` | A small interpreter: arithmetic, comparisons, logic, variables, loops, and user-defined functions. |
| `html-writer.rkt` | HTML escaping, per-token `<span>` rendering, the CSS palette, error re-tagging, and result badges. |
| `main.rkt` | The only side-effecting module: reads a file, runs the pipeline, writes the HTML. |

### Data representations

- **Token** — `(list type value)`, e.g. `(list 'number "42")`. Immutable.
- **Significant token (parser-internal)** — `(list orig-index type value)`. The index lets error highlighting point back at the exact original token.
- **Environment** — an immutable association list, e.g. `'(("y" . 30) ("x" . 10))`. Assignment **extends** it with `cons`; it is never mutated. A name lookup uses `assoc`; an unbound name produces an error value.
- **AST node** — a tagged immutable list. Examples: `(num 42)`, `(binop "+" L R)`, `(assign "x" expr lnum)`, `(funcdef "f" ("n") body)`, `(if clauses else)`, `(error "msg" tok)`.
- **Closure** — `(list 'closure params body captured-env)`, created when a `def` is evaluated.

### The lexer→parser→HTML bridge

The parser ignores whitespace, newlines, and comments, but the HTML must highlight the **original** token list. The bridge is the per-token original index: errors carry it, the parser returns the set of error indices, and `html-writer` re-tags exactly those tokens. Result badges are keyed by **line number** (the count of newline tokens before a statement), which both the parser (which segments the program into logical lines) and the renderer (which counts newlines as it folds) agree on without any column arithmetic.

### Color meaning (CSS palette)

The palette is inspired by the VS Code "Dark+" theme, chosen so that categories that the eye must separate quickly get clearly distinct hues, while structurally "quiet" tokens stay muted.

| Category | CSS class | Color | Style | Rationale |
|---|---|---|---|---|
| Keyword | `.keyword` | `#C586C0` (purple) | normal | Control-flow words stand out from data and names. |
| Built-in function | `.builtin` | `#DCDCAA` (soft yellow) | normal | Distinguishes library functions (`range`, `abs`) from user identifiers. |
| Identifier | `.identifier` | `#9CDCFE` (light blue) | normal | Variables/names — the most common token, in a calm blue. |
| Number | `.number` | `#B5CEA8` (green) | normal | Numeric literals read as "data", visually distinct from names. |
| String | `.string` | `#CE9178` (orange) | normal | Text literals pop against the dark background. |
| Operator | `.operator` | `#D4D4D4` (light grey) | normal | Operators are structural glue; kept neutral so operands lead. |
| Comment | `.comment` | `#6A9955` (muted green) | italic | De-emphasized and italicized — clearly "not code". |
| Delimiter | `.delimiter` | `#FFD700` (gold) | normal | Brackets/colons/commas are easy to spot when matching. |
| Syntax error | `.error` | `#F44747` (red) | wavy underline | Mimics an editor's error squiggle; unmistakable. |
| Result badge | `.result` | `#4EC9B0` (teal) | italic, small | An annotation, not source — visually subordinate to the code. |

Page background `#1E1E1E`, default text `#D4D4D4`, monospace font stack `"Consolas", "Monaco", monospace`.

### Functional paradigm decisions

- **No mutation.** There is no `set!`, `set-box!`, `vector-set!`, or mutable hash anywhere. `grep -rn "set!" *.rkt` returns nothing.
- **Immutable data, built with `cons`/`list`/`append`.** The environment grows by `cons`-ing a new binding that **shadows** the old one, so evaluation is referentially transparent.
- **Recursion instead of loops.** There is no `do` and no `for/…`. The lexer driver and the binary-operator parsers use tail recursion (named `let`); statement sequences, blocks, `while`, and `for` are all evaluated by ordinary recursion.
- **Higher-order functions.** `map` evaluates argument lists, `foldr`/`map` build the significant-token list, `filter`/`for-each` drive the batch test runner, and `apply` invokes variadic built-ins (`min`/`max`).
- **Errors as values, not exceptions.** Division by zero, an unbound name, a non-iterable `for`, or exceeding the loop cap all produce an *error value* that flows through the computation and surfaces as a badge — the program never crashes on bad input.

---

## 5. Highlighting Loops & Functions

Loops and function definitions are highlighted using the same token machinery as everything else: their leading words (`def`, `for`, `while`, `if`, `elif`, `else`, `in`, `return`) are in the keyword set, so the lexer tags them `'keyword` and the renderer wraps them in `<span class="keyword">` (purple). The function/loop **names and variables** are identifiers (light blue), built-in calls like `range(...)` are yellow, and the structural `(`, `)`, `:` are gold delimiters.

**Before** (plain source):

```python
def factorial(n):
    if n <= 1:
        return 1
    return n * factorial(n - 1)
```

**After** (conceptual highlighting — see the rendered `outputs/test4.html`):

- `def`, `if`, `return` → **purple** keywords
- `factorial`, `n` → **light-blue** identifiers
- `1` → **green** number
- `<=`, `*`, `-` → **grey** operators
- `(`, `)`, `:` → **gold** delimiters
- and the top-level call `factorial(5)` shows a teal badge ` → 120`.

The parser additionally recognizes the *structure* of these constructs (covered in §3): `def` builds a `funcdef` node whose body is the following indented block; `for`/`while` build loop nodes; `if`/`elif`/`else` build a clause list. This is what lets the interpreter actually execute them (§6).

---

## 6. Interpreter

The evaluator (`evaluator.rkt`) walks the AST with `eval-ast : node env → (list value new-env)`.

- **Precedence & associativity** are already baked into the AST shape by the parser, so evaluation is a straightforward post-order walk. `2 ** 3 ** 2` parses as `(** 2 (** 3 2))` and therefore evaluates right-to-left to `512`.
- **Arithmetic & comparisons.** `+ - * / // % **` and `== != < <= > >=`. Real division (`/`) of `10` by `4` yields the exact `5/2`, which is formatted as `2.5`; integer division (`//`) uses `quotient` and stays an integer.
- **Logic.** `and`, `or`, `not` operate on Python-style truthiness (`0`, `""`, `None`, `False` are falsy).
- **Variables.** `x = expr` evaluates `expr` and returns an environment **extended** (never mutated) with the new binding. The environment is threaded through the statement list by recursion.
- **Loops by recursion.** `while cond: body` re-evaluates the condition and body recursively, threading the environment; it is capped at `MAX-ITER = 10000` iterations, beyond which it yields an error value (so an accidental infinite loop cannot hang the program). `for v in range(n): body` evaluates `range(n)` to the list `(0 1 … n-1)` and recurses over it, binding `v` afresh each pass.
- **User-defined functions.** `def` stores a closure capturing the current environment. A call binds parameters to argument values on top of the captured environment **plus the function's own name**, which is what makes recursion work: `factorial` can find itself by name. An early `return` inside a nested `if` is modelled by a "returned" marker value that propagates out of the surrounding blocks until the call unwraps it.
- **Error handling.** Division by zero, unbound variables, non-iterable `for` targets, calling a non-function, and exceeding the loop cap all become error values rendered in the badge (e.g. ` → division by zero`) rather than exceptions.

### Verified results

| Input | Result |
|---|---|
| `3 + 4 * 2` | `11` |
| `(3 + 4) * 2` | `14` |
| `2 ** 3 ** 2` | `512` |
| `10 / 4` | `2.5` |
| `5 > 3` | `True` |
| `x = 10; y = x + 5; y * 2` | `30` |
| `2 ** 10` | `1024` |
| `17 % 5` | `2` |
| `17 // 5` | `3` |
| `abs(-8)` | `8` |
| `for i in range(5): total = total + i` | `total = 10` |
| `while count > 0: count = count - 1` (from 3) | `count = 0` |
| `square(6)` | `36` |
| `factorial(5)` | `120` |

---

## 7. Results

Each test file in `tests/` is highlighted into `outputs/`. Open the HTML files in any modern browser to see the coloring, indentation, result badges, and (for `test7`) the red error squiggles.

| Test | Demonstrates |
|---|---|
| `test1_arithmetic` | Operator precedence and the result badges `11, 14, 512, 2.5, True`. |
| `test2_variables` | Variable assignment and reference; final expression `→ 30`. |
| `test3_strings_comments` | String and comment coloring. |
| `test4_functions` | User-defined functions and recursion: `square(6) → 36`, `factorial(5) → 120`. |
| `test5_loops` | `for` accumulation `→ 10` and `while` countdown `→ 0`, both via recursion. |
| `test6_extra_operations` | `**`, `%`, `//`, and `abs(...)`: `1024, 2, 3, 8`. |
| `test7_errors` | Three syntax errors highlighted with the wavy red `.error` style. |

> **[Human: insert screenshots here.]** For each test, place a screenshot of the input `.py` file and of the rendered HTML in a browser at `report/screenshots/testN_before.png` and `report/screenshots/testN_after.png`, then reference them in this section.

---

## 8. Limitations & Future Work

- **Indentation is visual only.** Blocks are inferred from line indentation as plain data; there is no true INDENT/DEDENT tokenizer, and mixed tabs/spaces are not normalized.
- **String literals are single-line.** No triple-quoted strings, f-strings, or escape-sequence processing (a `\n` inside a string is shown literally).
- **Small built-in library.** Only `print`, `range`, `len`, `int`, `float`, `str`, `abs` (plus `min`/`max`/`sqrt` internally). No lists/dicts as first-class values beyond what `range` produces.
- **No statements beyond the subset.** No `import`, classes, exceptions, comprehensions, multiple assignment, or augmented assignment (`+=`).
- **`print` does not produce output**; it evaluates to `None` (the interpreter's purpose is highlighting + expression evaluation, not I/O).

Future work could add an INDENT/DEDENT lexer pass, escape-sequence handling in strings, more built-ins, and a richer value model (lists, slicing).

---

## 9. References

- The Racket Reference and Guide — https://docs.racket-lang.org/
- Grammar railroad diagram tools — https://dundalek.com/grammkit/ and https://jacquev6.github.io/DrawGrammar/ (ASCII equivalents are embedded in §3).
- VS Code "Dark+" color theme (palette inspiration).
- Course materials, *Implementation of Computational Methods* (Dr. Katie Brodhead).
