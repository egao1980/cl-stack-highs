(in-package #:cl-stack-highs/tests)

;;; Infeasible and unbounded problems are answers, not errors, and each comes
;;; with a ray that proves it. The proofs are checked here by arithmetic on
;;; the problem's own data (FARKAS-GAP and IMPROVING-RAY-P in support.lisp).

(deftest-parametrize infeasible
    ((lp options)
     :ids ("rows" "rows-no-presolve" "bounds" "bounds-no-presolve")
     (*infeasible-rows-lp* '())
     (*infeasible-rows-lp* '(("presolve" "off") ("solver" "simplex")))
     (*infeasible-bounds-lp* '())
     (*infeasible-bounds-lp* '(("presolve" "off") ("solver" "simplex"))))
  (highs:with-highs (h)
    (loop for (name value) in options
          do (setf (highs:option h name) value))
    (apply #'highs:load-lp h lp)
    (ok (equal '(:infeasible :ok) (multiple-value-list (highs:run h)))
        "infeasible is a status, with an ok run")
    (ok (eq :infeasible (highs:model-status h)))
    (multiple-value-bind (ray exists-p) (highs:dual-ray h)
      (ok (eq t exists-p))
      (ok (double-vector-p ray (lp-num-row lp)) "one double per row")
      (let ((gap (and (double-vector-p ray (lp-num-row lp)) (farkas-gap lp ray))))
        (ok gap "every bound the ray leans on exists")
        (ok (and gap (> gap 1d-9))
            "Farkas: the rows' bounds demand more of ray . A x than the column bounds allow")))
    (ok (equal '(nil nil) (multiple-value-list (highs:primal-ray h)))
        "no primal ray: the problem is not unbounded")
    (ok (eq :infeasible (highs:model-status h)) "asking for rays does not change the status")))

(deftest the-dual-ray-of-two-contradicting-rows
  ;; x + y <= 1 (row 0) against x + y >= 3 (row 1), free columns. A Farkas
  ;; ray must cancel the columns, r0 + r1 = 0, and lean on the bounds that
  ;; exist: row 1's lower bound with a positive entry, row 0's upper bound
  ;; with a negative one. So the ray is a positive multiple of (-1, 1): the
  ;; sign HiGHS gives its dual ray is the one FARKAS-GAP assumes.
  (with-solved (h status *infeasible-rows-lp*)
    (ok (eq :infeasible status))
    (let ((ray (highs:dual-ray h)))
      (ok (double-vector-p ray 2))
      (ok (minusp (aref ray 0)))
      (ok (plusp (aref ray 1)))
      (ok (approx= (- (aref ray 0)) (aref ray 1))))))

(deftest-parametrize unbounded
    ((options statuses)
     :ids ("no-presolve" "presolve")
     ('(("presolve" "off") ("solver" "simplex")) '(:unbounded))
     ;; presolve may stop at "unbounded or infeasible"; then HiGHS has not
     ;; decided which, and a ray is not promised
     ('() '(:unbounded :unbounded-or-infeasible)))
  (highs:with-highs (h)
    (loop for (name value) in options
          do (setf (highs:option h name) value))
    (apply #'highs:load-lp h *unbounded-lp*)
    (multiple-value-bind (status run-status) (highs:run h)
      (ok (member status statuses))
      (ok (eq :ok run-status) "unbounded is a status, with an ok run")
      (ok (eq status (highs:model-status h)))
      (when (eq status :unbounded)
        (multiple-value-bind (ray exists-p) (highs:primal-ray h)
          (ok (eq t exists-p))
          (ok (double-vector-p ray 2) "one double per column")
          (ok (and (double-vector-p ray 2) (improving-ray-p *unbounded-lp* ray))
              "the ray keeps every bound and lowers the objective for ever"))
        (ok (primal-feasible-p *unbounded-lp* (highs:solution h))
            "the column values are a feasible point to start the ray from"))
      (ok (equal '(nil nil) (multiple-value-list (highs:dual-ray h)))
          "no dual ray: the problem is not infeasible")
      (ok (eq status (highs:model-status h))
          "asking for the dual ray does not make HiGHS solve again and forget the status"))))

(deftest no-rays-at-an-optimum
  (with-solved (h status *production-lp*)
    (ok (eq :optimal status))
    (ok (equal '(nil nil) (multiple-value-list (highs:dual-ray h))))
    (ok (equal '(nil nil) (multiple-value-list (highs:primal-ray h))))
    (ok (eq :optimal (highs:model-status h)))
    (ok (approx= 36 (highs:objective-value h)) "and the answer is still there")
    (ok (vector-approx= '(2 6) (highs:solution h)))))

(deftest no-rays-before-a-run
  (highs:with-highs (h)
    (apply #'highs:load-lp h *infeasible-rows-lp*)
    (ok (equal '(nil nil) (multiple-value-list (highs:dual-ray h))))
    (ok (equal '(nil nil) (multiple-value-list (highs:primal-ray h))))
    (ok (eq :notset (highs:model-status h)))))

(deftest support-rejects-a-wrong-certificate
  ;; The checks of this file can fail: the negated ray, a ray that does not
  ;; cancel the columns, and a direction that runs into a bound prove nothing.
  (ok (< 1d-9 (farkas-gap *infeasible-rows-lp* #(-1d0 1d0))))
  (ok (null (farkas-gap *infeasible-rows-lp* #(1d0 -1d0))))
  (ok (null (farkas-gap *infeasible-rows-lp* #(0d0 1d0))))
  (ok (= 1 (farkas-gap *infeasible-bounds-lp* #(1d0))))
  (ok (null (farkas-gap *infeasible-bounds-lp* #(-1d0))))
  (ok (not (< 1d-9 (farkas-gap *infeasible-bounds-lp* #(0d0)))))
  (ok (improving-ray-p *unbounded-lp* #(1d0 1d0)))
  (ok (improving-ray-p *unbounded-lp* #(1d0 2d0)))
  (ok (not (improving-ray-p *unbounded-lp* #(1d0 0d0))) "runs into the row's upper bound")
  (ok (not (improving-ray-p *unbounded-lp* #(-1d0 -1d0))) "runs into the lower bounds")
  (ok (not (improving-ray-p *unbounded-lp* #(0d0 0d0))) "does not improve"))
