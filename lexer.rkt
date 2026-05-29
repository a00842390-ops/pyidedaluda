#lang racket

;; lexer.rkt
;; Luis Enrique Castillo Carrillo A00842390
;; Daniella Vazquez Esparza A00840994
;; Damaris Paola Castrellon Carrillo A01234497
;; Situated Problem 1
;; 29 de Mayo del 2026

(require "tokens.rkt")

(provide lex)


;; Character class predicates (pure)


;; digit?
(define (digit? c)
  (and (char>=? c #\0) (char<=? c #\9)))


;; True for ASCII letters a-z / A-Z.
(define (letter? c)
  (or (and (char>=? c #\a) (char<=? c #\z))
      (and (char>=? c #\A) (char<=? c #\Z))))


;; True for characters allowed to start an identifier (letter or underscore).
(define (id-start? c)
  (or (letter? c) (char=? c #\_)))


;; True for characters allowed inside an identifier (letter, digit, underscore).
(define (id-continue? c)
  (or (letter? c) (digit? c) (char=? c #\_)))


;; True for horizontal whitespace but NOT newline,
;; which is its own significant token.
(define (space-char? c)
  (or (char=? c #\space) (char=? c #\tab) (char=? c #\return)))


;; Generic run consumer


;; Returns the consumed text as a string
 
(define (take-run pred chars)
  (let loop ([cs chars] [acc '()])
    (if (and (pair? cs) (pred (car cs)))
        (loop (cdr cs) (cons (car cs) acc))
        (list (list->string (reverse acc)) cs))))


;; Category recognizers 


;; recognize-comment 
(define (recognize-comment chars)
  (if (and (pair? chars) (char=? (car chars) #\#))
      (let ([res (take-run (lambda (c) (not (char=? c #\newline))) chars)])
        (list (make-token 'comment (car res)) (cadr res)))
      #f))

;; recognize-string  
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

;; recognize-number 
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

;; recognize-identifier  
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

;; recognize-operator  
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

;; recognize-delimiter 
(define (recognize-delimiter chars)
  (if (and (pair? chars) (delimiter-char? (string (car chars))))
      (list (make-token 'delimiter (string (car chars))) (cdr chars))
      #f))

;; recognize-whitespace  
(define (recognize-whitespace chars)
  (if (and (pair? chars) (space-char? (car chars)))
      (let ([res (take-run space-char? chars)])
        (list (make-token 'whitespace (car res)) (cadr res)))
      #f))

;; recognize-newline  
(define (recognize-newline chars)
  (if (and (pair? chars) (char=? (car chars) #\newline))
      (list (make-token 'newline "\n") (cdr chars))
      #f))


;; Driver



;; Tries each recognizer in priority order.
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

 ;; Tokenizes the whole source string.  
(define (lex source)
  (let loop ([chars (string->list source)] [acc '()])
    (if (null? chars)
        (reverse acc)
        (let ([res (next-token chars)])
          (loop (cadr res) (cons (car res) acc))))))
