#lang racket

;; tokens.rkt
;; Luis Enrique Castillo Carrillo A00842390
;; Daniella Vazquez Esparza A00840994
;; Damaris Paola Castrellon Carrillo A01234497
;; Situated Problem 1
;; 29 de Mayo del 2026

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


;; Builds a token from a category symbol and its source text.
(define (make-token type value)
  (list type value))


;; Returns the lexical category symbol of a token.
(define (token-type tok)
  (car tok))


;; Returns the literal source text stored in a token.
(define (token-value tok)
  (cadr tok))


;; The closed list of reserved words in the supported Python subset.
(define keywords
  (list "if" "elif" "else" "while" "for" "in" "def" "return"
        "True" "False" "None" "and" "or" "not" "print"))


;; Built-in functions that get their own distinct color. 
(define builtins
  (list "print" "range" "len" "int" "float" "str" "abs"))


;; Two-character operators
(define operators-2
  (list "==" "!=" "<=" ">=" "//" "**"))

;; Single-character operators
(define operators-1
  (list "+" "-" "*" "/" "%" "<" ">" "=" "!"))


;; Single-character structural delimiters.
(define delimiters
  (list "(" ")" "[" "]" ":" "," ";"))


;; True when s is one of the reserved keywords.
(define (keyword? s)
  (and (member s keywords) #t))


;; True when s names a built-in function.
(define (builtin? s)
  (and (member s builtins) #t))


;; True when the 2-character string s is a known two-character operator.
(define (operator-2? s)
  (and (member s operators-2) #t))

 
;; True when the 1-character string s is a known single-character operator.
(define (operator-1? s)
  (and (member s operators-1) #t))


;; True when the 1-character string s is a known delimiter.
(define (delimiter-char? s)
  (and (member s delimiters) #t))
