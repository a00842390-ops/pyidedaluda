# BUILD SPEC — Python Syntax Highlighter in Racket

> **For: Claude Code.** This is an executable build brief. Implement the project described below in full. The goal is a complete, polished deliverable that earns **100%** against the rubric in the "Grading Map" section. Build incrementally, phase by phase, and run the Final Verification Checklist before declaring the work done.

---

## 1. Context & Goal

This is the "Situated Problem: Part 1" assignment for the course *Implementation of Computational Methods* (Dr. Katie Brodhead). It is worth **15% of the final course grade**.

**Goal:** Build a **syntax highlighter** for a limited subset of **Python**, implemented in the functional language **Racket**. The program must:

1. Read any text file containing source code written in the supported Python subset.
2. Tokenize it (lexical analysis).
3. Validate it syntactically (recursive-descent parser).
4. Evaluate arithmetic/comparison expressions (basic interpreter).
5. Produce a valid **HTML + CSS** output file where every lexical category is color-highlighted, and where syntax errors are highlighted in red.

**Implementation language:** Racket (`#lang racket`). **Target language being highlighted:** a limited subset of Python.

**Deliverables (all three required):**
- A **Technical Report** (in **English**) — `REPORT.md`.
- **Code** + test case files + a place for screenshots — the full project tree.
- A **Demo video script** (in **English**) — `VIDEO_SCRIPT.md` (the human records the actual video; you only write the script).

---

## 2. Stack & Hard Constraints

### Stack
- **Racket** for all implementation. Every source file starts with `#lang racket`.
- Standard Racket library only. No external packages required.
- Output is **HTML5 + inline CSS** (CSS embedded in the `<head>` so the file is self-contained).

### HARD CONSTRAINTS — these directly affect the grade (10% is "purely functional")
- **NO `set!`. Zero occurrences.** The Final Checklist greps for it and it must return nothing.
- **NO mutable state**: no mutable variables, no `vector-set!`, no `hash-set!` on mutable hashes, no `box`/`set-box!`.
- **NO imperative loops**: do not use `do`. Prefer explicit recursion. `for/list`, `for/fold` etc. are discouraged — use recursion, `map`, `filter`, `foldl`, `foldr`, `apply` instead so the functional paradigm is unmistakable.
- **Pure functions everywhere** except the thin I/O boundary (reading the input file, writing the output file). Same input → same output.
- **Use `let` / `let*`** for local bindings, never re-`define` to simulate reassignment.
- **English comments throughout every `.rkt` file.** Each function gets a comment block explaining: what it does, what it receives, what it returns. Inline comments explain non-obvious logic. This is required so the instructor (and the video) can follow the code easily.

### Style expectations (functional signature)
- Tokens, environments, and AST nodes are all **immutable lists**.
- Build new data with `cons`, `append`, `list`; never mutate.
- Tail recursion with accumulators where it matters for performance (e.g., tokenizing a long file).

---

## 3. Supported Python Subset (closed list — do NOT expand)

Keep scope tight and entirely covered. Support exactly:

**Keywords:** `if`, `elif`, `else`, `while`, `for`, `in`, `def`, `return`, `True`, `False`, `None`, `and`, `or`, `not`, `print`

**Built-in functions (highlighted distinctly):** `print`, `range`, `len`, `int`, `float`, `str`, `abs`

**Arithmetic operators:** `+`, `-`, `*`, `/`, `//`, `%`, `**`

**Comparison operators:** `==`, `!=`, `<`, `<=`, `>`, `>=`

**Assignment operator:** `=`

**Logical operators (word form):** `and`, `or`, `not` (treated as keywords for coloring, as operators for evaluation)

**Delimiters:** `(`, `)`, `[`, `]`, `:`, `,`, `;`

**Literals:**
- Integers: `[0-9]+`
- Floats: `[0-9]+\.[0-9]+`
- Strings: single `'...'` or double `"..."` quoted (single line only — no triple-quoted, no f-strings)

**Comments:** `#` to end of line.

**Identifiers:** start with a letter or `_`, followed by letters, digits, or `_`.

**Whitespace / indentation:** preserved verbatim in output via `<pre>` (no INDENT/DEDENT token logic needed — indentation is purely visual).

---

