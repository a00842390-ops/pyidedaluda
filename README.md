# Python Syntax Highlighter (in functional Racket)

A syntax highlighter for a limited subset of Python, written in **purely functional Racket**. It reads a `.py` file, tokenizes and parses it, evaluates its expressions, and writes a self-contained **HTML + CSS** page where every lexical category is color-highlighted, syntax errors are underlined in red, and each top-level expression shows its computed value.

## Requirements

- **Racket** (DrRacket or the `racket` CLI). Standard library only — no external packages.
- A modern **web browser** to view the generated HTML.

> On this machine Racket is installed but not on the `PATH`. Either add it:
> ```bash
> export PATH="/Applications/Racket v9.1/bin:$PATH"
> ```
> or call the binary by its full path, e.g. `"/Applications/Racket v9.1/bin/racket" main.rkt`.

## How to run

Highlight **all** test files into `outputs/`:

```bash
racket main.rkt
```

This is the default action and produces `outputs/test1.html` … `outputs/test7.html`. Open any of them in a browser.

### Highlight a specific file

From the Racket REPL or a one-liner, call `highlight-file` with an input and output path:

```bash
racket -e '(require "main.rkt") (highlight-file "tests/test4_functions.py" "outputs/test4.html")'
```

### Re-run the whole test suite

```bash
racket -e '(require "main.rkt") (run-all-tests)'
```

Outputs always land in `outputs/` (created automatically if missing).

## Project structure

```
pyidedaluda/
├── main.rkt              ; entry point: read → lex → parse → eval → write
├── tokens.rkt            ; token constructors/accessors, keyword & operator tables
├── lexer.rkt             ; tokenization
├── parser.rkt            ; recursive-descent parser + syntax validation
├── evaluator.rkt         ; interpreter: arithmetic, vars, loops, functions
├── html-writer.rkt       ; HTML + CSS generation, escaping, error/result rendering
├── tests/                ; test1..test7 .py input files
├── outputs/              ; generated .html files (created at runtime)
├── report/
│   ├── REPORT.md         ; technical report
│   ├── diagrams/         ; syntax diagrams (ASCII versions are inside REPORT.md)
│   └── screenshots/      ; placeholder for before/after screenshots
├── VIDEO_SCRIPT.md       ; demo video script
├── BUILD_SPEC.md         ; original build specification
└── README.md
```

## Functional constraints honored

- **No `set!`** and **no mutable state** anywhere (`grep -rn "set!" *.rkt` returns nothing).
- **No imperative loops** — recursion and higher-order functions (`map`, `filter`, `foldl`, `apply`) only.
- Tokens, the environment, and the AST are all **immutable lists**.
- The only side effects are reading the input file and writing the output file.
# pyidedaluda
# pyidedaluda
