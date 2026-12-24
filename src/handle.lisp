(in-package #:cl-stack-highs)

;;; The mechanism under the safe layer: floating-point traps, the handle, the
;;; one funnel every safe call into the library goes through (closed check,
;;; traps masked, status check), and the foreign-memory helpers.

;;; --- floating-point traps

(defun call-without-float-traps (function)
  "Call FUNCTION, a function of no arguments, with floating-point traps masked,
and return its values. What WITHOUT-FLOAT-TRAPS expands into, and what every
call of the safe layer into the library runs under: HiGHS computes with
infinities and NaNs, which a Lisp with traps enabled (SBCL) turns into
ARITHMETIC-ERRORs inside the C call. A trap that unwinds out of Highs_run
leaves that solver unusable. On an implementation without such traps, or whose
way to mask them is not known to this binding, FUNCTION is simply called."
  #+sbcl
  (sb-int:with-float-traps-masked (:underflow :overflow :inexact :invalid :divide-by-zero)
    (funcall function))
  #-sbcl
  (funcall function))

;;; --- the handle

(defstruct (highs (:constructor %make-highs (pointer))
                  (:conc-name %highs-)
                  (:copier nil)
                  (:predicate nil))
  "A HiGHS solver owned by Lisp: the handle of the safe layer. Made by
MAKE-HIGHS or WITH-HIGHS, released by CLOSE-HIGHS. There is no finalizer: a
handle that is dropped without being closed leaks its solver."
  (pointer nil))

(defmethod print-object ((highs highs) stream)
  (print-unreadable-object (highs stream :type t :identity t)
    (write-string (if (%highs-pointer highs) "open" "closed") stream)))

(defun ensure-highs (object)
  "OBJECT when it is a HIGHS handle; a TYPE-ERROR otherwise."
  (if (typep object 'highs)
      object
      (type-failure object 'highs)))

(defun open-pointer (highs operation)
  "The foreign pointer of the open handle HIGHS. A closed handle signals
HIGHS-CLOSED-ERROR naming OPERATION, the C function that was not called."
  (or (%highs-pointer (ensure-highs highs))
      (error 'highs-closed-error :operation operation)))

(defun highs-pointer (highs)
  "The foreign pointer of the solver of HIGHS, for raw calls on a safe handle
(wrap them in WITHOUT-FLOAT-TRAPS). It is valid until the handle is closed.
Signals HIGHS-CLOSED-ERROR on a closed handle."
  (open-pointer highs nil))

(defun highs-open-p (highs)
  "T when the handle HIGHS is open, NIL when CLOSE-HIGHS has closed it."
  (and (%highs-pointer (ensure-highs highs)) t))

(defun close-highs (highs)
  "Destroy the solver of the handle HIGHS. Returns T, or NIL when the handle
was already closed: closing twice is harmless."
  (let ((pointer (%highs-pointer (ensure-highs highs))))
    (when pointer
      ;; closed first: whatever happens in the library, it is destroyed once
      (setf (%highs-pointer highs) nil)
      (call-without-float-traps (lambda () (highs-destroy pointer)))
      t)))

;;; --- the funnel

(defun raw-value (highs operation function &rest arguments)
  "Call the raw FUNCTION on the pointer of HIGHS and ARGUMENTS with traps
masked, and return what it returns. OPERATION is the C function's name, for
the HIGHS-CLOSED-ERROR of a closed handle. For C functions that return a value
and no status."
  (declare (dynamic-extent arguments))
  (let ((pointer (open-pointer highs operation)))
    (call-without-float-traps (lambda () (apply function pointer arguments)))))

(defun raw-status (highs operation function &rest arguments)
  "As RAW-VALUE, for C functions that return a status: kHighsStatusError
becomes a HIGHS-ERROR with that status and OPERATION; ok (0) and warning (1)
are returned."
  (declare (dynamic-extent arguments))
  (let ((status (apply #'raw-value highs operation function arguments)))
    (if (= status +highs-status-error+)
        (error 'highs-error :status status :operation operation)
        status)))

;;; --- making and closing

(defun make-highs (&key output)
  "Create a solver and return its HIGHS handle. HiGHS's log is turned off
(the option output_flag is false) unless OUTPUT is true. Close the handle with
CLOSE-HIGHS, or use WITH-HIGHS. Signals HIGHS-ERROR when the library cannot
create a solver."
  (let ((pointer (call-without-float-traps #'highs-create)))
    (when (cffi:null-pointer-p pointer)
      (error 'highs-error :operation "Highs_create" :detail "no solver was created"))
    (let ((highs (%make-highs pointer))
          (made nil))
      (unwind-protect
           (progn
             (unless output
               (raw-status highs "Highs_setBoolOptionValue" #'highs-set-bool-option-value
                           "output_flag" 0))
             (setf made t)
             highs)
        (unless made
          (close-highs highs))))))

(defun call-with-highs (function &key output)
  "Call FUNCTION with a fresh HIGHS handle, close the handle on any exit and
return the values of FUNCTION. OUTPUT is that of MAKE-HIGHS. What WITH-HIGHS
expands into."
  (let ((highs (make-highs :output output)))
    (unwind-protect (funcall function highs)
      (close-highs highs))))

(defvar *infinity* nil
  "The value of Highs_getInfinity once it has been asked for, or NIL.")

(defun infinity ()
  "HiGHS's infinity, a DOUBLE-FLOAT above MOST-POSITIVE-DOUBLE-FLOAT. A bound
of this value, or of its negative, is no bound."
  (or *infinity*
      (setf *infinity*
            (call-with-highs
             (lambda (highs)
               (raw-value highs "Highs_getInfinity" #'highs-get-infinity))))))

;;; --- foreign memory

(defun allocate-zeroed (type count)
  "Foreign memory for COUNT elements of TYPE (for one when COUNT is 0: never
a zero-length allocation), on the heap and zeroed."
  (let* ((count (max 1 count))
         (pointer (cffi:foreign-alloc type :count count)))
    (dotimes (i (* count (cffi:foreign-type-size type)))
      (setf (cffi:mem-aref pointer :uint8 i) 0))
    pointer))

(defmacro with-foreign-arrays (bindings &body body)
  "Run BODY with each VAR of BINDINGS, a list of (VAR TYPE COUNT), bound to
zeroed foreign memory for COUNT elements of TYPE, freed on any exit. TYPE and
COUNT are evaluated."
  (if (null bindings)
      `(progn ,@body)
      (destructuring-bind ((var type count) &rest more) bindings
        `(let ((,var (allocate-zeroed ,type ,count)))
           (unwind-protect (with-foreign-arrays ,more ,@body)
             (cffi:foreign-free ,var))))))

(deftype double-vector ()
  "What the safe layer returns for an array of doubles."
  '(simple-array double-float (*)))

(deftype int32-vector ()
  '(simple-array (signed-byte 32) (*)))

(defun double-vector (sequence &optional (missing nil missing-p))
  "A fresh DOUBLE-VECTOR of the reals of SEQUENCE, a list or a vector, each
coerced to a double. With MISSING, an element NIL stands for MISSING. Anything
else is a TYPE-ERROR."
  (unless (typep sequence 'sequence)
    (type-failure sequence 'sequence))
  (let ((result (make-array (length sequence) :element-type 'double-float))
        (index 0))
    (declare (type double-vector result) (type fixnum index))
    (flet ((add (element)
             (setf (aref result index)
                   (cond ((realp element) (coerce element 'double-float))
                         ((and missing-p (null element)) missing)
                         (t (type-failure element (if missing-p '(or real null) 'real)))))
             (incf index)))
      (declare (inline add))
      (if (listp sequence)
          (dolist (element sequence) (add element))
          (dotimes (i (length sequence)) (add (aref sequence i)))))
    result))

(defun int32-vector (sequence)
  "A fresh INT32-VECTOR of the integers of SEQUENCE, a list or a vector.
Anything that is not a 32-bit integer is a TYPE-ERROR."
  (unless (typep sequence 'sequence)
    (type-failure sequence 'sequence))
  (let ((result (make-array (length sequence) :element-type '(signed-byte 32)))
        (index 0))
    (declare (type int32-vector result) (type fixnum index))
    (flet ((add (element)
             (unless (typep element '(signed-byte 32))
               (type-failure element '(signed-byte 32)))
             (setf (aref result index) element)
             (incf index)))
      (declare (inline add))
      (if (listp sequence)
          (dolist (element sequence) (add element))
          (dotimes (i (length sequence)) (add (aref sequence i)))))
    result))

(defun fill-doubles (pointer vector)
  "Copy the DOUBLE-VECTOR VECTOR to the foreign doubles at POINTER."
  (declare (type double-vector vector))
  (dotimes (i (length vector) pointer)
    (setf (cffi:mem-aref pointer :double i) (aref vector i))))

(defun fill-ints (pointer vector &optional (count (length vector)))
  "Copy the first COUNT elements of the INT32-VECTOR VECTOR to the foreign
HighsInts at POINTER."
  (declare (type int32-vector vector) (type fixnum count))
  (dotimes (i count pointer)
    (setf (cffi:mem-aref pointer :int32 i) (aref vector i))))

(defun read-doubles (pointer count)
  "A fresh DOUBLE-VECTOR of the COUNT foreign doubles at POINTER."
  (declare (type fixnum count))
  (let ((result (make-array count :element-type 'double-float)))
    (dotimes (i count result)
      (setf (aref result i) (cffi:mem-aref pointer :double i)))))
