#lang racket

;; evaluator.rkt
;; Luis Enrique Castillo Carrillo A00842390
;; Daniella Vazquez Esparza A00840994
;; Damaris Paola Castrellon Carrillo A01234497
;; Situated Problem 1
;; 29 de Mayo del 2026

(provide evaluate result->string)

;; Safety cap on while-loop iterations.
(define MAX-ITER 10000)

;; Value tagging helpers

(define (make-error msg) (list 'eval-error msg))
(define (eval-error? v) (and (pair? v) (eq? (car v) 'eval-error)))
(define (error-msg v) (cadr v))

(define (closure? v) (and (pair? v) (eq? (car v) 'closure)))

(define (make-returned v) (list 'returned v))
(define (returned? v) (and (pair? v) (eq? (car v) 'returned)))
(define (returned-value v) (cadr v))

;; truthy? : value -> boolean 

(define (truthy? v)
  (cond
    [(eval-error? v) #f]
    [(boolean? v) v]
    [(number? v) (not (zero? v))]
    [(string? v) (> (string-length v) 0)]
    [(eq? v 'none) #f]
    [(null? v) #f]
    [else #t]))


;; Environment  


;; extend   
(define (extend env name val) (cons (cons name val) env))

;; lookup 
(define (lookup name env)
  (let ([p (assoc name env)])
    (if p (cdr p) (make-error (string-append "name '" name "' is not defined")))))


;; Core dispatch


 
;; Evaluates a single AST node. Statement nodes thread the environment;  
(define (eval-ast node env)
  (if (not (pair? node))
      (list (make-error "invalid node") env)
      (case (car node)
        [(num)      (list (cadr node) env)]
        [(str)      (list (cadr node) env)]
        [(bool)     (list (cadr node) env)]
        [(none)     (list 'none env)]
        [(var)      (list (lookup (cadr node) env) env)]
        [(binop)    (eval-binop-node node env)]
        [(unary)    (eval-unary-node node env)]
        [(assign)   (eval-assign node env)]
        [(exprstmt) (eval-ast (cadr node) env)]
        [(call)     (eval-call (cadr node) (caddr node) env)]
        [(funcdef)  (eval-funcdef node env)]
        [(if)       (eval-if node env)]
        [(while)    (eval-while-node node env)]
        [(for)      (eval-for-node node env)]
        [(return)   (let ([r (eval-ast (cadr node) env)])
                      (list (make-returned (car r)) (cadr r)))]
        [(checked)  (eval-ast (cadr node) env)]
        [(error)    (list (make-error (cadr node)) env)]
        [else       (list (make-error "unknown node") env)])))

 
;; Evaluates a block of statements in sequence, threading the environment. 
(define (eval-stmts stmts env)
  (let loop ([ss stmts] [env env] [last 'none])
    (if (null? ss)
        (list last env)
        (let* ([r (eval-ast (car ss) env)]
               [val (car r)]
               [new-env (cadr r)])
          (if (returned? val)
              (list val new-env)
              (loop (cdr ss) new-env val))))))


;; Statements

 
(define (eval-assign node env)
  (let* ([name (cadr node)]
         [r (eval-ast (caddr node) env)]
         [val (car r)])
    (list val (extend (cadr r) name val))))
 
;; Stores a closure capturing the current environment.  
(define (eval-funcdef node env)
  (let ([closure (list 'closure (caddr node) (cadddr node) env)])
    (list 'none (extend env (cadr node) closure))))

 
;; Tries each clause in order;  
(define (eval-if node env)
  (let ([clauses (cadr node)] [else-block (caddr node)])
    (let loop ([cs clauses])
      (if (null? cs)
          (if else-block (eval-stmts else-block env) (list 'none env))
          (let* ([clause (car cs)]
                 [cv (car (eval-ast (car clause) env))])
            (if (truthy? cv)
                (eval-stmts (cdr clause) env)
                (loop (cdr cs))))))))

 
;; Recursively re-evaluates the condition and body, threading env.
(define (eval-while-node node env)
  (let ([cond-ast (cadr node)] [body (caddr node)])
    (let loop ([env env] [n 0])
      (cond
        [(> n MAX-ITER) (list (make-error "max iterations exceeded") env)]
        [(truthy? (car (eval-ast cond-ast env)))
         (let* ([r (eval-stmts body env)]
                [val (car r)])
           (if (returned? val)
               (list val (cadr r))
               (loop (cadr r) (add1 n))))]
        [else (list 'none env)]))))

 
;; Evaluates the iterable to a list, then recurses over it binding `var` in a
;; freshly extended env each pass, threading assignments forward.
(define (eval-for-node node env)
  (let* ([var (cadr node)]
         [iter-val (car (eval-ast (caddr node) env))]
         [body (cadddr node)])
    (cond
      [(eval-error? iter-val) (list iter-val env)]
      [(not (list? iter-val)) (list (make-error "object is not iterable") env)]
      [else
       (let loop ([items iter-val] [env env])
         (if (null? items)
             (list 'none env)
             (let* ([r (eval-stmts body (extend env var (car items)))]
                    [val (car r)])
               (if (returned? val)
                   (list val (cadr r))
                   (loop (cdr items) (cadr r))))))])))


;; Calls  

 
(define (eval-call name arg-asts env)
  (let ([args (map (lambda (a) (car (eval-ast a env))) arg-asts)])
    (cond
      [(builtin-fn? name) (list (apply-builtin name args) env)]
      [else
       (let ([clo (lookup name env)])
         (if (closure? clo)
             (list (apply-closure clo name args) env)
             (list (if (eval-error? clo)
                       clo
                       (make-error (string-append "'" name "' is not callable")))
                   env)))])))

 
;; Binds parameters to arguments on top of the closure's captured env, plus the
;; function's own name, then evaluates the body.
(define (apply-closure clo name args)
  (let* ([params (cadr clo)]
         [body (caddr clo)]
         [cap-env (cadddr clo)]
         [self-env (extend cap-env name clo)]
         [bound (bind-params params args self-env)]
         [r (eval-stmts body bound)]
         [val (car r)])
    (if (returned? val) (returned-value val) val)))

 
;; Pairs positional parameters with argument values.
(define (bind-params params args env)
  (if (or (null? params) (null? args))
      env
      (bind-params (cdr params) (cdr args)
                   (extend env (car params) (car args)))))

;; Figures out if the name is a supported built-in function
(define (builtin-fn? name)
  (and (member name '("range" "len" "int" "float" "str" "abs"
                      "print" "min" "max" "sqrt")) #t))


;; Errors in any argument propagate. 
(define (apply-builtin name args)
  (cond
    [(ormap eval-error? args) (findf eval-error? args)]
    [(string=? name "abs")
     (if (and (pair? args) (number? (car args)))
         (abs (car args)) (make-error "abs expects a number"))]
    [(string=? name "range") (build-range args)]
    [(string=? name "len")
     (cond [(null? args) (make-error "len expects an argument")]
           [(string? (car args)) (string-length (car args))]
           [(list? (car args)) (length (car args))]
           [else (make-error "object has no length")])]
    [(string=? name "int")
     (if (and (pair? args) (number? (car args)))
         (inexact->exact (truncate (car args))) (make-error "int expects a number"))]
    [(string=? name "float")
     (if (and (pair? args) (number? (car args)))
         (exact->inexact (car args)) (make-error "float expects a number"))]
    [(string=? name "str") (if (pair? args) (result->string (car args)) "")]
    [(string=? name "min") (if (pair? args) (apply min args) (make-error "min needs args"))]
    [(string=? name "max") (if (pair? args) (apply max args) (make-error "max needs args"))]
    [(string=? name "sqrt")
     (if (and (pair? args) (number? (car args)))
         (sqrt (car args)) (make-error "sqrt expects a number"))]
    [(string=? name "print") 'none]
    [else (make-error (string-append "unknown builtin " name))]))


;; Mirrors Python range
(define (build-range args)
  (cond
    [(andmap exact-integer? args)
     (cond
       [(= (length args) 1) (range (car args))]
       [(= (length args) 2) (range (car args) (cadr args))]
       [(= (length args) 3) (range (car args) (cadr args) (caddr args))]
       [else (make-error "range expects 1-3 integer arguments")])]
    [else (make-error "range expects integer arguments")]))


;; Operators


;; eval-binop-node
(define (eval-binop-node node env)
  (let ([l (car (eval-ast (caddr node) env))]
        [r (car (eval-ast (cadddr node) env))])
    (list (apply-binop (cadr node) l r) env)))


;; Comparisons return booleans
(define (apply-binop op l r)
  (cond
    [(eval-error? l) l]
    [(eval-error? r) r]
    [(member op '("==" "!=" "<" "<=" ">" ">=")) (apply-compare op l r)]
    [(not (and (number? l) (number? r))) (make-error "unsupported operand types")]
    [(and (member op '("/" "//" "%")) (zero? r)) (make-error "division by zero")]
    [(string=? op "+") (+ l r)]
    [(string=? op "-") (- l r)]
    [(string=? op "*") (* l r)]
    [(string=? op "/") (/ l r)]
    [(string=? op "//") (if (and (integer? l) (integer? r))
                            (quotient l r) (floor (/ l r)))]
    [(string=? op "%") (if (and (integer? l) (integer? r))
                           (modulo l r) (- l (* (floor (/ l r)) r)))]
    [(string=? op "**") (expt l r)]
    [else (make-error (string-append "unknown operator " op))]))

;; apply-compare 
(define (apply-compare op l r)
  (cond
    [(string=? op "==") (equal-vals? l r)]
    [(string=? op "!=") (not (equal-vals? l r))]
    [(not (and (number? l) (number? r))) (make-error "unorderable values")]
    [(string=? op "<") (< l r)]
    [(string=? op "<=") (<= l r)]
    [(string=? op ">") (> l r)]
    [(string=? op ">=") (>= l r)]
    [else (make-error "unknown comparison")]))

;; equal-vals
(define (equal-vals? l r)
  (if (and (number? l) (number? r)) (= l r) (equal? l r)))

;; eval-unary-node 
(define (eval-unary-node node env)
  (let ([v (car (eval-ast (caddr node) env))])
    (list (apply-unary (cadr node) v) env)))

;; apply-unary
(define (apply-unary op v)
  (cond
    [(eval-error? v) v]
    [(string=? op "-") (if (number? v) (- v) (make-error "bad operand for unary -"))]
    [(string=? op "not") (not (truthy? v))]
    [else (make-error (string-append "unknown unary " op))]))


;; Result formatting + public entry


;;renders a value the way Python would
(define (result->string v)
  (cond
    [(eval-error? v) (error-msg v)]
    [(eq? v #t) "True"]
    [(eq? v #f) "False"]
    [(eq? v 'none) "None"]
    [(string? v) v]
    [(and (number? v) (exact? v) (not (integer? v)))
     (number->string (exact->inexact v))]
    [(number? v) (number->string v)]
    [(closure? v) "<function>"]
    [(list? v) (string-append "[" (string-join (map result->string v) ", ") "]")]
    [else (format "~a" v)]))


;; Threads the environment through every top-level statement.
(define (eval-program stmts)
  (let loop ([ss stmts] [env '()] [badges '()])
    (if (null? ss)
        (list env (reverse badges))
        (let* ([stmt (car ss)]
               [r (eval-ast stmt env)]
               [val (car r)]
               [new-env (cadr r)])
          (if (and (pair? stmt) (eq? (car stmt) 'exprstmt))
              (loop (cdr ss) new-env
                    (cons (cons (caddr stmt) (result->string val)) badges))
              (loop (cdr ss) new-env badges))))))


;; Public entry point
(define (evaluate program-ast)
  (if (and (pair? program-ast) (eq? (car program-ast) 'program))
      (eval-program (cadr program-ast))
      (list '() '())))