## 4. Formal Grammar (already disambiguated by precedence)

Put this verbatim into the Technical Report and use it to drive the parser.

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

Operator precedence (lowest → highest): comparison < +,- < *,/,//,% < ** < unary < primary. This guarantees `3 + 4 * 2` evaluates to `11`, and `2 ** 3 ** 2` evaluates to `512` (right-assoc).

**Also generate syntax diagrams** for at least `expression`, `term`, `factor`, and `funcdef`, using one of these tools, and save screenshots into `report/diagrams/` (referenced from the report):
- https://dundalek.com/grammkit/
- https://jacquev6.github.io/DrawGrammar/

If you cannot access those tools, generate equivalent ASCII railroad diagrams inside the report instead.

---

## 5. Lexical Categories & CSS Palette (VS Code "Dark+" inspired)

| Category | Token type symbol | CSS class | Color | Style |
|---|---|---|---|---|
| Keyword | `'keyword` | `.keyword` | `#C586C0` | normal |
| Built-in function | `'builtin` | `.builtin` | `#DCDCAA` | normal |
| Identifier | `'identifier` | `.identifier` | `#9CDCFE` | normal |
| Number | `'number` | `.number` | `#B5CEA8` | normal |
| String | `'string` | `.string` | `#CE9178` | normal |
| Operator | `'operator` | `.operator` | `#D4D4D4` | normal |
| Comment | `'comment` | `.comment` | `#6A9955` | italic |
| Delimiter | `'delimiter` | `.delimiter` | `#FFD700` | normal |
| **Syntax error** | `'error` | `.error` | `#F44747` | underline wavy red |
| Evaluation result badge | n/a | `.result` | `#4EC9B0` | italic, small |

Page background: `#1E1E1E`. Default text color: `#D4D4D4`. Body font: a monospace stack, e.g. `"Consolas", "Monaco", monospace`. Document the meaning of each color in the report (this is graded).

---

## 6. Project Structure

Create exactly this tree:

```
python-highlighter/
├── main.rkt              ; entry point: orchestrates read → tokenize → parse → eval → write
├── lexer.rkt             ; tokenization
├── parser.rkt            ; recursive-descent parser + syntax validation
├── evaluator.rkt         ; basic interpreter (arithmetic, comparisons, vars, funcs, loops)
├── html-writer.rkt       ; HTML + CSS generation, HTML escaping
├── tokens.rkt            ; shared helpers: token constructors/accessors, keyword tables
├── tests/
│   ├── test1_arithmetic.py
│   ├── test2_variables.py
│   ├── test3_strings_comments.py
│   ├── test4_functions.py
│   ├── test5_loops.py
│   ├── test6_extra_operations.py
│   └── test7_errors.py
├── outputs/             ; generated .html files go here (created at runtime)
├── report/
│   ├── REPORT.md
│   ├── diagrams/        ; syntax diagram screenshots
│   └── screenshots/     ; before/after screenshots (placeholder note for human)
├── VIDEO_SCRIPT.md
└── README.md
```

Each module uses `provide` to expose only what `main.rkt` needs. `main.rkt` `require`s the others.

---

## 7. Implementation Plan (build in this order)

> After Phase 3 you already have a visually working highlighter. Every later phase adds value without breaking earlier phases. Re-run all tests after each phase.

### Phase 0 — `tokens.rkt` (shared definitions)
- Define a token as a 2-element list: `(list type value)` where `type` is a symbol from §5 and `value` is a string.
- Provide constructors/accessors: `(make-token type value)`, `(token-type tok)`, `(token-value tok)`.
- Provide the keyword set, builtin set, and operator/delimiter lists as immutable lists.
- Provide `(keyword? s)`, `(builtin? s)` predicates using `member`.
- **Acceptance:** module loads, predicates return correct booleans for sample strings.

### Phase 1 — `main.rkt` skeleton + file I/O
- `(define (read-source path))` → returns the full file contents as a single string. Use `open-input-file` + `port->string` (or read all lines and join with `"\n"`), then `close-input-port`.
- `(define (write-output path content))` → uses `with-output-to-file` with `#:exists 'replace` and `(display content)`.
- `main` accepts an input path and an output path (hardcode defaults for now: read `tests/test1_arithmetic.py`, write `outputs/test1.html`).
- **Acceptance:** running `main.rkt` reads a file and writes an (empty-ish) HTML file without error. Counts toward the **5% "reads"** rubric item.

