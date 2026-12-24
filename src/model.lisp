(in-package #:cl-stack-highs)

;;; The model, solving and the answers of the safe layer: Lisp sequences in,
;;; fresh Lisp vectors out. A foreign buffer is read only after RAW-STATUS has
;;; returned for the call that filled it: the buffers of a failed call are
;;; freed by the unwind and never seen.

;;; --- statuses as keywords

(defparameter *model-status-keywords*
  #(:notset :load-error :model-error :presolve-error :solve-error :postsolve-error
    :model-empty :optimal :infeasible :unbounded-or-infeasible :unbounded
    :objective-bound :objective-target :time-limit :iteration-limit :unknown
    :solution-limit :interrupt :memory-limit :highs-interrupt)
  "The keyword of each kHighsModelStatus constant, by its value.")

(defparameter *basis-status-keywords*
  #(:lower :basic :upper :zero :nonbasic)
  "The keyword of each kHighsBasisStatus constant, by its value.")

(defun model-status-keyword (code)
  "The keyword of the raw model status CODE, a +HIGHS-MODEL-STATUS-...+
constant (0 to 19): :NOTSET :LOAD-ERROR :MODEL-ERROR :PRESOLVE-ERROR
:SOLVE-ERROR :POSTSOLVE-ERROR :MODEL-EMPTY :OPTIMAL :INFEASIBLE
:UNBOUNDED-OR-INFEASIBLE :UNBOUNDED :OBJECTIVE-BOUND :OBJECTIVE-TARGET
:TIME-LIMIT :ITERATION-LIMIT :UNKNOWN :SOLUTION-LIMIT :INTERRUPT :MEMORY-LIMIT
:HIGHS-INTERRUPT. Another CODE is a TYPE-ERROR."
  (if (typep code '(integer 0 19))
      (svref *model-status-keywords* code)
      (type-failure code '(integer 0 19))))

(defun basis-status-keyword (code)
  "The keyword of the raw basis status CODE, a +HIGHS-BASIS-STATUS-...+
constant (0 to 4): :LOWER :BASIC :UPPER :ZERO :NONBASIC. Another CODE is a
TYPE-ERROR."
  (if (typep code '(integer 0 4))
      (svref *basis-status-keywords* code)
      (type-failure code '(integer 0 4))))

;;; --- the model

(defun num-col (highs)
  "The number of columns (variables) of the model of HIGHS."
  (raw-value highs "Highs_getNumCol" #'highs-get-num-col))

(defun num-row (highs)
  "The number of rows (constraints) of the model of HIGHS."
  (raw-value highs "Highs_getNumRow" #'highs-get-num-row))

(defun num-nz (highs)
  "The number of non-zeros of the constraint matrix of the model of HIGHS."
  (raw-value highs "Highs_getNumNz" #'highs-get-num-nz))

(defun argument-failure (control &rest arguments)
  "Signal the HIGHS-ARGUMENT-ERROR of LOAD-LP with a detail made by FORMAT."
  (error 'highs-argument-error :operation "Highs_passLp"
                               :detail (apply #'format nil control arguments)))

(defun load-lp (highs &key col-cost col-lower col-upper row-lower row-upper
                        a-start a-index a-value
                        (format :colwise) (sense :minimize) (offset 0))
  "Replace the model of HIGHS by the linear program

  minimize or maximize  COL-COST . x + OFFSET
  subject to            ROW-LOWER <= A x <= ROW-UPPER,  COL-LOWER <= x <= COL-UPPER

and return HIGHS. The sequences are lists or vectors of reals of any kind.
The number of columns is the length of COL-COST, of rows the length of
ROW-LOWER, of non-zeros the length of A-VALUE; a problem may have no rows. A
bound of NIL is no bound on that side (the infinity itself, see INFINITY, is
accepted too). FORMAT is :COLWISE (compressed columns: A-START has the
position in A-INDEX and A-VALUE where each column starts, A-INDEX the row
indices) or :ROWWISE (the same by rows, A-INDEX the column indices); A-START
has one entry per column (row), or one more, the number of non-zeros. SENSE
is :MINIMIZE or :MAXIMIZE.

An argument of the wrong type (a non-real cost, an unknown SENSE or FORMAT) is
a TYPE-ERROR. Lengths that do not fit each other are a HIGHS-ARGUMENT-ERROR;
the model on the handle is then untouched. A model HiGHS itself refuses (an
index outside the matrix) is a HIGHS-ERROR of \"Highs_passLp\"."
  (open-pointer highs "Highs_passLp")
  (let* ((a-format (case format
                     (:colwise +highs-matrix-format-colwise+)
                     (:rowwise +highs-matrix-format-rowwise+)
                     (t (type-failure format '(member :colwise :rowwise)))))
         (obj-sense (case sense
                      (:minimize +highs-obj-sense-minimize+)
                      (:maximize +highs-obj-sense-maximize+)
                      (t (type-failure sense '(member :minimize :maximize)))))
         (offset (if (realp offset)
                     (coerce offset 'double-float)
                     (type-failure offset 'real)))
         (infinity (infinity))
         (cost (double-vector col-cost))
         (col-lower (double-vector col-lower (- infinity)))
         (col-upper (double-vector col-upper infinity))
         (row-lower (double-vector row-lower (- infinity)))
         (row-upper (double-vector row-upper infinity))
         (start (int32-vector a-start))
         (index (int32-vector a-index))
         (value (double-vector a-value))
         (num-col (length cost))
         (num-row (length row-lower))
         (num-nz (length value))
         (num-vec (if (eq format :colwise) num-col num-row)))
    (unless (= (length col-lower) num-col)
      (argument-failure "~D column lower bounds for ~D columns" (length col-lower) num-col))
    (unless (= (length col-upper) num-col)
      (argument-failure "~D column upper bounds for ~D columns" (length col-upper) num-col))
    (unless (= (length row-upper) num-row)
      (argument-failure "~D row upper bounds for ~D rows" (length row-upper) num-row))
    (unless (= (length index) num-nz)
      (argument-failure "~D indices for ~D non-zeros" (length index) num-nz))
    (unless (<= num-vec (length start) (1+ num-vec))
      (argument-failure "~D starts for ~D ~:[rows~;columns~]: there must be ~D, or ~D with the number of non-zeros last"
                        (length start) num-vec (eq format :colwise) num-vec (1+ num-vec)))
    (when (and (= (length start) (1+ num-vec))
               (/= (aref start num-vec) num-nz))
      (argument-failure "the closing start is ~D, the number of non-zeros ~D"
                        (aref start num-vec) num-nz))
    (with-foreign-arrays ((f-cost :double num-col)
                          (f-col-lower :double num-col)
                          (f-col-upper :double num-col)
                          (f-row-lower :double num-row)
                          (f-row-upper :double num-row)
                          (f-start 'highs-int (1+ num-vec))
                          (f-index 'highs-int num-nz)
                          (f-value :double num-nz))
      (fill-doubles f-cost cost)
      (fill-doubles f-col-lower col-lower)
      (fill-doubles f-col-upper col-upper)
      (fill-doubles f-row-lower row-lower)
      (fill-doubles f-row-upper row-upper)
      ;; always with the closing entry, whichever length was given
      (fill-ints f-start start num-vec)
      (setf (cffi:mem-aref f-start 'highs-int num-vec) num-nz)
      (fill-ints f-index index)
      (fill-doubles f-value value)
      (raw-status highs "Highs_passLp" #'highs-pass-lp
                  num-col num-row num-nz a-format obj-sense offset
                  f-cost f-col-lower f-col-upper f-row-lower f-row-upper
                  f-start f-index f-value))
    highs))

;;; --- solving

(defun model-status (highs)
  "The status of the model of HIGHS as a keyword (see MODEL-STATUS-KEYWORD):
:NOTSET before a run, then :OPTIMAL, :INFEASIBLE, :UNBOUNDED,
:ITERATION-LIMIT, ..."
  (model-status-keyword (raw-value highs "Highs_getModelStatus" #'highs-get-model-status)))

(defun run (highs)
  "Optimize the model of HIGHS. Returns the model status, a keyword (see
MODEL-STATUS), and :OK or :WARNING, what the C API answered: a run stopped by
the iteration limit returns :ITERATION-LIMIT, :WARNING. Infeasible, unbounded
and the limits are statuses, not conditions; a handle with no model gives
:MODEL-EMPTY. A second RUN goes on from where the first stopped. Signals
HIGHS-ERROR when the C API answers an error."
  (let ((status (raw-status highs "Highs_run" #'highs-run)))
    (values (model-status highs)
            (if (= status +highs-status-warning+) :warning :ok))))

;;; --- answers

(defun solution (highs)
  "The solution HIGHS found, as four fresh (SIMPLE-ARRAY DOUBLE-FLOAT (*)):
the column values, the column duals (reduced costs c_j - sum_i y_i a_ij), the
row values (A x) and the row duals (the rate of change of the optimal
objective per unit of the row's tight bound). Signals HIGHS-ERROR when HiGHS
has no solution to give: before a run, or after presolve alone proved the
problem infeasible."
  (let ((num-col (num-col highs))
        (num-row (num-row highs)))
    (with-foreign-arrays ((col-value :double num-col)
                          (col-dual :double num-col)
                          (row-value :double num-row)
                          (row-dual :double num-row))
      (raw-status highs "Highs_getSolution" #'highs-get-solution
                  col-value col-dual row-value row-dual)
      (values (read-doubles col-value num-col)
              (read-doubles col-dual num-col)
              (read-doubles row-value num-row)
              (read-doubles row-dual num-row)))))

(defun read-basis-statuses (pointer count)
  "A fresh simple-vector of the keywords of the COUNT basis statuses at POINTER."
  (let ((result (make-array count)))
    (dotimes (i count result)
      (setf (svref result i)
            (basis-status-keyword (cffi:mem-aref pointer 'highs-int i))))))

(defun basis (highs)
  "The basis HIGHS found, as two fresh simple-vectors of keywords, one per
column and one per row: :LOWER :BASIC :UPPER :ZERO :NONBASIC. Signals
HIGHS-ERROR when HiGHS has no basis to give: before a run, or after presolve
alone decided the problem."
  (let ((num-col (num-col highs))
        (num-row (num-row highs)))
    (with-foreign-arrays ((col-status 'highs-int num-col)
                          (row-status 'highs-int num-row))
      (raw-status highs "Highs_getBasis" #'highs-get-basis col-status row-status)
      (values (read-basis-statuses col-status num-col)
              (read-basis-statuses row-status num-row)))))

(defun read-ray (highs operation function count)
  "Ask the raw FUNCTION for a ray of COUNT doubles: the ray and T, or NIL and
NIL when HiGHS has none."
  (with-foreign-arrays ((has-ray 'highs-int 1)
                        (ray :double count))
    (raw-status highs operation function has-ray ray)
    (if (zerop (cffi:mem-ref has-ray 'highs-int))
        (values nil nil)
        (values (read-doubles ray count) t))))

(defun dual-ray (highs)
  "The dual ray of an infeasible model, one double per row in a fresh
(SIMPLE-ARRAY DOUBLE-FLOAT (*)), and T; or NIL and NIL when there is none. The
ray proves the infeasibility (a Farkas certificate), in HiGHS's own sign.
HiGHS is asked only when the model status is :INFEASIBLE: at another time it
would solve again and the model status would be lost."
  (if (eq (model-status highs) :infeasible)
      (read-ray highs "Highs_getDualRay" #'highs-get-dual-ray (num-row highs))
      (values nil nil)))

(defun primal-ray (highs)
  "The primal ray of an unbounded model, one double per column in a fresh
(SIMPLE-ARRAY DOUBLE-FLOAT (*)), and T; or NIL and NIL when there is none. The
ray keeps every bound and improves the objective for ever, from the feasible
point SOLUTION returns. HiGHS is asked only when the model status is
:UNBOUNDED."
  (if (eq (model-status highs) :unbounded)
      (read-ray highs "Highs_getPrimalRay" #'highs-get-primal-ray (num-col highs))
      (values nil nil)))
