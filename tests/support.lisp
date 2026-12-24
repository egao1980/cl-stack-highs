(in-package #:cl-stack-highs/tests)

;;; Helpers of the tests. The problems are plain data and the checks are plain
;;; arithmetic: an expected value never depends on the code under test. Only
;;; the fixtures at the end of the file call cl-stack-highs.

(defparameter *tolerance* 1d-7
  "Doubles from HiGHS are compared within this, relative above 1.")

(defun approx= (a b &optional (tolerance *tolerance*))
  (<= (abs (- a b)) (* tolerance (max 1 (abs a) (abs b)))))

(defun vector-approx= (expected actual &optional (tolerance *tolerance*))
  "EXPECTED is a sequence of reals; ACTUAL must be a (simple-array double-float (*)) of the same length."
  (and (typep actual '(simple-array double-float (*)))
       (= (length expected) (length actual))
       (every (lambda (e a) (approx= e a tolerance)) expected actual)))

(defun double-vector-p (object length)
  (and (typep object '(simple-array double-float (*)))
       (= (length object) length)))

;;; A linear program is a plist of the keyword arguments of HIGHS:LOAD-LP:
;;;   :col-cost :col-lower :col-upper :row-lower :row-upper
;;;   :a-start :a-index :a-value [:format :colwise | :rowwise]
;;;   [:sense :minimize | :maximize] [:offset real]
;;; NIL as a bound is "no bound on that side".

(defun lp-num-col (lp) (length (getf lp :col-cost)))
(defun lp-num-row (lp) (length (getf lp :row-lower)))

(defun lp-matrix (lp)
  "The constraint matrix of LP as a dense num-row x num-col array of reals."
  (let* ((num-col (lp-num-col lp))
         (num-row (lp-num-row lp))
         (start (coerce (getf lp :a-start) 'vector))
         (index (coerce (getf lp :a-index) 'vector))
         (value (coerce (getf lp :a-value) 'vector))
         (rowwise (eq (getf lp :format :colwise) :rowwise))
         (majors (if rowwise num-row num-col))
         (matrix (make-array (list num-row num-col) :initial-element 0)))
    (dotimes (major majors matrix)
      (loop for k from (aref start major)
              below (if (< (1+ major) majors) (aref start (1+ major)) (length value))
            do (if rowwise
                   (setf (aref matrix major (aref index k)) (aref value k))
                   (setf (aref matrix (aref index k) major) (aref value k)))))))

(defun dot (a b)
  (let ((sum 0))
    (map nil (lambda (x y) (incf sum (* x y))) a b)
    sum))

(defun row-activities (lp x)
  "A x: one number per row."
  (let ((matrix (lp-matrix lp))
        (result (make-array (lp-num-row lp))))
    (dotimes (i (lp-num-row lp) result)
      (setf (aref result i)
            (loop for j below (lp-num-col lp) sum (* (aref matrix i j) (elt x j)))))))

(defun column-combinations (lp y)
  "y^T A: one number per column."
  (let ((matrix (lp-matrix lp))
        (result (make-array (lp-num-col lp))))
    (dotimes (j (lp-num-col lp) result)
      (setf (aref result j)
            (loop for i below (lp-num-row lp) sum (* (aref matrix i j) (elt y i)))))))

(defun lp-objective (lp x)
  (+ (getf lp :offset 0) (dot (getf lp :col-cost) x)))

(defun within-bounds-p (values lower upper &optional (tolerance 1d-6))
  (every (lambda (v l u)
           (and (or (null l) (>= v (- l tolerance)))
                (or (null u) (<= v (+ u tolerance)))))
         values lower upper))

(defun primal-feasible-p (lp x &optional (tolerance 1d-6))
  (and (within-bounds-p x (getf lp :col-lower) (getf lp :col-upper) tolerance)
       (within-bounds-p (row-activities lp x) (getf lp :row-lower) (getf lp :row-upper) tolerance)))

(defun stationary-p (lp col-dual row-dual &optional (tolerance *tolerance*))
  "c_j - sum_i y_i a_ij = d_j for every column: the reduced costs HiGHS reports
as column duals are the costs less the row duals' combination of the rows."
  (every (lambda (c combination d) (approx= (- c combination) d tolerance))
         (getf lp :col-cost) (column-combinations lp row-dual) col-dual))

(defun farkas-gap (lp ray &optional (epsilon 1d-9))
  "How far RAY (one number per row) proves LP infeasible, or NIL when it proves nothing.
For any x within the row bounds, ray . (A x) >= S, where S takes the lower
bound of a row with a positive entry and the upper bound of a row with a
negative one. For any x within the column bounds, ray . (A x) = z . x <= M,
where z = ray^T A and M takes the upper bound of a column with positive z and
the lower bound of one with negative z. S > M is the contradiction; the
result is S - M. A bound that is needed and absent gives NIL."
  (let ((s 0) (m 0))
    (map nil (lambda (r lower upper)
               (cond ((> r epsilon) (if lower (incf s (* r lower)) (return-from farkas-gap nil)))
                     ((< r (- epsilon)) (if upper (incf s (* r upper)) (return-from farkas-gap nil)))))
         ray (getf lp :row-lower) (getf lp :row-upper))
    (map nil (lambda (z lower upper)
               (cond ((> z epsilon) (if upper (incf m (* z upper)) (return-from farkas-gap nil)))
                     ((< z (- epsilon)) (if lower (incf m (* z lower)) (return-from farkas-gap nil)))))
         (column-combinations lp ray) (getf lp :col-lower) (getf lp :col-upper))
    (- s m)))

(defun improving-ray-p (lp direction &optional (epsilon 1d-9))
  "DIRECTION (one number per column) can be followed for ever from a feasible
point and improves the objective all the way: it moves no column towards a
bound it has, no row towards a bound it has, and c . d < 0 when minimising,
> 0 when maximising."
  (flet ((free-to-move-p (deltas lowers uppers)
           (every (lambda (delta lower upper)
                    (cond ((> delta epsilon) (null upper))
                          ((< delta (- epsilon)) (null lower))
                          (t t)))
                  deltas lowers uppers)))
    (and (free-to-move-p direction (getf lp :col-lower) (getf lp :col-upper))
         (free-to-move-p (row-activities lp direction) (getf lp :row-lower) (getf lp :row-upper))
         (let ((slope (dot (getf lp :col-cost) direction)))
           (if (eq (getf lp :sense :minimize) :maximize)
               (> slope epsilon)
               (< slope (- epsilon)))))))

;;; The problems.

(defparameter *production-lp*
  '(:sense :maximize
    :col-cost (3 5) :col-lower (0 0) :col-upper (nil nil)
    :row-lower (nil nil nil) :row-upper (4 12 18)
    :format :colwise :a-start (0 2) :a-index (0 2 1 2) :a-value (1 3 2 2))
  "maximize 3x + 5y, x <= 4, 2y <= 12, 3x + 2y <= 18, x y >= 0.
The optimum is the vertex where rows 1 and 2 are tight: y = 6, x = 2, value 36.
Row duals solve 3 = 3 y2 and 5 = 2 y1 + 2 y2 (x and y basic, row 0 slack):
y0 = 0, y1 = 3/2, y2 = 1, and 12 y1 + 18 y2 = 36 as duality demands.")

(defparameter *production-lp-rowwise*
  '(:sense :maximize
    :col-cost (3 5) :col-lower (0 0) :col-upper (nil nil)
    :row-lower (nil nil nil) :row-upper (4 12 18)
    :format :rowwise :a-start (0 1 2) :a-index (0 1 0 1) :a-value (1 2 3 2))
  "*PRODUCTION-LP* with the matrix given by rows.")

(defparameter *diet-lp*
  '(:sense :minimize :offset 5
    :col-cost (2 3) :col-lower (0 0) :col-upper (nil nil)
    :row-lower (4 6) :row-upper (nil nil)
    :format :colwise :a-start (0 2) :a-index (0 1 0 1) :a-value (1 1 1 3))
  "minimize 2x + 3y + 5, x + y >= 4, x + 3y >= 6, x y >= 0.
Vertices: (6 0) costs 12, (3 1) costs 9, (0 4) costs 12: the optimum is
x = 3, y = 1, value 9 + 5 = 14. Duals solve y0 + y1 = 2, y0 + 3 y1 = 3:
y0 = 3/2, y1 = 1/2, and 4 y0 + 6 y1 = 9.")

(defparameter *mixed-bounds-lp*
  '(:sense :minimize
    :col-cost (1 2 3) :col-lower (0 0 0) :col-upper (1 5 nil)
    :row-lower (2) :row-upper (nil)
    :format :rowwise :a-start (0) :a-index (0 1 2) :a-value (1 1 1))
  "minimize x + 2y + 3z, x + y + z >= 2, x in [0, 1], y in [0, 5], z >= 0.
The cheapest unit is x, up to its bound 1; the next is y. Optimum x = 1 (at
its upper bound), y = 1 (basic), z = 0 (at its lower bound), value 3. The row
dual is y's cost, 2; the reduced costs are 1 - 2 = -1 for x and 3 - 2 = 1 for z.")

(defparameter *infeasible-rows-lp*
  '(:sense :minimize
    :col-cost (1 0) :col-lower (nil nil) :col-upper (nil nil)
    :row-lower (nil 3) :row-upper (1 nil)
    :format :colwise :a-start (0 2) :a-index (0 1 0 1) :a-value (1 1 1 1))
  "x + y <= 1 and x + y >= 3 over free x, y: the two rows contradict each other.")

(defparameter *infeasible-bounds-lp*
  '(:sense :minimize
    :col-cost (0 0) :col-lower (0 0) :col-upper (1 1)
    :row-lower (3) :row-upper (nil)
    :format :colwise :a-start (0 1) :a-index (0 0) :a-value (1 1))
  "x + y >= 3 with x, y in [0, 1]: the row contradicts the column bounds.")

(defparameter *unbounded-lp*
  '(:sense :minimize
    :col-cost (-1 -1) :col-lower (0 0) :col-upper (nil nil)
    :row-lower (nil) :row-upper (1)
    :format :colwise :a-start (0 1) :a-index (0 0) :a-value (1 -1))
  "minimize -x - y, x - y <= 1, x y >= 0: feasible at the origin, and (t t)
is feasible for every t >= 0 with value -2t.")

;;; A generated problem with a known optimum.

(defun make-generator (seed)
  "A function of N returning the next pseudo-random integer in [0, N): a linear
congruential generator, the same sequence on every Lisp."
  (let ((state seed))
    (lambda (n)
      (setf state (mod (+ (* state 1103515245) 12345) 2147483648))
      (mod (ash state -8) n))))

(defun generated-lp (num-row num-col seed)
  "minimize c . x subject to A x >= b, x >= 0, with integer data, and its optimal value.
Built from a chosen primal point x* >= 0 and dual point y* >= 0 by
complementary slackness: a row with y*_i > 0 is tight at x*, the others have
positive slack; a column with x*_j > 0 has reduced cost 0, the others a
positive one. Then x* is optimal and the optimal value is c . x* = b . y*,
an integer. Returns the LP (rowwise) and that value."
  (let* ((next (make-generator seed))
         (x (make-array num-col))
         (y (make-array num-row))
         (matrix (make-array (list num-row num-col) :initial-element 0))
         (b (make-array num-row))
         (c (make-array num-col))
         (start '()) (index '()) (value '()) (count 0))
    (dotimes (j num-col) (setf (aref x j) (if (zerop (funcall next 2)) 0 (1+ (funcall next 9)))))
    (dotimes (i num-row) (setf (aref y i) (if (zerop (funcall next 2)) 0 (1+ (funcall next 5)))))
    (dotimes (i num-row)
      (push count start)
      (dotimes (j num-col)
        (when (zerop (funcall next 8))
          (let ((entry (- (funcall next 13) 3)))      ; -3 .. 9
            (unless (zerop entry)
              (setf (aref matrix i j) entry)
              (push j index) (push entry value) (incf count))))))
    (dotimes (i num-row)
      (setf (aref b i)
            (- (loop for j below num-col sum (* (aref matrix i j) (aref x j)))
               (if (plusp (aref y i)) 0 (1+ (funcall next 5))))))
    (dotimes (j num-col)
      (setf (aref c j)
            (+ (loop for i below num-row sum (* (aref matrix i j) (aref y i)))
               (if (plusp (aref x j)) 0 (1+ (funcall next 5))))))
    (values (list :sense :minimize
                  :col-cost (coerce c 'list)
                  :col-lower (make-list num-col :initial-element 0)
                  :col-upper (make-list num-col :initial-element nil)
                  :row-lower (coerce b 'list)
                  :row-upper (make-list num-row :initial-element nil)
                  :format :rowwise
                  :a-start (nreverse start) :a-index (nreverse index) :a-value (nreverse value))
            (dot c x))))

;;; Fixtures: these call the safe layer.

(defparameter *highs-int-type* 'highs:highs-int
  "The name of the foreign type, in a variable: CFFI resolves a literal type
name when it compiles the form.")

(defun call-with-solved (lp options function)
  "Call FUNCTION with a handle on which LP was loaded and run with OPTIONS
(a list of (name value)), the model status and the run status."
  (highs:with-highs (h)
    (loop for (name value) in options
          do (setf (highs:option h name) value))
    (apply #'highs:load-lp h lp)
    (multiple-value-bind (status run-status) (highs:run h)
      (funcall function h status run-status))))

(defmacro with-solved ((h status lp &optional options) &body body)
  "Run BODY with H bound to a handle that has solved LP and STATUS to its model status."
  (let ((run-status (gensym "RUN-STATUS")))
    `(call-with-solved ,lp ,options
                       (lambda (,h ,status ,run-status)
                         (declare (ignorable ,h ,status ,run-status))
                         ,@body))))

(defun elapsed-seconds (function)
  "Call FUNCTION; return the seconds it took and its primary value."
  (let* ((start (get-internal-real-time))
         (value (funcall function)))
    (values (/ (- (get-internal-real-time) start) internal-time-units-per-second)
            value)))