### Phase 2 — `lexer.rkt` (tokenization)
- Input: source string. Output: flat list of tokens, with newlines preserved as a special token `(list 'newline "\n")` and runs of spaces preserved as `(list 'whitespace "   ")` so indentation survives into the HTML.
- One recognizer per category, each taking a list of chars and returning `(list token rest-chars)` or `#f`:
  - `recognize-comment` — `#` to end of line.
  - `recognize-string` — opening quote `'` or `"`, consume to matching close quote (handle the closing quote; if EOF reached first, still emit a string token).
  - `recognize-number` — digits, optional `.` then digits → `'number`.
  - `recognize-identifier` — letter/`_` then word chars; then classify: if in keyword set → `'keyword`, if in builtin set → `'builtin`, else `'identifier`.
  - `recognize-operator` — try 2-char operators first (`==`, `!=`, `<=`, `>=`, `//`, `**`), then 1-char operators → `'operator`.
  - `recognize-delimiter` — single char in delimiter set → `'delimiter`.
  - `recognize-whitespace` — runs of spaces/tabs → `'whitespace`.
  - `recognize-newline` — `\n` → `'newline`.
- Main `(tokenize chars)` — recursive; tries recognizers in priority order (comment, string, number, identifier, operator, delimiter, whitespace, newline). Any unrecognized char becomes `(list 'error <char>)`.
- Provide a public `(lex source-string)` → token list. Implement with **tail recursion + accumulator** for performance, then reverse.
- **Acceptance:** `(lex "x = 3 + 4")` yields identifier/whitespace/operator/whitespace/number/whitespace/operator/whitespace/number tokens with correct types.

### Phase 3 — `html-writer.rkt` (visible highlighter)
- `(escape-html s)` → replace `&`→`&amp;`, `<`→`&lt;`, `>`→`&gt;` (in that order). Pure string function.
- `(token->html tok)` → for `'whitespace`/`'newline` emit the raw value (escaped); for everything else emit `<span class="TYPE">ESCAPED_VALUE</span>`.
- `(tokens->body toks)` → `(apply string-append (map token->html toks))`.
- `(css-block)` → returns the full `<style>...</style>` string built from §5 palette.
- `(wrap-html body)` → full HTML5 doc: `<!DOCTYPE html>`, `<html>`, `<head>` with `<meta charset="utf-8">` and the CSS block, `<body>` containing a single `<pre>` wrapping `body`.
- Wire `main.rkt`: read → lex → tokens->body → wrap-html → write. Open the output in a browser to confirm coloring.
- **Acceptance:** opening `outputs/test1.html` shows colored Python with preserved indentation. Counts toward **5% "valid HTML"**. Validate the output against an HTML validator concept (well-formed, escaped, has DOCTYPE).

### Phase 4 — `parser.rkt` (recursive-descent parsing & error marking)
- The parser consumes the token list **with whitespace/newline tokens filtered out** (keep a separate "significant tokens" list for parsing; keep the full list for HTML).
- One function per non-terminal from §4: `parse-program`, `parse-statement`, `parse-expression`, `parse-comparison`, `parse-arith`, `parse-term`, `parse-factor`, `parse-power`, `parse-unary`, `parse-primary`, `parse-funccall`, etc.
- Each returns `(list ast remaining-tokens)`; on mismatch, return an AST node `(list 'error "message" offending-token)` rather than throwing, so the program is robust.
- Produce two outputs: (a) the AST (for the evaluator), and (b) a **set/list of token positions that are syntax errors**, which `html-writer` uses to add the `.error` class.
- Integrate error highlighting: tokens identified as syntactically invalid get re-tagged `'error` before HTML generation, so they render with the wavy red underline.
- **Acceptance:** valid files parse to a clean AST with no error nodes; `test7_errors.py` produces error nodes and red-highlighted tokens in the HTML. Counts toward **15% "parses"**.

