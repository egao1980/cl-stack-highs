(in-package #:cl-stack-highs/tests)

;;; Loading a linear program from Lisp sequences, solving it, and reading the
;;; answer: values, duals, the objective and the basis. The expected numbers
;;; are worked out by hand in the docstrings of the problems (support.lisp).

(deftest infinity
  (let ((infinity (highs:infinity)))
    (ok (typep infinity 'double-float))
    (ok (> infinity most-positive-double-float))
    (ok (< (- infinity) most-negative-double-float))
    (ok (= infinity (highs:infinity)))))

(deftest an-empty-handle
  (highs:with-highs (h)
    (ok (= 0 (highs:num-col h)))
    (ok (= 0 (highs:num-row h)))
    (ok (= 0 (highs:num-nz h)))
    (ok (eq :notset (highs:model-status h)))
    (ok (equal '(:model-empty :ok) (multiple-value-list (highs:run h)))
        "running no model is not an error: the status says so")
    (ok (eq :model-empty (highs:model-status h)))))

(deftest load-lp-sets-the-model
  (highs:with-highs (h)
    (ok (eq h (apply #'highs:load-lp h *production-lp*)) "LOAD-LP returns the handle")
    (ok (= 2 (highs:num-col h)))
    (ok (= 3 (highs:num-row h)))
    (ok (= 4 (highs:num-nz h)))
    (ok (eq :notset (highs:model-status h)) "loaded, not solved")
    (ok (signals (highs:solution h) 'highs:highs-error) "no solution before a run")
    (ok (signals (highs:basis h) 'highs:highs-error) "no basis before a run")))

(deftest-parametrize optimal
    ((lp options objective col-value row-value col-dual row-dual col-basis row-basis)
     :ids ("production" "production-rowwise" "production-no-presolve"
           "diet" "diet-no-presolve" "mixed-bounds" "mixed-bounds-no-presolve")
     (*production-lp* '() 36 '(2 6) '(2 12 18) '(0 0) '(0 3/2 1)
                      #(:basic :basic) #(:basic :upper :upper))
     (*production-lp-rowwise* '() 36 '(2 6) '(2 12 18) '(0 0) '(0 3/2 1)
                              #(:basic :basic) #(:basic :upper :upper))
     (*production-lp* '(("presolve" "off") ("solver" "simplex")) 36 '(2 6) '(2 12 18) '(0 0) '(0 3/2 1)
                      #(:basic :basic) #(:basic :upper :upper))
     (*diet-lp* '() 14 '(3 1) '(4 6) '(0 0) '(3/2 1/2)
                #(:basic :basic) #(:lower :lower))
     (*diet-lp* '(("presolve" "off") ("solver" "simplex")) 14 '(3 1) '(4 6) '(0 0) '(3/2 1/2)
                #(:basic :basic) #(:lower :lower))
     (*mixed-bounds-lp* '() 3 '(1 1 0) '(2) '(-1 0 1) '(2)
                        #(:upper :basic :lower) #(:lower))
     (*mixed-bounds-lp* '(("presolve" "off") ("solver" "simplex")) 3 '(1 1 0) '(2) '(-1 0 1) '(2)
                        #(:upper :basic :lower) #(:lower)))
  (highs:with-highs (h)
    (loop for (name value) in options
          do (setf (highs:option h name) value))
    (apply #'highs:load-lp h lp)
    (ok (equal '(:optimal :ok) (multiple-value-list (highs:run h)))
        "RUN returns the model status and the run status")
    (ok (eq :optimal (highs:model-status h)))
    (ok (approx= objective (highs:objective-value h)))
    (multiple-value-bind (values col-duals row-values row-duals) (highs:solution h)
      ;; the numbers worked out by hand; VECTOR-APPROX= also demands
      ;; (simple-array double-float (*)) of the right length
      (ok (vector-approx= col-value values) "column values")
      (ok (vector-approx= col-dual col-duals) "column duals (reduced costs)")
      (ok (vector-approx= row-value row-values) "row values")
      (ok (vector-approx= row-dual row-duals) "row duals")
      ;; and what must hold between them, whatever the numbers
      (ok (primal-feasible-p lp values))
      (ok (every #'approx= (row-activities lp values) row-values) "row values are A x")
      (ok (approx= (lp-objective lp values) (highs:objective-value h)) "the objective is c . x + offset")
      (ok (stationary-p lp col-duals row-duals) "c - A^T y = reduced costs"))
    (multiple-value-bind (col-status row-status) (highs:basis h)
      (ok (equalp col-basis col-status) "column basis statuses")
      (ok (equalp row-basis row-status) "row basis statuses")
      (ok (simple-vector-p col-status))
      (ok (simple-vector-p row-status))
      (ok (= (lp-num-row lp)
             (+ (count :basic col-status) (count :basic row-status)))
          "a basis has as many basic variables as rows"))))

(deftest-parametrize duals-are-the-rate-of-change-of-the-objective
    ((lp row delta)
     :ids ("production-row-1" "production-row-2" "diet-row-0" "diet-row-1")
     (*production-lp* 1 1/2)
     (*production-lp* 2 1/2)
     (*diet-lp* 0 1/2)
     (*diet-lp* 1 1/2))
  ;; The sign convention, checked without knowing it: move the bound that is
  ;; tight at the optimum by DELTA and solve again. The objective moves by the
  ;; row dual times DELTA, in the problem's own sense (no basis change for
  ;; these small moves).
  (let* ((bound-key (if (elt (getf lp :row-upper) row) :row-upper :row-lower))
         (moved (copy-list lp))
         (bounds (copy-list (getf lp bound-key))))
    (incf (elt bounds row) delta)
    (setf (getf moved bound-key) bounds)
    (let ((dual (with-solved (h status lp)
                  (aref (nth-value 3 (highs:solution h)) row)))
          (before (with-solved (h status lp) (highs:objective-value h)))
          (after (with-solved (h status moved) (highs:objective-value h))))
      (ok (plusp (abs dual)) "the row is tight and priced")
      (ok (approx= (* dual delta) (- after before))))))

(deftest sequences-and-reals-of-any-kind
  ;; Vectors or lists; integers, ratios, single and double floats; bounds
  ;; as NIL or as the infinity itself; A-START with or without the closing
  ;; entry (the number of non-zeros).
  (highs:with-highs (h)
    (highs:load-lp h
                   :sense :maximize
                   :col-cost #(3 5.0)
                   :col-lower (vector 0 0d0)
                   :col-upper (list (highs:infinity) nil)
                   :row-lower (list nil (- (highs:infinity)) nil)
                   :row-upper #(4 24/2 18.0d0)
                   :format :colwise
                   :a-start #(0 2 4)
                   :a-index #(0 2 1 2)
                   :a-value (vector 1 3 2.0 4/2))
    (ok (= 2 (highs:num-col h)))
    (ok (= 3 (highs:num-row h)))
    (ok (= 4 (highs:num-nz h)))
    (ok (eq :optimal (highs:run h)))
    (ok (approx= 36 (highs:objective-value h)))
    (ok (vector-approx= '(2 6) (highs:solution h)))))

(deftest defaults-of-load-lp
  ;; :sense defaults to :minimize, :offset to 0, :format to :colwise.
  (highs:with-highs (h)
    (highs:load-lp h
                   :col-cost '(2 3) :col-lower '(0 0) :col-upper '(nil nil)
                   :row-lower '(4 6) :row-upper '(nil nil)
                   :a-start '(0 2) :a-index '(0 1 0 1) :a-value '(1 1 1 3))
    (ok (eq :optimal (highs:run h)))
    (ok (approx= 9 (highs:objective-value h)) "*DIET-LP* without its offset of 5")))

(deftest a-problem-without-rows
  ;; minimize x - y over x in [1, 4], y in [2, 3]: x = 1, y = 3, value -2.
  (highs:with-highs (h)
    (highs:load-lp h
                   :col-cost '(1 -1) :col-lower '(1 2) :col-upper '(4 3)
                   :row-lower '() :row-upper '()
                   :a-start '(0 0) :a-index '() :a-value '())
    (ok (= 0 (highs:num-row h)))
    (ok (eq :optimal (highs:run h)))
    (ok (approx= -2 (highs:objective-value h)))
    (multiple-value-bind (values col-duals row-values row-duals) (highs:solution h)
      (ok (vector-approx= '(1 3) values))
      (ok (vector-approx= '(1 -1) col-duals) "with no rows the reduced costs are the costs")
      (ok (double-vector-p row-values 0))
      (ok (double-vector-p row-duals 0)))))

(deftest loading-replaces-the-model
  (highs:with-highs (h)
    (apply #'highs:load-lp h *production-lp*)
    (ok (eq :optimal (highs:run h)))
    (ok (approx= 36 (highs:objective-value h)))
    (apply #'highs:load-lp h *diet-lp*)
    (ok (= 2 (highs:num-row h)))
    (ok (eq :notset (highs:model-status h)) "the old answer is gone")
    (ok (eq :optimal (highs:run h)))
    (ok (approx= 14 (highs:objective-value h)))
    (ok (vector-approx= '(3 1) (highs:solution h)))))

(deftest-parametrize mismatched-lengths
    ((key replacement)
     :ids ("col-lower" "col-upper" "row-upper" "a-index" "a-start-short" "a-start-long")
     (:col-lower '(0))
     (:col-upper '(nil nil nil))
     (:row-upper '(4 12))
     (:a-index '(0 2 1))
     (:a-start '(0))
     (:a-start '(0 2 4 4)))
  ;; Lengths that do not fit each other would make the C API read outside the
  ;; arrays. They are refused in Lisp and the model on the handle is untouched.
  (let ((lp (copy-list *production-lp*)))
    (setf (getf lp key) replacement)
    (highs:with-highs (h)
      (apply #'highs:load-lp h *diet-lp*)
      (let ((condition (highs-error-of (lambda () (apply #'highs:load-lp h lp)))))
        (ok (typep condition 'highs:highs-argument-error))
        (ok (typep condition 'highs:highs-error))
        (ok (null (highs:highs-error-status condition)) "the C API was not called: no status")
        (ok (plusp (length (princ-to-string condition)))))
      (ok (= 2 (highs:num-row h)) "*DIET-LP* is still loaded")
      (ok (eq :optimal (highs:run h)))
      (ok (approx= 14 (highs:objective-value h))))))

(deftest-parametrize arguments-of-the-wrong-type
    ((key replacement)
     :ids ("sense" "format" "cost-element" "offset" "index-element")
     (:sense :sideways)
     (:format :diagonal)
     (:col-cost '(3 "five"))
     (:offset :none)
     (:a-index '(0 2 1 2.5)))
  (let ((lp (copy-list *production-lp*)))
    (setf (getf lp key) replacement)
    (highs:with-highs (h)
      (ok (eq :type-error
              (handler-case (progn (apply #'highs:load-lp h lp) :no-error)
                (type-error () :type-error))))
      (ok (= 0 (highs:num-col h)) "nothing was loaded"))))

(deftest a-model-highs-refuses
  ;; Row index 7 in a matrix of 3 rows: the lengths fit, HiGHS itself answers error.
  (let ((lp (copy-list *production-lp*)))
    (setf (getf lp :a-index) '(0 7 1 2))
    (highs:with-highs (h)
      (let ((condition (highs-error-of (lambda () (apply #'highs:load-lp h lp)))))
        (ok (typep condition 'highs:highs-error))
        (ok (not (typep condition 'highs:highs-argument-error)))
        (ok (eql -1 (highs:highs-error-status condition)))
        (ok (equal "Highs_passLp" (highs:highs-error-operation condition)))))))

(defparameter *model-statuses*
  '((0 :notset) (1 :load-error) (2 :model-error) (3 :presolve-error) (4 :solve-error)
    (5 :postsolve-error) (6 :model-empty) (7 :optimal) (8 :infeasible)
    (9 :unbounded-or-infeasible) (10 :unbounded) (11 :objective-bound)
    (12 :objective-target) (13 :time-limit) (14 :iteration-limit) (15 :unknown)
    (16 :solution-limit) (17 :interrupt) (18 :memory-limit) (19 :highs-interrupt))
  "kHighsModelStatus... in highs_c_api.h at v1.16.1, and the keyword of each.")

(deftest-parametrize model-status-keyword
    ((code keyword) :rows *model-statuses*)
  (ok (eq keyword (highs:model-status-keyword code))))

(deftest-parametrize basis-status-keyword
    ((code keyword)
     (0 :lower) (1 :basic) (2 :upper) (3 :zero) (4 :nonbasic))
  (ok (eq keyword (highs:basis-status-keyword code))))
