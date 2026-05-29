# Demo Video Script — Python Syntax Highlighter in Racket

> **Note to presenter:** Keep the total length between **3 and 8 minutes**. Read the beats below aloud while screen-recording. If you run long, trim the live-demo section (0:30 per test is plenty). Replace `[Your Name]` before recording.

---

## 0:00 – 0:30 — Introduction

> "Hi, my name is **[Your Name]**. This is my Situated Problem Part 1 for *Implementation of Computational Methods* with Dr. Katie Brodhead — it's worth 15% of the course grade.
>
> I built a **syntax highlighter for a subset of Python**, and I wrote it in **Racket**, a functional language. It reads a Python file, tokenizes it, parses it, evaluates the expressions, and produces a colored HTML page — with syntax errors underlined in red."

*(On screen: the project folder, then `main.rkt` open in the editor.)*

---

## 0:30 – 1:30 — Language & grammar

> "It supports a closed subset of Python: keywords like `if`, `while`, `for`, `def`, and `return`; built-in functions like `range` and `abs`; the arithmetic, comparison, and logical operators; numbers, strings, and comments.
>
> Parsing is driven by this grammar." *(Show §3 of REPORT.md.)* "It's a precedence cascade — comparison, then plus/minus, then times/divide, then power, then unary, then primary. That ordering is what makes `3 + 4 * 2` equal `11`, and `2 ** 3 ** 2` equal `512`, because power is right-associative."

*(On screen: scroll the grammar and the ASCII railroad diagrams in the report.)*

---

## 1:30 – 2:00 — Design & colors

> "The color palette is inspired by VS Code's Dark+ theme." *(Show the Color Meaning table in REPORT.md §4.)* "Keywords are purple, built-in functions are yellow, identifiers are light blue, numbers green, strings orange, comments are muted green and italic, delimiters are gold — and **syntax errors get a wavy red underline**, just like an editor. The small teal badges are the evaluated results."

---

## 2:00 – 5:00 — Live demo

> "Let me run it. From the project folder I run `racket main.rkt`, which highlights all seven test files into the `outputs/` folder."

*(Run it in the terminal; show the seven "highlighted …" lines.)*

Then open each output in the browser and narrate briefly:

- **test1 (arithmetic):** "Precedence in action — `3 + 4 * 2` shows `→ 11`, the parenthesized version `→ 14`, and `2 ** 3 ** 2` shows `→ 512`. `5 > 3` evaluates to `True`."
- **test2 (variables):** "Variables are stored in an immutable environment; the final expression evaluates to `→ 30`."
- **test3 (strings & comments):** "Strings in orange, the comment in italic green."
- **test4 (functions):** "User-defined functions with recursion — `square(6)` is `→ 36`, and the recursive `factorial(5)` is `→ 120`."
- **test5 (loops):** "The `for` loop accumulates to `→ 10` and the `while` countdown ends at `→ 0` — and both loops are implemented by **recursion** in the evaluator, not by an imperative loop."
- **test6 (extra operations):** "Power, modulo, integer division, and `abs`: `1024`, `2`, `3`, `8`."
- **test7 (errors):** "And here are three deliberate syntax errors — a missing operand, an unclosed parenthesis, and a double equals — each offending token underlined in red."

---

## 5:00 – 5:45 — Show the code

> "A quick look at the source." *(Scroll through the `.rkt` files.)*
>
> "The whole thing is **purely functional**. If I grep for `set!`, there are **zero** matches — no mutable state anywhere." *(Run `grep -rn "set!" *.rkt` and show the empty result.)*
>
> "Instead of loops I use **recursion** and higher-order functions like `map`, `filter`, and `foldl`. The environment is an **immutable association list** — assignment returns a new, extended environment instead of mutating one. Functions are stored as **closures**, which is what lets recursion work. And errors are returned as **values**, so the program never crashes on bad input — it just shows the error."

---

## 5:45 – 6:30 — Wrap up

> "So, across the tiers: the highlighter reads, parses, and produces valid HTML, fully functional — that's the Basic tier. The interpreter correctly evaluates arithmetic, comparisons, and precedence — the Solid tier. And for Outstanding: working variables, extra operations like power and modulo, working `for` and `while` loops, and user-defined recursive functions — all of it.
>
> The main limitations are that strings are single-line and indentation is visual-only. Thanks for watching!"

*(End on the rendered `test4.html` showing `factorial(5) → 120`.)*