### Phase 5 — `evaluator.rkt` (basic interpreter — Solid +10%)
- `(eval-ast ast env)` → returns `(list value new-env)`. Pure: never mutates `env`; returns an extended env when assignments happen.
- Support arithmetic (`+ - * / // % **`) **and comparisons** (`== != < <= > >=`, returning Racket booleans) **and logical** (`and or not`).
- Respect precedence/associativity exactly as the grammar dictates (the AST already encodes it).
- For a top-level expression statement, compute its value and attach a `.result` badge in the HTML next to that line (e.g., `<span class="result"> → 11</span>`).
- Handle division-by-zero gracefully: produce an error result badge, do not crash.
- **Acceptance:** `test1_arithmetic.py` content `3 + 4 * 2` shows `→ 11`; `2 ** 3 ** 2` shows `→ 512`; `(3 + 4) * 2` shows `→ 14`; `5 > 3` shows `→ True`.

### Phase 6 — Variables (Outstanding +5%)
- Environment = immutable association list: `'((x . 5) (y . 10))`.
- Assignment `x = expr` evaluates `expr` in current env, then returns env extended via `cons` (new binding shadows old — never mutate).
- Variable reference looks up via `assoc`; if unbound, produce an error result, do not crash.
- Thread the env through statement evaluation with recursion/`foldl` over the statement list.
- **Acceptance:** `test2_variables.py` with `x = 10` / `y = x + 5` / `y * 2` shows the final expression evaluating to `30`.

