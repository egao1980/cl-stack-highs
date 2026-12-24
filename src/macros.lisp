(in-package #:cl-stack-highs)

;;; The two macros of the public interface. They are syntax only and part of
;;; the contract: each expands into a call of the function next to it, which
;;; does the work.

(defmacro with-highs ((var &rest options &key output) &body body)
  "Run BODY with VAR bound to a fresh HIGHS handle, closed on any exit from BODY.
OPTIONS are those of MAKE-HIGHS. Returns the values of BODY."
  (declare (ignore output))
  `(call-with-highs (lambda (,var) ,@body) ,@options))

(defmacro without-float-traps (&body body)
  "Run BODY with floating-point traps masked, for calls of the raw layer:
HiGHS computes with infinities and NaNs, which a Lisp with traps enabled
turns into ARITHMETIC-ERRORs inside the C call. Returns the values of BODY."
  `(call-without-float-traps (lambda () ,@body)))
