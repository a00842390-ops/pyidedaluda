# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A syntax highlighter for a limited subset of Python, implemented in purely functional Racket. Reads `.py` files, tokenizes, parses (recursive-descent), evaluates arithmetic/comparison expressions, and produces self-contained HTML+CSS output with VS Code "Dark+" inspired coloring.

The full specification lives in `BUILD_SPEC.md` — it is the authoritative source for grammar, CSS palette, test file contents, and grading rubric.

## Commands

```bash
# Run the highlighter on a single file
racket main.rkt

# Highlight a specific file (from Racket REPL or script)
racket -e '(require "main.rkt") (highlight-file "tests/test4_functions.py" "outputs/test4.html")'

# Process all test files at once
racket -e '(require "main.rkt") (run-all-tests)'

# Verify no mutation (critical — 10% of grade)
grep -rn "set!" *.rkt
# Must return nothing
```

## Architecture

Six Racket modules, each `#lang racket` with `provide`/`require`:

- **tokens.rkt** — Token constructors/accessors (`make-token`, `token-type`, `token-value`), keyword/builtin/operator sets, predicates (`keyword?`, `builtin?`). Tokens are 2-element immutable lists: `(list type value)`.
- **lexer.rkt** — Tokenization via per-category recognizers (comment, string, number, identifier, operator, delimiter, whitespace, newline). Tail-recursive with accumulator. Exposes `(lex source-string)` → token list.
- **parser.rkt** — Recursive-descent parser following the grammar in BUILD_SPEC.md §4. One function per non-terminal. Returns `(list ast remaining-tokens)`. Errors produce `(list 'error "message" token)` nodes, not exceptions. Outputs AST + list of error-tagged token positions.
- **evaluator.rkt** — `(eval-ast ast env)` → `(list value new-env)`. Handles arithmetic, comparisons, logical ops, variables (immutable assoc-list env), loops (recursive), user-defined functions (closures). Division-by-zero and unbound variables produce error badges, never crashes.
- **html-writer.rkt** — HTML escaping, token→span mapping, CSS generation per the §5 palette, full HTML5 document wrapping with `<pre>` body. Error tokens get `.error` class (wavy red underline).
- **main.rkt** — Entry point. Orchestrates: read → lex → parse → eval → write. Exposes `(highlight-file in out)` and `(run-all-tests)`.

## Hard Constraints (Grade-Critical)

These are non-negotiable and directly affect the grade:

1. **No `set!`** — zero occurrences in any `.rkt` file. `grep -rn "set!" *.rkt` must return nothing.
2. **No mutable state** — no `vector-set!`, no mutable hashes (`hash-set!`), no `box`/`set-box!`.
3. **No `do` loops** — use explicit recursion, `map`, `filter`, `foldl`, `foldr`, `apply`. Avoid `for/list`, `for/fold` to keep the functional paradigm unmistakable.
4. **Pure functions everywhere** except the thin I/O boundary (reading input, writing output).
5. **`let`/`let*`** for local bindings — never re-`define` to simulate reassignment.
6. **English comments on every function** — what it does, what it receives, what it returns. Inline comments for non-obvious logic. This is graded.

## Data Representations

- **Tokens**: `(list 'type "value")` — types are symbols from the CSS palette table in BUILD_SPEC.md §5
- **Environment**: immutable association list `'((x . 5) (y . 10))` — new bindings via `cons`, lookup via `assoc`
- **AST nodes**: immutable lists
- **Closures**: `(list 'closure params block captured-env)`

## Test Files

Seven test files in `tests/` with exact content specified in BUILD_SPEC.md §8. Generated HTML goes to `outputs/`. Expected evaluation results:

| Test | Key assertion |
|------|--------------|
| test1_arithmetic | `3+4*2 → 11`, `(3+4)*2 → 14`, `2**3**2 → 512`, `5>3 → True` |
| test2_variables | final expr → `30` |
| test3_strings_comments | tokens colored, comments italic green |
| test4_functions | `square(6) → 36`, `factorial(5) → 120` |
| test5_loops | for accumulation → `10`, while countdown → `0` |
| test6_extra_operations | `1024`, `2`, `3`, `8` |
| test7_errors | error tokens rendered with `.error` wavy red underline |