### Phase 7 — Extra operations (Outstanding +5%)
- Beyond the four basics, fully support and evaluate at least: `**` (power), `%` (modulo), `//` (integer division), and `abs(...)` and one of `sqrt`/`max`/`min` style via builtin call. (`**`, `%`, `//` already in grammar; ensure the evaluator handles them — that's the 2+ extra operations.)
- **Acceptance:** `test6_extra_operations.py` evaluates `2 ** 10` → `1024`, `17 % 5` → `2`, `17 // 5` → `3`, `abs(-8)` → `8`.

### Phase 8 — Loops (Outstanding +5%)
- `while cond: block` → recursive helper: evaluate `cond` in env; if true, evaluate block (threading env), then recurse; if false, return env. (To stay pure and avoid infinite loops in tests, keep loop bodies that converge; cap iterations at a safe constant like 10000 and emit an error badge if exceeded.)
- `for var in range(n): block` → evaluate `range(n)` to a list `(0 1 ... n-1)`, then recurse over that list, binding `var` each iteration in a fresh extended env, threading any assignments forward via `foldl`.
- **Acceptance:** `test5_loops.py` with a `for i in range(5): total = total + i` style accumulation reports the correct final `total` (10), via recursion (no imperative loop in the Racket source).

### Phase 9 — User-defined functions (Outstanding +5%)
- `def name(params): block` → store a closure in env: `(list 'closure params block env)`.
- Function call `name(args)` → look up closure, evaluate args, bind params to args in an env extended from the closure's captured env, evaluate the block, return the value of the `return` statement (or last expression).
- Support recursion in user functions (e.g., factorial) since closures capture env by value and lookups are by name.
- **Acceptance:** `test4_functions.py` defining `def square(n): return n * n` then `square(6)` reports `→ 36`; a recursive `factorial(5)` reports `→ 120`.

### Phase 10 — Polish & integration
- `main.rkt` exposes `(highlight-file in-path out-path)` and a `(run-all-tests)` that processes every file in `tests/` into `outputs/`.
- Ensure every generated HTML is self-contained and valid.
- Re-run the Final Verification Checklist (§11).

---

## 8. Test Files (create with exactly this content)

**`tests/test1_arithmetic.py`**
```python
# Basic arithmetic with precedence
3 + 4 * 2
(3 + 4) * 2
2 ** 3 ** 2
10 / 4
5 > 3
```

**`tests/test2_variables.py`**
```python
# Variables and references
x = 10
y = x + 5
y * 2
```

**`tests/test3_strings_comments.py`**
```python
# Strings and comments demo
message = "hello world"
name = 'Racket'
# this whole line is a comment
greeting = message
```

**`tests/test4_functions.py`**
```python
# User-defined functions, including recursion
def square(n):
    return n * n

def factorial(n):
    if n <= 1:
        return 1
    return n * factorial(n - 1)

square(6)
factorial(5)
```

**`tests/test5_loops.py`**
```python
# Loops via recursion in the evaluator
total = 0
for i in range(5):
    total = total + i
total

count = 3
while count > 0:
    count = count - 1
count
```

**`tests/test6_extra_operations.py`**
```python
# Extra operations: power, modulo, integer division, abs
2 ** 10
17 % 5
17 // 5
abs(-8)
```

**`tests/test7_errors.py`**
```python
# Intentional syntax errors to demonstrate red error highlighting
x = 3 +
y = (4 * 5
z = = 7
```

For each test, the generated HTML must (a) highlight all tokens by category, (b) preserve indentation, (c) show result badges for evaluable expressions, and (d) for `test7`, render the offending tokens with the `.error` style.

---

## 9. Technical Report — `report/REPORT.md` (in ENGLISH)

Write a complete, professional report with these sections:

1. **Title page block** — project title, course (*Implementation of Computational Methods*), instructor (Dr. Katie Brodhead), author placeholder `[Your Name]`, date placeholder.
2. **Introduction & Scope** — what the highlighter does, that it is implemented in Racket (functional paradigm), targets a limited Python subset, and the exact subset supported (reproduce §3).
3. **Lexical Definition** — table of every lexical category with its formal recognition rule (regex-style), e.g. `number → [0-9]+(\.[0-9]+)?`, `identifier → [A-Za-z_][A-Za-z0-9_]*`, comment, string, operators, keywords. *(This section targets the 10% "definition of lexemes".)*
4. **Syntactic Definition** — the full grammar from §4, plus the syntax diagrams (embed images from `report/diagrams/` or ASCII railroad equivalents). *(Targets the 10% "definition of syntax".)*
5. **Design & Architecture** — module-by-module explanation (`lexer`, `parser`, `evaluator`, `html-writer`, `tokens`, `main`), the data representations chosen (tokens as lists, env as assoc list, AST shape, closures), and an explicit subsection **"Color Meaning"** mapping each CSS class to its color and rationale (reproduce §5 and justify the choices). Include a subsection **"Functional Paradigm Decisions"** explaining how purity, immutability, recursion, and higher-order functions (`map`/`filter`/`foldl`) were used and how mutation was avoided. *(Targets the 10% "explanation of code design".)*
6. **Highlighting Loops & Functions** — explicitly show how `def`, `for`, `while`, `if` are recognized and colored, with a small before/after example. *(Targets the 10% "highlights loops and functions".)*
7. **Interpreter** — how evaluation works, precedence handling, comparisons, variables, functions, loops, and error handling (division by zero, unbound variable, iteration cap). *(Supports the Solid + Outstanding items.)*
8. **Results** — per-test description with placeholders for screenshots (`report/screenshots/testN_before.png` and `testN_after.png`) and a note: *"[Human: insert screenshots of input file and rendered HTML in a browser here.]"*
9. **Limitations & Future Work** — honest list (e.g., no triple-quoted strings, no f-strings, indentation is visual-only, etc.).
10. **References** — Racket docs, the grammar-diagram tools, course slides.

Keep prose clear and in English. Use Markdown tables and fenced code blocks.

---

## 10. Demo Video Script — `VIDEO_SCRIPT.md` (in ENGLISH, 3–8 min)

Write a minute-by-minute script the human can read aloud while screen-recording. Suggested beats:

- **0:00–0:30 — Intro.** State name, course, project: a Python syntax highlighter written in functional Racket. Note it's worth 15%.
- **0:30–1:30 — Language & grammar.** Show the supported subset and the grammar; mention precedence disambiguation (E/T/F).
- **1:30–2:00 — Design & colors.** Show the CSS palette and explain what each color means.
- **2:00–5:00 — Live demo.** Run the highlighter on each test file; show the input `.py` and the rendered HTML side by side. Highlight: arithmetic with precedence (`→ 11`), variables, strings/comments, functions + recursion (`factorial(5) → 120`), loops, extra operations, and the red error highlighting on `test7`.
- **5:00–5:45 — Show the code.** Scroll the Racket source; point out: no `set!` anywhere, recursion instead of loops, `map`/`filter`/`foldl`, immutable env as assoc list, closures. Emphasize "purely functional."
- **5:45–6:30 — Wrap up.** Recap what was implemented across Basic, Solid, and Outstanding tiers; mention limitations; thank the viewer.

Include a short note at the top: *"Keep total length between 3 and 8 minutes. Trim the live-demo section if running long."*

---

## 11. Final Verification Checklist (run before declaring done)

Claude Code must verify and report on each item:

1. `grep -rn "set!" *.rkt` returns **nothing**. (Critical — 10%.)
2. No `do` loops; no mutable boxes/vectors/hashes used for state.
3. Every `.rkt` file begins with `#lang racket` and has English function-level comments.
4. `main.rkt` runs without error and `(run-all-tests)` produces 7 HTML files in `outputs/`.
5. Each output HTML starts with `<!DOCTYPE html>`, has `<meta charset="utf-8">`, a `<style>` block, and a single `<pre>` body.
6. `&`, `<`, `>` are escaped in all emitted token values.
7. Indentation from the source is visually preserved in every output.
8. **Tokenization** correct: keywords, builtins, identifiers, numbers, strings, operators, comments, delimiters each get the right class on a mixed sample.
9. **Parsing** produces a clean AST for tests 1–6 and error nodes for test 7.
10. **Error highlighting**: test7 renders offending tokens with `.error` (wavy red underline).
11. **Evaluation** matches expected values: `3+4*2 → 11`, `(3+4)*2 → 14`, `2**3**2 → 512`, `5>3 → True`.
12. **Variables**: test2 final expression → `30`.
13. **Extra ops**: test6 → `1024`, `2`, `3`, `8`.
14. **Loops**: test5 `for` accumulation → `10`; `while` countdown → `0`.
15. **Functions**: test4 `square(6) → 36`, `factorial(5) → 120`.
16. Division by zero and unbound variables produce error badges, not crashes.
17. `REPORT.md` exists, is in English, and contains all 10 sections from §9, including the lexeme table, full grammar, syntax diagrams (or ASCII equivalents), and color-meaning subsection.
18. `VIDEO_SCRIPT.md` exists, is in English, and is structured for a 3–8 minute video.
19. `README.md` exists with run instructions (see §12).
20. Project tree matches §6 exactly.
21. All seven test `.py` files exist with the content from §8.
22. `report/diagrams/` and `report/screenshots/` exist (screenshots may be placeholders with a human-action note).
23. Grammar in the report matches the grammar used by the parser.
24. Each CSS class in `html-writer.rkt` matches the palette in §5 and the report.
25. **Self-grade against the Grading Map (§13): confirm every line item is satisfied and the total is 100%.**

If any item fails, fix it and re-run the checklist. Stop after everything passes.

---

## 12. README.md (write this too)

Include:
- One-line project description.
- Requirements: Racket (DrRacket or the `racket` CLI), a modern web browser.
- How to run from the CLI: `racket main.rkt` (and how to highlight a specific file, e.g. an exported function or a documented `(highlight-file "tests/test4_functions.py" "outputs/test4.html")` invocation).
- How to run all tests: the `(run-all-tests)` entry point.
- Where outputs land (`outputs/`).
- Project structure overview (reproduce §6).
- Note on the functional constraints honored (no `set!`, immutable data, recursion).

---

## 13. Grading Map (target = 100%)

Implement so that **every** line below is satisfied:

**Basic (70%)**
- [ ] 10% — Lexeme definitions documented (report §3 lexeme table + working lexer).
- [ ] 10% — Syntax definition: grammar + syntax diagrams (report §4).
- [ ] 10% — Code design explanation, including what each color means (report §5).
- [ ] 10% — Highlights loops and functions (`def/for/while/if` colored; report §6).
- [ ] 30% — Highlighter works: reads (5%) + parses (15%) + valid HTML (5%) + purely functional (10%).

**Solid (+10%)**
- [ ] 10% — Basic interpreter evaluates operations correctly (arithmetic + comparisons + precedence).

**Outstanding (+20%)**
- [ ] 5% — Variables that work (immutable env).
- [ ] 5% — Two+ extra operations (`**`, `%`, `//`, `abs`).
- [ ] 5% — Loops that work (`for`, `while` via recursion).
- [ ] 5% — User-defined functions that work (closures, recursion).

**= 100%**

---

*End of build spec. Build incrementally, comment in English, keep it purely functional, and verify against §11 before finishing.*
