(in-package #:cl-stack-highs/tests)

;;; The handle of the safe layer: MAKE-HIGHS / CLOSE-HIGHS, WITH-HIGHS, and
;;; what a closed handle does.

(deftest make-and-close
  (let ((h (highs:make-highs)))
    (ok (typep h 'highs:highs))
    (ok (eq t (highs:highs-open-p h)))
    (ok (cffi:pointerp (highs:highs-pointer h)))
    (ok (not (cffi:null-pointer-p (highs:highs-pointer h))))
    (ok (eq t (highs:close-highs h)) "T: it was open")
    (ok (null (highs:highs-open-p h)))
    (ok (null (highs:close-highs h)) "NIL: already closed; closing twice is harmless")
    (ok (null (highs:highs-open-p h)))))

(deftest handles-are-distinct
  (let ((a (highs:make-highs))
        (b (highs:make-highs)))
    (unwind-protect
         (progn
           (ok (not (eq a b)))
           (ok (not (cffi:pointer-eq (highs:highs-pointer a) (highs:highs-pointer b))))
           (highs:close-highs a)
           (ok (highs:highs-open-p b) "closing one leaves the other open")
           (ok (= 0 (highs:num-col b))))
      (highs:close-highs a)
      (highs:close-highs b))))

(deftest output-is-off-by-default
  ;; HiGHS logs to stdout unless output_flag is false. The safe layer turns
  ;; it off when it creates the solver; :output t leaves HiGHS's default (on).
  (let ((h (highs:make-highs)))
    (unwind-protect (ok (null (highs:bool-option h "output_flag")))
      (highs:close-highs h)))
  (let ((h (highs:make-highs :output nil)))
    (unwind-protect (ok (null (highs:bool-option h "output_flag")))
      (highs:close-highs h)))
  (let ((h (highs:make-highs :output t)))
    (unwind-protect (ok (eq t (highs:bool-option h "output_flag")))
      (highs:close-highs h)))
  (ok (null (highs:with-highs (h) (highs:bool-option h "output_flag"))))
  (ok (eq t (highs:with-highs (h :output t) (highs:bool-option h "output_flag")))))

(deftest with-highs-returns-the-values-of-its-body
  (ok (equal '(1 2 t)
             (multiple-value-list
              (highs:with-highs (h)
                (values 1 2 (highs:highs-open-p h))))))
  (ok (equal '(:a :b)
             (multiple-value-list
              (highs:call-with-highs (lambda (h)
                                       (declare (ignore h))
                                       (values :a :b))))))
  (ok (eq t (highs:call-with-highs (lambda (h) (highs:bool-option h "output_flag"))
                                   :output t))))

(deftest with-highs-closes-on-normal-exit
  (let ((seen nil))
    (highs:with-highs (h)
      (setf seen h)
      (ok (highs:highs-open-p h)))
    (ok (typep seen 'highs:highs))
    (ok (null (highs:highs-open-p seen)))))

(deftest with-highs-closes-on-throw
  (let ((seen nil))
    (ok (eq :thrown
            (catch 'out
              (highs:with-highs (h)
                (setf seen h)
                (throw 'out :thrown)))))
    (ok (typep seen 'highs:highs))
    (ok (null (highs:highs-open-p seen)))))

(deftest with-highs-closes-on-return-from
  (let ((seen nil))
    (ok (eq :returned
            (block out
              (highs:with-highs (h)
                (setf seen h)
                (return-from out :returned)))))
    (ok (typep seen 'highs:highs))
    (ok (null (highs:highs-open-p seen)))))

(deftest with-highs-closes-on-error
  (let ((seen nil))
    (ok (eq :handled
            (handler-case
                (highs:with-highs (h)
                  (setf seen h)
                  (error "an error of the caller's, mid-solve"))
              (simple-error () :handled))))
    (ok (typep seen 'highs:highs))
    (ok (null (highs:highs-open-p seen)))))

(deftest with-highs-closes-after-a-highs-error
  ;; The unwind from the binding's own error releases the solver too, and a
  ;; model was loaded by then.
  (let ((seen nil))
    (ok (eq :handled
            (handler-case
                (highs:with-highs (h)
                  (setf seen h)
                  (apply #'highs:load-lp h *diet-lp*)
                  (highs:option h "no_such_option"))
              (highs:highs-error () :handled))))
    (ok (typep seen 'highs:highs))
    (ok (null (highs:highs-open-p seen)))))

(deftest with-highs-tolerates-a-close-in-its-body
  (ok (eq :done
          (highs:with-highs (h)
            (highs:close-highs h)
            :done))
      "the handle is not destroyed a second time"))

(deftest with-highs-nests
  (highs:with-highs (outer)
    (highs:with-highs (inner)
      (apply #'highs:load-lp inner *diet-lp*)
      (ok (= 2 (highs:num-col inner)))
      (ok (= 0 (highs:num-col outer)) "each handle has its own model"))
    (ok (highs:highs-open-p outer))))

(deftest many-handles-with-non-local-exits
  ;; Three hundred solvers, each left by a throw after a solve: every one is
  ;; closed, and the library is still sound afterwards.
  (let ((handles '()))
    (dotimes (i 300)
      (catch 'out
        (highs:with-highs (h)
          (push h handles)
          (apply #'highs:load-lp h *diet-lp*)
          (highs:run h)
          (throw 'out nil))))
    (ok (= 300 (length handles)))
    (ok (notany #'highs:highs-open-p handles)))
  (with-solved (h status *diet-lp*)
    (ok (eq :optimal status))
    (ok (approx= 14 (highs:objective-value h)))))

(deftest conditions
  (ok (subtypep 'highs:highs-error 'error))
  (ok (subtypep 'highs:highs-closed-error 'highs:highs-error))
  (ok (subtypep 'highs:highs-argument-error 'highs:highs-error)))

(deftest-parametrize closed-handle
    ((operation)
     :ids ("highs-pointer" "run" "model-status" "solution" "basis" "dual-ray" "primal-ray"
           "num-col" "num-row" "num-nz" "load-lp"
           "option" "setf-option" "option-type"
           "bool-option" "int-option" "double-option" "string-option"
           "info" "simplex-iteration-count" "objective-value")
     ((lambda (h) (highs:highs-pointer h)))
     ((lambda (h) (highs:run h)))
     ((lambda (h) (highs:model-status h)))
     ((lambda (h) (highs:solution h)))
     ((lambda (h) (highs:basis h)))
     ((lambda (h) (highs:dual-ray h)))
     ((lambda (h) (highs:primal-ray h)))
     ((lambda (h) (highs:num-col h)))
     ((lambda (h) (highs:num-row h)))
     ((lambda (h) (highs:num-nz h)))
     ((lambda (h) (apply #'highs:load-lp h *diet-lp*)))
     ((lambda (h) (highs:option h "presolve")))
     ((lambda (h) (setf (highs:option h "presolve") "off")))
     ((lambda (h) (highs:option-type h "presolve")))
     ((lambda (h) (highs:bool-option h "output_flag")))
     ((lambda (h) (highs:int-option h "simplex_iteration_limit")))
     ((lambda (h) (highs:double-option h "time_limit")))
     ((lambda (h) (highs:string-option h "presolve")))
     ((lambda (h) (highs:info h "simplex_iteration_count")))
     ((lambda (h) (highs:simplex-iteration-count h)))
     ((lambda (h) (highs:objective-value h))))
  ;; A closed handle never reaches the C API: its pointer is gone.
  (let ((h (highs:make-highs)))
    (highs:close-highs h)
    (let ((condition (handler-case (progn (funcall operation h) nil)
                       (highs:highs-closed-error (c) c))))
      (ok (typep condition 'highs:highs-closed-error))
      (ok (typep condition 'highs:highs-error))
      (ok (plusp (length (princ-to-string condition))) "it has a report"))))
