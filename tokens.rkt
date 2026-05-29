#lang racket

;; ============================================================================
;; tokens.rkt
;; ----------------------------------------------------------------------------
;; Shared definitions for the Python syntax highlighter.
;;
;; A TOKEN is represented as an immutable 2-element list: (list type value)
;;   - type  : a symbol naming the lexical category (e.g. 'keyword, 'number)
;;   - value : the exact source text of the token, as a string
;;
;; This module also exposes the closed sets of keywords, built-in functions,
;; operators and delimiters that the rest of the program recognizes, together
;; with simple membership predicates. Everything here is pure and immutable.
;; ============================================================================

(provide make-token
         token-type
         token-value
         keywords
         builtins
         operators-2
         operators-1
         delimiters
         keyword?
         builtin?
         operator-2?
         operator-1?
         delimiter-char?)

;; make-token : symbol string -> token
;; Builds a token from a category symbol and its source text.
(define (make-token type value)
  (list type value))

;; token-type : token -> symbol
;; Returns the lexical category symbol of a token.
(define (token-type tok)
  (car tok))

;; token-value : token -> string
;; Returns the literal source text stored in a token.
(define (token-value tok)
  (cadr tok))

;; keywords : (listof string)
;; The closed list of reserved words in the supported Python subset.
;; True / False / None are included here so they are colored as keywords;
;; the parser additionally treats them as literal values when evaluating.
(define keywords
  (list "if" "elif" "else" "while" "for" "in" "def" "return"
        "True" "False" "None" "and" "or" "not" "print"))

;; builtins : (listof string)
;; Built-in functions that get their own distinct color. Note "print" is in
;; both lists; the lexer checks builtins first so "print" colors as a builtin.
(define builtins
  (list "print" "range" "len" "int" "float" "str" "abs"))

;; operators-2 : (listof string)
;; Two-character operators. These MUST be matched before single-character ones
;; so that, e.g., "==" is not mistaken for two "=" tokens.
(define operators-2
  (list "==" "!=" "<=" ">=" "//" "**"))

;; operators-1 : (listof string)
;; Single-character operators (including the assignment "=").
(define operators-1
  (list "+" "-" "*" "/" "%" "<" ">" "=" "!"))

;; delimiters : (listof string)
;; Single-character structural delimiters.
(define delimiters
  (list "(" ")" "[" "]" ":" "," ";"))

;; keyword? : string -> boolean
;; True when s is one of the reserved keywords.
(define (keyword? s)
  (and (member s keywords) #t))

;; builtin? : string -> boolean
;; True when s names a built-in function.
(define (builtin? s)
  (and (member s builtins) #t))

;; operator-2? : string -> boolean
;; True when the 2-character string s is a known two-character operator.
(define (operator-2? s)
  (and (member s operators-2) #t))

;; operator-1? : string -> boolean
;; True when the 1-character string s is a known single-character operator.
(define (operator-1? s)
  (and (member s operators-1) #t))

;; delimiter-char? : string -> boolean
;; True when the 1-character string s is a known delimiter.
(define (delimiter-char? s)
  (and (member s delimiters) #t))
