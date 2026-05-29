#lang racket

;; parser.rkt
;; Luis Enrique Castillo Carrillo A00842390
;; Daniella Vazquez Esparza A00840994
;; Damaris Paola Castrellon Carrillo A01234497
;; Situated Problem 1
;; 29 de Mayo del 2026

(require "tokens.rkt")

(provide parse)



(define (stok-index s) (car s))
(define (stok-type s) (cadr s))
(define (stok-value s) (caddr s))

(define (line-num lr) (car lr))
(define (line-start lr) (cadr lr))
(define (line-indent lr) (caddr lr))
(define (line-stoks lr) (cadddr lr))


;; Lookahead helpers 


(define (peek-type stoks) (if (null? stoks) #f (stok-type (car stoks))))
(define (peek-val stoks) (if (null? stoks) #f (stok-value (car stoks))))

;; does the head token equal a specific operator 
(define (op? stoks val)
  (and (eq? (peek-type stoks) 'operator) (equal? (peek-val stoks) val)))

;; is the head token an operator in the given list
(define (op-in? stoks vals)
  (and (eq? (peek-type stoks) 'operator) (member (peek-val stoks) vals) #t))

;; does the head token equal a specific delimiter 
(define (delim? stoks val)
  (and (eq? (peek-type stoks) 'delimiter) (equal? (peek-val stoks) val)))

;; does the head token equal a specific keyword 
(define (kw? stoks val)
  (and (eq? (peek-type stoks) 'keyword) (equal? (peek-val stoks) val)))

;; is this AST node an 'error node
(define (error-ast? a) (and (pair? a) (eq? (car a) 'error)))


;; Line segmentation


;; build-lines
(define (build-lines toks)
  (let loop ([items (map list (range (length toks)) toks)]
             [line 0] [indent 0] [seen #f] [cur '()] [out '()])
    (cond
      [(null? items)
       (reverse (if (null? cur) out (cons (make-line-record line indent cur) out)))]
      [else
       (let* ([idx (car (car items))]
              [tok (cadr (car items))]
              [ty (token-type tok)]
              [val (token-value tok)])
         (cond
           [(eq? ty 'newline)
            (let ([recs (if (null? cur) out (cons (make-line-record line indent cur) out))])
              (loop (cdr items) (add1 line) 0 #f '() recs))]
           [(eq? ty 'whitespace)
            (loop (cdr items) line (if seen indent (string-length val)) seen cur out)]
           [(eq? ty 'comment)
            (loop (cdr items) line indent #t cur out)]
           [else
            (loop (cdr items) line indent #t (cons (list idx ty val) cur) out)]))])))

;; make-line-record : line-number indent reversed-stoks -> line-record
(define (make-line-record line indent rev-stoks)
  (let ([stoks (reverse rev-stoks)])
    (list line (stok-index (car stoks)) indent stoks)))

;; Greedily takes the leading run of lines whose indent is strictly greater than header-indent
(define (collect-block lines header-indent)
  (let loop ([ls lines] [acc '()])
    (if (and (pair? ls) (> (line-indent (car ls)) header-indent))
        (loop (cdr ls) (cons (car ls) acc))
        (list (reverse acc) ls))))


;; Statement-level parsing 


 
;; Parses a sequence of lines into statements.  
(define (parse-statements lines)
  (if (null? lines)
      '()
      (let ([res (parse-line (car lines) (cdr lines))])
        (cons (car res) (parse-statements (cadr res))))))

 
;; Dispatches on the first significant token of the line.
(define (parse-line lr rest)
  (let* ([stoks (line-stoks lr)]
         [first (car stoks)])
    (cond
      [(kw? stoks "def")    (parse-def lr rest)]
      [(kw? stoks "if")     (parse-if lr rest)]
      [(kw? stoks "while")  (parse-while lr rest)]
      [(kw? stoks "for")    (parse-for lr rest)]
      [(kw? stoks "return") (list (parse-return-line stoks) rest)]
      [else                 (list (parse-simple-line stoks (line-num lr)) rest)])))

 
;; Two-token lookahead splits an assignment from a bare expression statement.
(define (parse-simple-line stoks lnum)
  (if (and (>= (length stoks) 2)
           (eq? (stok-type (car stoks)) 'identifier)
           (eq? (stok-type (cadr stoks)) 'operator)
           (equal? (stok-value (cadr stoks)) "="))
      (let* ([name (stok-value (car stoks))]
             [res (parse-expression (cddr stoks))])
        (list 'assign name (flag-leftover (car res) (cadr res)) lnum))
      (let ([res (parse-expression stoks)])
        (list 'exprstmt (flag-leftover (car res) (cadr res)) lnum))))

(define (parse-return-line stoks)
  (let ([res (parse-expression (cdr stoks))])
    (let ([inner (list 'return (car res))])
      (if (null? (cadr res)) inner (flag-leftover inner (cadr res))))))


;; If significant tokens remain after a complete parse, wrap the node so the first stray token is reported as an error. 
(define (flag-leftover ast leftover)
  (if (null? leftover)
      ast
      (list 'checked ast (list 'error "unexpected token" (car leftover)))))


;; Compound statements

(define (parse-def lr rest)
  (let* ([stoks (line-stoks lr)]
         [name (header-name stoks)]
         [params (extract-params stoks)]
         [blk (collect-block rest (line-indent lr))]
         [body (parse-statements (car blk))])
    (list (list 'funcdef name params body) (cadr blk))))


;; Builds an if node with a list of clauses plus an optional else.
(define (parse-if lr rest)
  (let* ([cnd (clause-cond (line-stoks lr))]
         [blk (collect-block rest (line-indent lr))]
         [body (parse-statements (car blk))])
    (parse-if-rest (list (cons cnd body)) (cadr blk) (line-indent lr))))


;; Consumes any elif/else clauses appearing at the same indent as the if.
(define (parse-if-rest clauses lines if-indent)
  (cond
    [(and (pair? lines) (= (line-indent (car lines)) if-indent)
          (kw? (line-stoks (car lines)) "elif"))
     (let* ([lr (car lines)]
            [cnd (clause-cond (line-stoks lr))]
            [blk (collect-block (cdr lines) (line-indent lr))]
            [body (parse-statements (car blk))])
       (parse-if-rest (append clauses (list (cons cnd body))) (cadr blk) if-indent))]
    [(and (pair? lines) (= (line-indent (car lines)) if-indent)
          (kw? (line-stoks (car lines)) "else"))
     (let* ([lr (car lines)]
            [blk (collect-block (cdr lines) (line-indent lr))]
            [body (parse-statements (car blk))])
       (list (list 'if clauses body) (cadr blk)))]
    [else (list (list 'if clauses #f) lines)]))


(define (parse-while lr rest)
  (let* ([cnd (clause-cond (line-stoks lr))]
         [blk (collect-block rest (line-indent lr))]
         [body (parse-statements (car blk))])
    (list (list 'while cnd body) (cadr blk))))

;; "for" identifier "in" <expression> ":" block.
(define (parse-for lr rest)
  (let* ([stoks (line-stoks lr)]
         [var (header-name stoks)]
         [iter-ast (car (parse-expression (take-until-colon (drop-after-in stoks))))]
         [blk (collect-block rest (line-indent lr))]
         [body (parse-statements (car blk))])
    (list (list 'for var iter-ast body) (cadr blk))))



;; The value of the second significant token if it is an
;; identifier (the function name in def, the loop variable in for); else "?".
(define (header-name stoks)
  (if (and (>= (length stoks) 2) (eq? (stok-type (cadr stoks)) 'identifier))
      (stok-value (cadr stoks))
      "?"))

;; collect identifier names between the first "(" and ")".
(define (extract-params stoks)
  (let loop ([ss stoks] [in #f] [acc '()])
    (cond
      [(null? ss) (reverse acc)]
      [(delim? ss "(") (loop (cdr ss) #t acc)]
      [(delim? ss ")") (reverse acc)]
      [(and in (eq? (stok-type (car ss)) 'identifier))
       (loop (cdr ss) in (cons (stok-value (car ss)) acc))]
      [else (loop (cdr ss) in acc)])))

;; Drop the leading keyword and parse the expression up to ":".
(define (clause-cond stoks)
  (car (parse-expression (take-until-colon (cdr stoks)))))

;; The prefix of stoks before the first ":" delimiter.
(define (take-until-colon stoks)
  (let loop ([ss stoks] [acc '()])
    (cond
      [(null? ss) (reverse acc)]
      [(delim? ss ":") (reverse acc)]
      [else (loop (cdr ss) (cons (car ss) acc))])))

;; The suffix of stoks after the "in" keyword.
(define (drop-after-in stoks)
  (cond
    [(null? stoks) '()]
    [(and (eq? (stok-type (car stoks)) 'keyword)
          (equal? (stok-value (car stoks)) "in"))
     (cdr stoks)]
    [else (drop-after-in (cdr stoks))]))


;; Expression parsing


(define (parse-expression stoks) (parse-comparison stoks))

(define (parse-comparison stoks)
  (let loop ([acc (parse-arith stoks)])
    (let ([ast (car acc)] [rem (cadr acc)])
      (if (op-in? rem '("==" "!=" "<" "<=" ">" ">="))
          (let* ([ops (car rem)]
                 [rhs (parse-arith (cdr rem))])
            (loop (list (mk-binop (stok-value ops) ast (car rhs) ops) (cadr rhs))))
          acc))))


(define (parse-arith stoks)
  (let loop ([acc (parse-term stoks)])
    (let ([ast (car acc)] [rem (cadr acc)])
      (if (op-in? rem '("+" "-"))
          (let* ([ops (car rem)]
                 [rhs (parse-term (cdr rem))])
            (loop (list (mk-binop (stok-value ops) ast (car rhs) ops) (cadr rhs))))
          acc))))


(define (parse-term stoks)
  (let loop ([acc (parse-factor stoks)])
    (let ([ast (car acc)] [rem (cadr acc)])
      (if (op-in? rem '("*" "/" "//" "%"))
          (let* ([ops (car rem)]
                 [rhs (parse-factor (cdr rem))])
            (loop (list (mk-binop (stok-value ops) ast (car rhs) ops) (cadr rhs))))
          acc))))


(define (parse-factor stoks) (parse-power stoks))


(define (parse-power stoks)
  (let* ([base (parse-unary stoks)]
         [rem (cadr base)])
    (if (op? rem "**")
        (let* ([ops (car rem)]
               [rhs (parse-power (cdr rem))])
          (list (mk-binop "**" (car base) (car rhs) ops) (cadr rhs)))
        base)))


(define (parse-unary stoks)
  (cond
    [(op? stoks "-")
     (let* ([ops (car stoks)]
            [operand (parse-unary (cdr stoks))])
       (list (mk-unary "-" (car operand) ops) (cadr operand)))]
    [(kw? stoks "not")
     (let* ([ops (car stoks)]
            [operand (parse-unary (cdr stoks))])
       (list (mk-unary "not" (car operand) ops) (cadr operand)))]
    [else (parse-primary stoks)]))


(define (parse-primary stoks)
  (if (null? stoks)
      (list (list 'error "expected expression" #f) '())
      (let ([s (car stoks)])
        (cond
          [(eq? (stok-type s) 'number)
           (list (list 'num (string->number (stok-value s))) (cdr stoks))]
          [(eq? (stok-type s) 'string)
           (list (list 'str (strip-quotes (stok-value s))) (cdr stoks))]
          [(and (eq? (stok-type s) 'keyword) (equal? (stok-value s) "True"))
           (list (list 'bool #t) (cdr stoks))]
          [(and (eq? (stok-type s) 'keyword) (equal? (stok-value s) "False"))
           (list (list 'bool #f) (cdr stoks))]
          [(and (eq? (stok-type s) 'keyword) (equal? (stok-value s) "None"))
           (list (list 'none) (cdr stoks))]
          [(or (eq? (stok-type s) 'identifier) (eq? (stok-type s) 'builtin))
           (if (delim? (cdr stoks) "(")
               (parse-call (stok-value s) (cdr stoks))
               (list (list 'var (stok-value s)) (cdr stoks)))]
          [(delim? stoks "(")
           (let* ([inner (parse-expression (cdr stoks))]
                  [irem (cadr inner)])
             (if (delim? irem ")")
                 (list (car inner) (cdr irem))
                 (list (list 'error "unclosed parenthesis" s) irem)))]
          [else (list (list 'error "unexpected token" s) stoks)]))))


(define (parse-call name stoks)
  (let ([after-open (cdr stoks)])
    (if (delim? after-open ")")
        (list (list 'call name '()) (cdr after-open))
        (let* ([ar (parse-args after-open)]
               [args (car ar)] [rem (cadr ar)])
          (if (delim? rem ")")
              (list (list 'call name args) (cdr rem))
              (list (list 'error "unclosed argument list" (car stoks)) rem))))))


(define (parse-args stoks)
  (let ([first (parse-expression stoks)])
    (let loop ([acc (list (car first))] [rem (cadr first)])
      (if (delim? rem ",")
          (let ([nxt (parse-expression (cdr rem))])
            (loop (cons (car nxt) acc) (cadr nxt)))
          (list (reverse acc) rem)))))

;; expression-node constructors with error propagation

;; If the right operand failed to parse, report the operator token.
(define (mk-binop op left right op-stok)
  (if (error-ast? right)
      (list 'binop op left (list 'error "expected operand after operator" op-stok))
      (list 'binop op left right)))

;; If the operand failed to parse, report the operator token.
(define (mk-unary op operand op-stok)
  (if (error-ast? operand)
      (list 'unary op (list 'error "expected operand" op-stok))
      (list 'unary op operand)))

;; Remove the surrounding quote characters from a string literal.
(define (strip-quotes s)
  (let ([n (string-length s)])
    (cond
      [(< n 2) s]
      [(and (or (char=? (string-ref s 0) #\') (char=? (string-ref s 0) #\"))
            (char=? (string-ref s 0) (string-ref s (- n 1))))
       (substring s 1 (- n 1))]
      [(or (char=? (string-ref s 0) #\') (char=? (string-ref s 0) #\"))
       (substring s 1 n)]
      [else s])))


;; Error harvesting 

;; Recursively walks an AST (arbitrarily nested) and gathers the original token
;; index of every 'error node. 
(define (collect-error-indices node)
  (cond
    [(and (pair? node) (eq? (car node) 'error))
     (let ([stok (caddr node)])
       (if stok (list (stok-index stok)) '()))]
    [(pair? node)
     (append (collect-error-indices (car node))
             (collect-error-indices (cdr node)))]
    [else '()]))

;; Public entry point. Segments lines, parses statements, and harvests the set
;; of original token indices to highlight as syntax errors.
(define (parse toks)
  (let* ([lines (build-lines toks)]
         [stmts (parse-statements lines)]
         [program (list 'program stmts)]
         [errs (remove-duplicates (collect-error-indices program))])
    (list program errs)))
