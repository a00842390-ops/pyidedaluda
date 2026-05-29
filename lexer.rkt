#lang racket

;; ============================================================================
;; lexer.rkt
;; ----------------------------------------------------------------------------
;; Lexical analysis (tokenization) for the Python subset.
;;
;; The lexer turns a source string into a flat list of tokens. Whitespace and
;; newlines are preserved as their own tokens ('whitespace and 'newline) so
;; that indentation and line breaks survive verbatim into the HTML <pre> body.
;;
;; Design: one pure recognizer per lexical category. Each recognizer takes a
;; list of characters and returns either (list token remaining-chars) when it
;; matches the front of the list, or #f when it does not apply. The driver
;; `lex` is tail-recursive with an accumulator (then reversed once) so that
;; tokenizing a long file stays efficient.
;; ============================================================================

(require "tokens.rkt")

(provide lex)

;; ----------------------------------------------------------------------------
;; Character class predicates (pure)
;; ----------------------------------------------------------------------------

;; digit? : char -> boolean
;; True for ASCII digits 0-9.
(define (digit? c)
  (and (char>=? c #\0) (char<=? c #\9)))

;; letter? : char -> boolean
;; True for ASCII letters a-z / A-Z.
(define (letter? c)
  (or (and (char>=? c #\a) (char<=? c #\z))
      (and (char>=? c #\A) (char<=? c #\Z))))

;; id-start? : char -> boolean
;; True for characters allowed to start an identifier (letter or underscore).
(define (id-start? c)
  (or (letter? c) (char=? c #\_)))

;; id-continue? : char -> boolean
;; True for characters allowed inside an identifier (letter, digit, underscore).
(define (id-continue? c)
  (or (letter? c) (digit? c) (char=? c #\_)))

;; space-char? : char -> boolean
;; True for horizontal whitespace (space, tab, carriage return) but NOT newline,
;; which is its own significant token.
(define (space-char? c)
  (or (char=? c #\space) (char=? c #\tab) (char=? c #\return)))

;; ----------------------------------------------------------------------------
;; Generic run consumer
;; ----------------------------------------------------------------------------

;; take-run : (char -> boolean) (listof char) -> (list string (listof char))
;; Consumes the maximal leading run of characters satisfying pred.
;; Receives a predicate and a char list; returns the consumed text as a string
;; together with the remaining characters. Tail-recursive.
(define (take-run pred chars)
  (let loop ([cs chars] [acc '()])
    (if (and (pair? cs) (pred (car cs)))
        (loop (cdr cs) (cons (car cs) acc))
        (list (list->string (reverse acc)) cs))))

;; ----------------------------------------------------------------------------
;; Category recognizers
;; Each: (listof char) -> (list token (listof char)) | #f
;; ----------------------------------------------------------------------------

;; recognize-comment : consumes "#" through to (but not including) end of line.
(define (recognize-comment chars)
  (if (and (pair? chars) (char=? (car chars) #\#))
      (let ([res (take-run (lambda (c) (not (char=? c #\newline))) chars)])
        (list (make-token 'comment (car res)) (cadr res)))
      #f))

;; recognize-string : consumes a single- or double-quoted string. Closes on the
;; matching quote (included), or stops at a newline / end-of-input for an
;; unterminated string, still emitting a 'string token.
(define (recognize-string chars)
  (if (and (pair? chars)
           (or (char=? (car chars) #\') (char=? (car chars) #\")))
      (let ([q (car chars)])
        (let loop ([cs (cdr chars)] [acc (list q)])
          (cond
            [(null? cs)
             (list (make-token 'string (list->string (reverse acc))) cs)]
            [(char=? (car cs) q)
             (list (make-token 'string (list->string (reverse (cons q acc))))
                   (cdr cs))]
            [(char=? (car cs) #\newline)
             (list (make-token 'string (list->string (reverse acc))) cs)]
            [else (loop (cdr cs) (cons (car cs) acc))])))
      #f))

;; recognize-number : consumes an integer, with an optional fractional part
;; ("." followed by at least one digit) to form a float.
(define (recognize-number chars)
  (if (and (pair? chars) (digit? (car chars)))
      (let* ([int-part (take-run digit? chars)]
             [int-str (car int-part)]
             [rest1 (cadr int-part)])
        (if (and (pair? rest1) (char=? (car rest1) #\.)
                 (pair? (cdr rest1)) (digit? (cadr rest1)))
            (let* ([frac-part (take-run digit? (cdr rest1))]
                   [frac-str (car frac-part)]
                   [rest2 (cadr frac-part)])
              (list (make-token 'number (string-append int-str "." frac-str))
                    rest2))
            (list (make-token 'number int-str) rest1)))
      #f))

;; recognize-identifier : consumes an identifier run, then classifies it.
;; Built-ins are checked before keywords so that "print" colors as a built-in
;; (it appears in both sets but is highlighted distinctly as a function).
(define (recognize-identifier chars)
  (if (and (pair? chars) (id-start? (car chars)))
      (let* ([res (take-run id-continue? chars)]
             [word (car res)]
             [rest (cadr res)]
             [type (cond [(builtin? word) 'builtin]
                         [(keyword? word) 'keyword]
                         [else 'identifier])])
        (list (make-token type word) rest))
      #f))

;; recognize-operator : tries a two-character operator first, then a single one.
(define (recognize-operator chars)
  (cond
    [(null? chars) #f]
    [(and (pair? (cdr chars))
          (operator-2? (string (car chars) (cadr chars))))
     (list (make-token 'operator (string (car chars) (cadr chars)))
           (cddr chars))]
    [(operator-1? (string (car chars)))
     (list (make-token 'operator (string (car chars))) (cdr chars))]
    [else #f]))

;; recognize-delimiter : consumes a single structural delimiter character.
(define (recognize-delimiter chars)
  (if (and (pair? chars) (delimiter-char? (string (car chars))))
      (list (make-token 'delimiter (string (car chars))) (cdr chars))
      #f))

;; recognize-whitespace : consumes a run of horizontal whitespace.
(define (recognize-whitespace chars)
  (if (and (pair? chars) (space-char? (car chars)))
      (let ([res (take-run space-char? chars)])
        (list (make-token 'whitespace (car res)) (cadr res)))
      #f))

;; recognize-newline : consumes a single newline character.
(define (recognize-newline chars)
  (if (and (pair? chars) (char=? (car chars) #\newline))
      (list (make-token 'newline "\n") (cdr chars))
      #f))

;; ----------------------------------------------------------------------------
;; Driver
;; ----------------------------------------------------------------------------

;; next-token : (listof char) -> (list token (listof char))
;; Tries each recognizer in priority order. Any character that no recognizer
;; accepts becomes an 'error token, which guarantees forward progress (every
;; call consumes at least one character) so `lex` always terminates.
(define (next-token chars)
  (or (recognize-comment chars)
      (recognize-string chars)
      (recognize-number chars)
      (recognize-identifier chars)
      (recognize-operator chars)
      (recognize-delimiter chars)
      (recognize-whitespace chars)
      (recognize-newline chars)
      (list (make-token 'error (string (car chars))) (cdr chars))))

;; lex : string -> (listof token)
;; Public entry point. Tokenizes the whole source string. Implemented with a
;; tail-recursive accumulator that conses tokens in reverse, then reverses once.
(define (lex source)
  (let loop ([chars (string->list source)] [acc '()])
    (if (null? chars)
        (reverse acc)
        (let ([res (next-token chars)])
          (loop (cadr res) (cons (car res) acc))))))
