#lang racket

;; ============================================================================
;; html-writer.rkt
;; ----------------------------------------------------------------------------
;; HTML + CSS generation for the highlighter.
;;
;; Turns a flat token list into a self-contained HTML5 document whose every
;; lexical category is color-highlighted (VS Code "Dark+" inspired palette).
;; Syntax errors are re-tagged 'error and rendered with a wavy red underline.
;; Evaluation results are shown as small ".result" badges at the end of the
;; relevant source line.
;;
;; All functions are pure string transformations.
;; ============================================================================

(require "tokens.rkt")

(provide escape-html
         token->html
         result-badge
         retag-errors
         tokens->body
         css-block
         wrap-html)

;; escape-html : string -> string
;; Escapes the three HTML-significant characters. Order matters: "&" must be
;; replaced first, otherwise the ampersands introduced by escaping "<"/">"
;; would themselves be double-escaped.
(define (escape-html s)
  (string-replace
   (string-replace
    (string-replace s "&" "&amp;")
    "<" "&lt;")
   ">" "&gt;"))

;; token->html : token -> string
;; Renders a single token. Whitespace and newline tokens emit their raw
;; (escaped) value so indentation and line breaks survive inside <pre>;
;; every other token is wrapped in a <span> carrying its category as a class.
(define (token->html tok)
  (let ([type (token-type tok)]
        [val (token-value tok)])
    (cond
      [(eq? type 'whitespace) (escape-html val)]
      [(eq? type 'newline) (escape-html val)]
      [else (string-append "<span class=\"" (symbol->string type) "\">"
                           (escape-html val)
                           "</span>")])))

;; result-badge : string -> string
;; Builds the small italic badge shown next to an evaluated expression line,
;; e.g. "<span class=\"result\"> &rarr; 11</span>".
(define (result-badge value-str)
  (string-append "<span class=\"result\"> &rarr; "
                 (escape-html value-str)
                 "</span>"))

;; retag-errors : (listof token) (listof exact-integer) -> (listof token)
;; Produces a copy of the flat token list with the token at each index in
;; error-indices re-tagged to type 'error (so it renders with the .error
;; style). Pure: builds a fresh list via map over an index-paired view.
(define (retag-errors toks error-indices)
  (map (lambda (pair)
         (let ([i (car pair)]
               [tok (cadr pair)])
           (if (member i error-indices)
               (make-token 'error (token-value tok))
               tok)))
       (map list (range (length toks)) toks)))

;; tokens->body : (listof token) (listof (cons exact-integer string)) -> string
;; Concatenates the HTML for every token, tracking the current line index
;; (0-based count of newlines seen). When a line that has a result badge ends
;; (at its terminating newline, or at end-of-input), the badge HTML is appended
;; just before the line break. `badges` is an assoc list keyed by line index.
(define (tokens->body toks badges)
  (let loop ([ts toks] [line 0] [acc '()])
    (cond
      [(null? ts)
       (let ([b (assoc line badges)])
         (apply string-append
                (reverse (if b (cons (result-badge (cdr b)) acc) acc))))]
      [(eq? (token-type (car ts)) 'newline)
       (let* ([b (assoc line badges)]
              [acc2 (if b (cons (result-badge (cdr b)) acc) acc)])
         (loop (cdr ts) (add1 line)
               (cons (token->html (car ts)) acc2)))]
      [else
       (loop (cdr ts) line (cons (token->html (car ts)) acc))])))

;; css-block : -> string
;; The full <style> element. Colors are the VS Code "Dark+" inspired palette
;; specified in the build brief; documented (with rationale) in REPORT.md.
(define (css-block)
  (string-append
   "<style>\n"
   "    body { background-color: #1E1E1E; color: #D4D4D4;\n"
   "           font-family: \"Consolas\", \"Monaco\", monospace; }\n"
   "    pre  { margin: 0; padding: 1em; font-size: 14px; line-height: 1.5; }\n"
   "    .keyword    { color: #C586C0; }\n"
   "    .builtin    { color: #DCDCAA; }\n"
   "    .identifier { color: #9CDCFE; }\n"
   "    .number     { color: #B5CEA8; }\n"
   "    .string     { color: #CE9178; }\n"
   "    .operator   { color: #D4D4D4; }\n"
   "    .comment    { color: #6A9955; font-style: italic; }\n"
   "    .delimiter  { color: #FFD700; }\n"
   "    .error      { color: #F44747;\n"
   "                  text-decoration: underline wavy #F44747; }\n"
   "    .result     { color: #4EC9B0; font-style: italic; font-size: 0.85em; }\n"
   "</style>"))

;; wrap-html : string -> string
;; Wraps a rendered body in a complete, self-contained HTML5 document with the
;; CSS embedded in the <head> and a single <pre> holding the highlighted code.
(define (wrap-html body)
  (string-append
   "<!DOCTYPE html>\n"
   "<html lang=\"en\">\n"
   "<head>\n"
   "    <meta charset=\"utf-8\">\n"
   "    <title>Python Syntax Highlighter</title>\n"
   "    " (css-block) "\n"
   "</head>\n"
   "<body>\n"
   "<pre>" body "</pre>\n"
   "</body>\n"
   "</html>\n"))
