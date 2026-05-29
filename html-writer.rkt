#lang racket

;; html-writer.rkt
;; Luis Enrique Castillo Carrillo A00842390
;; Daniella Vazquez Esparza A00840994
;; Damaris Paola Castrellon Carrillo A01234497
;; Situated Problem 1
;; 29 de Mayo del 2026

(require "tokens.rkt")

(provide escape-html
         token->html
         result-badge
         retag-errors
         tokens->body
         css-block
         wrap-html)


;; Escapes the three HTML-significant characters.

(define (escape-html s)
  (string-replace
   (string-replace
    (string-replace s "&" "&amp;")
    "<" "&lt;")
   ">" "&gt;"))


;; Renders a single token.
(define (token->html tok)
  (let ([type (token-type tok)]
        [val (token-value tok)])
    (cond
      [(eq? type 'whitespace) (escape-html val)]
      [(eq? type 'newline) (escape-html val)]
      [else (string-append "<span class=\"" (symbol->string type) "\">"
                           (escape-html val)
                           "</span>")])))


;; Builds the small italic badge shown next to an evaluated expression line.
(define (result-badge value-str)
  (string-append "<span class=\"result\"> &rarr; "
                 (escape-html value-str)
                 "</span>"))


;; Produces a copy of the flat token list with the token at each index in
;; error-indices re-tagged to type 'error.
(define (retag-errors toks error-indices)
  (map (lambda (pair)
         (let ([i (car pair)]
               [tok (cadr pair)])
           (if (member i error-indices)
               (make-token 'error (token-value tok))
               tok)))
       (map list (range (length toks)) toks)))


;; Concatenates the HTML for every token, tracking the current line index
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

;; wrap-html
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
