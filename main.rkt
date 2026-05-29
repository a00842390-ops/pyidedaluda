#lang racket

;; ============================================================================
;; main.rkt
;; ----------------------------------------------------------------------------
;; Entry point. Orchestrates the whole pipeline:
;;
;;     read source  ->  lex  ->  parse  ->  evaluate  ->  re-tag errors
;;                   ->  build HTML body (with result badges)  ->  wrap  ->  write
;;
;; File reading and writing are the ONLY side-effecting operations in the whole
;; project; every other module is pure. `highlight-file` processes one file;
;; `run-all-tests` processes every .py file in tests/ into outputs/.
;; ============================================================================

(require racket/port
         racket/file
         "lexer.rkt"
         "parser.rkt"
         "evaluator.rkt"
         "html-writer.rkt")

(provide highlight-file run-all-tests)

;; ----------------------------------------------------------------------------
;; I/O boundary
;; ----------------------------------------------------------------------------

;; read-source : path -> string
;; Reads the full contents of a file as one string, then closes the port.
(define (read-source path)
  (let* ([in (open-input-file path)]
         [contents (port->string in)])
    (close-input-port in)
    contents))

;; write-output : path string -> void
;; Writes content to a file, replacing any existing file at that path.
(define (write-output path content)
  (with-output-to-file path #:exists 'replace
    (lambda () (display content))))

;; ----------------------------------------------------------------------------
;; Pipeline
;; ----------------------------------------------------------------------------

;; safe-evaluate : program-ast -> (list final-env badges)
;; Wraps evaluation so that any unexpected failure degrades to "no badges"
;; rather than aborting the whole run (the evaluator already returns error
;; values, so this is only a last-resort safety net).
(define (safe-evaluate program)
  (with-handlers ([exn:fail? (lambda (_e) (list '() '()))])
    (evaluate program)))

;; highlight-file : in-path out-path -> void
;; Runs the full read -> lex -> parse -> eval -> highlight pipeline for one file.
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

;; ----------------------------------------------------------------------------
;; Batch driver
;; ----------------------------------------------------------------------------

;; output-name : filename -> out-path
;; Maps "test1_arithmetic.py" -> "outputs/test1.html" (keeps the testN prefix);
;; for any other name it just swaps the .py extension for .html.
(define (output-name f)
  (let ([m (regexp-match #rx"^(test[0-9]+)" f)])
    (if m
        (string-append "outputs/" (cadr m) ".html")
        (string-append "outputs/" (regexp-replace #rx"[.]py$" f ".html")))))

;; py-file? : filename -> boolean
(define (py-file? f) (regexp-match? #rx"[.]py$" f))

;; run-all-tests : -> void
;; Highlights every .py file under tests/ into outputs/. Uses for-each (a
;; higher-order function) over the directory listing — no imperative loop.
(define (run-all-tests)
  (make-directory* "outputs")
  (let ([files (sort (filter py-file? (map path->string (directory-list "tests")))
                     string<?)])
    (for-each
     (lambda (f)
       (highlight-file (build-path "tests" f) (output-name f))
       (printf "highlighted ~a -> ~a\n" f (output-name f)))
     files)))

;; ----------------------------------------------------------------------------
;; Default action: highlight all test files.
;; ----------------------------------------------------------------------------
(module+ main
  (run-all-tests))
