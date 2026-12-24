(in-package #:cl-stack-highs)

;;; The conditions of the safe layer. The raw layer signals nothing: it
;;; returns the C API's statuses. There are no restarts in this version: none
;;; of these failures has a recovery the binding could perform.

(define-condition highs-error (error)
  ((status :initarg :status :initform nil :reader highs-error-status
           :documentation "The status the C API answered (-1, kHighsStatusError), or NIL when the C API was not called.")
   (operation :initarg :operation :initform nil :reader highs-error-operation
              :documentation "The name of the C function that failed or was refused, a string such as \"Highs_passLp\".")
   (detail :initarg :detail :initform nil :reader highs-error-detail
           :documentation "What was wrong, a string, or NIL when the status says it all."))
  (:documentation "The root of the conditions of the safe layer: the C API answered
kHighsStatusError (an unknown option or info name, a value or a model HiGHS
refuses, no solution or basis to give), or the safe layer refused the call
itself. HIGHS-ERROR-STATUS is the C status, -1, or NIL when the C API was not
called; HIGHS-ERROR-OPERATION is the C function's name.")
  (:report (lambda (condition stream)
             (format stream "HiGHS: ~A failed~@[ with status ~D~]~@[: ~A~]"
                     (or (highs-error-operation condition) "an operation")
                     (highs-error-status condition)
                     (highs-error-detail condition)))))

(setf (documentation 'highs-error-status 'function)
      "The status the C API answered for the HIGHS-ERROR CONDITION: -1
(kHighsStatusError), or NIL when the C API was not called."
      (documentation 'highs-error-operation 'function)
      "The name of the C function the HIGHS-ERROR CONDITION is about, a string
such as \"Highs_passLp\".")

(define-condition highs-closed-error (highs-error)
  ()
  (:documentation "An operation on a HIGHS handle that CLOSE-HIGHS has closed. The C
API is not reached: the status is NIL.")
  (:report (lambda (condition stream)
             (format stream "HiGHS: ~A on a closed handle"
                     (or (highs-error-operation condition) "an operation")))))

(define-condition highs-argument-error (highs-error)
  ()
  (:documentation "Arguments of LOAD-LP whose lengths do not fit each other. The C API
is not called (the status is NIL) and the model on the handle is untouched.")
  (:report (lambda (condition stream)
             (format stream "HiGHS: the arguments of ~A do not fit each other~@[: ~A~]"
                     (or (highs-error-operation condition) "an operation")
                     (highs-error-detail condition)))))

(defun type-failure (datum expected-type)
  "Signal a TYPE-ERROR for DATUM. Not CHECK-TYPE: that would offer STORE-VALUE,
and this version establishes no restarts."
  (error 'type-error :datum datum :expected-type expected-type))
