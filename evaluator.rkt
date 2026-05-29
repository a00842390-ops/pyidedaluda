#lang racket

;; ============================================================================
;; evaluator.rkt
;; ----------------------------------------------------------------------------
;; A small, purely functional interpreter for the parsed AST.
;;
;; Core ideas
;; ----------
;; * eval-ast : node env -> (list value new-env). The environment is an
;;   immutable association list; assignments return an EXTENDED env (via cons),
;;   they never mutate. Same input always yields the same output.
;; * Values are Racket integers / rationals / reals / booleans / strings, the
;;   symbol 'none, closures (list 'closure params body env), and error values
;;   (list 'eval-error message). Errors are VALUES that propagate — never
;;   exceptions — so division by zero or an unbound name yields a badge, not a
;;   crash.
;; * Early `return` is modelled with a "returned" marker value that bubbles up
;;   out of nested blocks/loops until apply-closure unwraps it.
;; * Loops are evaluated by RECURSION (no imperative loops). `while` is capped
;;   at MAX-ITER iterations to stay safe.
;;
;; Public: (evaluate program-ast) -> (list final-env badges) where badges is an
;; assoc list (line-number . result-string) for each top-level expression.
;; ============================================================================

(provide evaluate result->string)

;; Safety cap on while-loop iterations.
(define MAX-ITER 10000)

;; ----------------------------------------------------------------------------
;; Value tagging helpers
;; ----------------------------------------------------------------------------

(define (make-error msg) (list 'eval-error msg))
(define (eval-error? v) (and (pair? v) (eq? (car v) 'eval-error)))
(define (error-msg v) (cadr v))

(define (closure? v) (and (pair? v) (eq? (car v) 'closure)))

(define (make-returned v) (list 'returned v))
(define (returned? v) (and (pair? v) (eq? (car v) 'returned)))
(define (returned-value v) (cadr v))

;; truthy? : value -> boolean  (Python-like truthiness)
(define (truthy? v)
  (cond
    [(eval-error? v) #f]
    [(boolean? v) v]
    [(number? v) (not (zero? v))]
    [(string? v) (> (string-length v) 0)]
    [(eq? v 'none) #f]
    [(null? v) #f]
    [else #t]))

;; ----------------------------------------------------------------------------
;; Environment (immutable association list)
;; ----------------------------------------------------------------------------

;; extend : env string value -> env   (new binding shadows old; never mutates)
(define (extend env name val) (cons (cons name val) env))

;; lookup : string env -> value   (unbound name yields an error value)
(define (lookup name env)
  (let ([p (assoc name env)])
    (if p (cdr p) (make-error (string-append "name '" name "' is not defined")))))

;; ----------------------------------------------------------------------------
;; Core dispatch
;; ----------------------------------------------------------------------------

;; eval-ast : node env -> (list value new-env)
;; Evaluates a single AST node. Statement nodes thread the environment; the
;; 'checked wrapper (parser leftover-error guard) is transparent to evaluation.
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

;; eval-stmts : (listof node) env -> (list value new-env)
;; Evaluates a block of statements in sequence, threading the environment. If a
;; statement produces a "returned" marker, evaluation stops and the marker is
;; propagated so the enclosing function can unwrap it.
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

;; ----------------------------------------------------------------------------
;; Statements
;; ----------------------------------------------------------------------------

;; eval-assign : (list 'assign name expr lnum) env -> (list value new-env)
(define (eval-assign node env)
  (let* ([name (cadr node)]
         [r (eval-ast (caddr node) env)]
         [val (car r)])
    (list val (extend (cadr r) name val))))

;; eval-funcdef : (list 'funcdef name params body) env -> (list 'none new-env)
;; Stores a closure capturing the current environment. Recursion is enabled at
;; call time by re-binding the function's own name (see apply-closure).
(define (eval-funcdef node env)
  (let ([closure (list 'closure (caddr node) (cadddr node) env)])
    (list 'none (extend env (cadr node) closure))))

;; eval-if : (list 'if clauses else-block) env -> (list value new-env)
;; Tries each (cond . block) clause in order; runs the first truthy block, else
;; the else-block (if any). A return inside a block propagates outward.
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

;; eval-while-node : (list 'while cond body) env -> (list value new-env)
;; Recursively re-evaluates the condition and body, threading env. Capped at
;; MAX-ITER iterations; a return inside the body propagates out.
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

;; eval-for-node : (list 'for var iter body) env -> (list value new-env)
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

;; ----------------------------------------------------------------------------
;; Calls (built-ins and user-defined closures)
;; ----------------------------------------------------------------------------

;; eval-call : name (listof arg-ast) env -> (list value new-env)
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

;; apply-closure : closure name (listof value) -> value
;; Binds parameters to arguments on top of the closure's captured env, plus the
;; function's own name (so recursion resolves), then evaluates the body. The
;; body's "returned" marker is unwrapped to the plain value here.
(define (apply-closure clo name args)
  (let* ([params (cadr clo)]
         [body (caddr clo)]
         [cap-env (cadddr clo)]
         [self-env (extend cap-env name clo)]
         [bound (bind-params params args self-env)]
         [r (eval-stmts body bound)]
         [val (car r)])
    (if (returned? val) (returned-value val) val)))

;; bind-params : (listof string) (listof value) env -> env
;; Pairs positional parameters with argument values.
(define (bind-params params args env)
  (if (or (null? params) (null? args))
      env
      (bind-params (cdr params) (cdr args)
                   (extend env (car params) (car args)))))

;; builtin-fn? : is this name a supported built-in function?
(define (builtin-fn? name)
  (and (member name '("range" "len" "int" "float" "str" "abs"
                      "print" "min" "max" "sqrt")) #t))

;; apply-builtin : name (listof value) -> value
;; Errors in any argument propagate. Each built-in guards its argument types so
;; a bad call yields an error value rather than raising.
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

;; build-range : (listof value) -> list | error
;; Mirrors Python range(stop) / range(start,stop) / range(start,stop,step).
(define (build-range args)
  (cond
    [(andmap exact-integer? args)
     (cond
       [(= (length args) 1) (range (car args))]
       [(= (length args) 2) (range (car args) (cadr args))]
       [(= (length args) 3) (range (car args) (cadr args) (caddr args))]
       [else (make-error "range expects 1-3 integer arguments")])]
    [else (make-error "range expects integer arguments")]))

;; ----------------------------------------------------------------------------
;; Operators
;; ----------------------------------------------------------------------------

;; eval-binop-node : (list 'binop op left right) env -> (list value new-env)
(define (eval-binop-node node env)
  (let ([l (car (eval-ast (caddr node) env))]
        [r (car (eval-ast (cadddr node) env))])
    (list (apply-binop (cadr node) l r) env)))

;; apply-binop : op-string value value -> value
;; Comparisons return booleans; arithmetic guards types and division by zero.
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

;; apply-compare : op-string value value -> boolean | error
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

;; equal-vals? : numeric-aware equality (2 == 2.0 is true; else structural).
(define (equal-vals? l r)
  (if (and (number? l) (number? r)) (= l r) (equal? l r)))

;; eval-unary-node : (list 'unary op operand) env -> (list value new-env)
(define (eval-unary-node node env)
  (let ([v (car (eval-ast (caddr node) env))])
    (list (apply-unary (cadr node) v) env)))

;; apply-unary : op-string value -> value
(define (apply-unary op v)
  (cond
    [(eval-error? v) v]
    [(string=? op "-") (if (number? v) (- v) (make-error "bad operand for unary -"))]
    [(string=? op "not") (not (truthy? v))]
    [else (make-error (string-append "unknown unary " op))]))

;; ----------------------------------------------------------------------------
;; Result formatting + public entry
;; ----------------------------------------------------------------------------

;; result->string : value -> string  (renders a value the way Python would)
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

;; eval-program : (listof stmt) -> (list final-env badges)
;; Threads the environment through every top-level statement. Each top-level
;; expression statement contributes a (line-number . result-string) badge.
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

;; evaluate : program-ast -> (list final-env badges)
;; Public entry point. Accepts the (program ...) node from the parser.
(define (evaluate program-ast)
  (if (and (pair? program-ast) (eq? (car program-ast) 'program))
      (eval-program (cadr program-ast))
      (list '() '())))
