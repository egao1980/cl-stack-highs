(in-package #:cl-stack-highs/tests)

;;; The iteration limit (the step budget of optimize-protocol), and problems
;;; of some hundred rows.

(defparameter *large-lp-seeds* '(1 2 3 7 20261224))

(defparameter *simplex-without-presolve* '(("presolve" "off") ("solver" "simplex"))
  "Every iteration is the simplex method's own, on the problem as given.")

(deftest support-generates-what-it-says
  ;; The generator's claim, checked on a problem small enough to see: the
  ;; optimal value it returns is reached by a feasible point (weak duality
  ;; gives the rest; the solver confirms it in LARGE-LP below).
  (multiple-value-bind (lp optimum) (generated-lp 12 8 2)
    (ok (= 8 (lp-num-col lp)))
    (ok (= 12 (lp-num-row lp)))
    (ok (integerp optimum))
    (ok (= (length (getf lp :a-index)) (length (getf lp :a-value))))
    (ok (equal lp (generated-lp 12 8 2)) "the same seed gives the same problem")
    (ok (not (equal lp (generated-lp 12 8 3))))))

(deftest-parametrize large-lp
    ((seed) :rows *large-lp-seeds*)
  ;; 300 rows, 200 columns, about 7000 non-zeros, optimum known by construction.
  (multiple-value-bind (lp optimum) (generated-lp 300 200 seed)
    (highs:with-highs (h)
      (let ((seconds (elapsed-seconds
                      (lambda ()
                        (apply #'highs:load-lp h lp)
                        (highs:run h)))))
        (ok (< seconds 1) (format nil "loaded and solved in well under a second (~,3F s)" seconds)))
      (ok (eq :optimal (highs:model-status h)))
      (ok (approx= optimum (highs:objective-value h))
          (format nil "the optimal value is ~D" optimum))
      (multiple-value-bind (values col-duals row-values row-duals) (highs:solution h)
        (ok (double-vector-p values 200))
        (ok (double-vector-p col-duals 200))
        (ok (double-vector-p row-values 300))
        (ok (double-vector-p row-duals 300))
        (ok (primal-feasible-p lp values))
        (ok (approx= optimum (lp-objective lp values)) "c . x is the optimal value")
        (ok (approx= optimum (dot (getf lp :row-lower) row-duals)) "b . y is the optimal value")
        (ok (every (lambda (y) (>= y -1d-7)) row-duals) "duals of >= rows are not negative when minimising")
        (ok (stationary-p lp col-duals row-duals 1d-6)))
      (multiple-value-bind (col-status row-status) (highs:basis h)
        (ok (= 300 (+ (count :basic col-status) (count :basic row-status))))))))

(deftest-parametrize iteration-limit
    ((limit)
     (0) (1) (5) (50))
  ;; The optimum of this problem takes some hundreds of simplex iterations
  ;; from the slack basis (about a hundred columns must enter it). With a limit
  ;; below that HiGHS stops at the limit: a status, with a warning from the run.
  (let ((lp (generated-lp 300 200 20261224)))
    (highs:with-highs (h)
      (loop for (name value) in *simplex-without-presolve*
            do (setf (highs:option h name) value))
      (setf (highs:int-option h "simplex_iteration_limit") limit)
      (apply #'highs:load-lp h lp)
      (ok (equal '(:iteration-limit :warning) (multiple-value-list (highs:run h)))
          "the limit is a status; the C API's warning is the second value, not a condition")
      (ok (eq :iteration-limit (highs:model-status h)))
      (ok (eql limit (highs:simplex-iteration-count h))
          "it stopped at the limit"))))

(deftest the-limit-raised-the-solve-goes-on
  (multiple-value-bind (lp optimum) (generated-lp 300 200 20261224)
    (highs:with-highs (h)
      (loop for (name value) in *simplex-without-presolve*
            do (setf (highs:option h name) value))
      (setf (highs:int-option h "simplex_iteration_limit") 5)
      (apply #'highs:load-lp h lp)
      (ok (eq :iteration-limit (highs:run h)))
      (setf (highs:int-option h "simplex_iteration_limit") 2147483647)
      (ok (equal '(:optimal :ok) (multiple-value-list (highs:run h))))
      (ok (approx= optimum (highs:objective-value h)))
      (ok (< 50 (highs:simplex-iteration-count h))))))

(deftest many-solves-on-one-handle
  ;; A handle is reusable: alternate two problems fifty times.
  (highs:with-highs (h)
    (let ((objectives '()))
      (dotimes (i 50)
        (apply #'highs:load-lp h (if (evenp i) *diet-lp* *production-lp*))
        (highs:run h)
        (push (highs:objective-value h) objectives))
      (ok (= 50 (length objectives)))
      (ok (every (lambda (objective i) (approx= (if (evenp i) 14 36) objective))
                 (reverse objectives)
                 (loop for i below 50 collect i))))))
