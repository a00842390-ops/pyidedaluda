#lang racket

;; main.rkt
;; Luis Enrique Castillo Carrillo A00842390
;; Daniella Vazquez Esparza A00840994
;; Damaris Paola Castrellon Carrillo A01234497
;; Situated Problem 1
;; 29 de Mayo del 2026

(require racket/port
         racket/file
         "lexer.rkt"
         "parser.rkt"
         "evaluator.rkt"
         "html-writer.rkt")

(provide highlight-file run-all-tests)


 


 
;; Reads the full contents of a file as one string, then closes the port.
(define (read-source path)
  (let* ([in (open-input-file path)]
         [contents (port->string in)])
    (close-input-port in)
    contents))

 
;; Writes content to a file, replacing any existing file at that path.
(define (write-output path content)
  (with-output-to-file path #:exists 'replace
    (lambda () (display content))))


;; Pipeline


 
;; Wraps evaluation so that any unexpected failure degrades to "no badges" 
(define (safe-evaluate program)
  (with-handlers ([exn:fail? (lambda (_e) (list '() '()))])
    (evaluate program)))

;; highlight-file  
(define (highlight-file in-path out-path)
  (let* ([src (read-source in-path)]
         [toks (lex src)]
         [parsed (parse toks)]
         [program (car parsed)]
         [error-indices (cadr parsed)]
         [badges (cadr (safe-evaluate program))]
         [retagged (retag-errors toks error-indices)]
         [body (tokens->body retagged badges)]
         [html (wrap-html body)])
    (write-output out-path html)))


;; Batch driver


;; output-name : filename -> out-path 
(define (output-name f)
  (let ([m (regexp-match #rx"^(test[0-9]+)" f)])
    (if m
        (string-append "outputs/" (cadr m) ".html")
        (string-append "outputs/" (regexp-replace #rx"[.]py$" f ".html")))))

;; py-file? : filename -> boolean
(define (py-file? f) (regexp-match? #rx"[.]py$" f))


;; Highlights every .py file under tests
(define (run-all-tests)
  (make-directory* "outputs")
  (let ([files (sort (filter py-file? (map path->string (directory-list "tests")))
                     string<?)])
    (for-each
     (lambda (f)
       (highlight-file (build-path "tests" f) (output-name f))
       (printf "highlighted ~a -> ~a\n" f (output-name f)))
     files)))


;; Default action: highlight all test files.

(module+ main
  (run-all-tests))
