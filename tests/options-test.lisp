(in-package #:cl-stack-highs/tests)

;;; Options and info values. Names are HiGHS's own strings.

(deftest-parametrize option-type
    ((name expected)
     ("output_flag" :bool)
     ("log_to_console" :bool)
     ("simplex_iteration_limit" :int)
     ("threads" :int)
     ("time_limit" :double)
     ("primal_feasibility_tolerance" :double)
     ("presolve" :string)
     ("solver" :string))
  (highs:with-highs (h)
    (ok (eq expected (highs:option-type h name)))))

(deftest option-defaults
  ;; The defaults of HiGHS v1.16.1, read through the typed and the generic reader.
  (highs:with-highs (h)
    (ok (equal "choose" (highs:string-option h "presolve")))
    (ok (equal "choose" (highs:string-option h "solver")))
    (ok (= 2147483647 (highs:int-option h "simplex_iteration_limit")))
    (ok (= (highs:infinity) (highs:double-option h "time_limit")))
    (ok (approx= 1d-7 (highs:double-option h "primal_feasibility_tolerance") 1d-12))
    (ok (eq t (highs:bool-option h "log_to_console")))
    (ok (equal '("choose" :string) (multiple-value-list (highs:option h "presolve"))))
    (ok (equal '(2147483647 :int)
               (multiple-value-list (highs:option h "simplex_iteration_limit"))))
    (ok (equal '(nil :bool) (multiple-value-list (highs:option h "output_flag"))))
    (multiple-value-bind (value type) (highs:option h "primal_feasibility_tolerance")
      (ok (typep value 'double-float))
      (ok (approx= 1d-7 value 1d-12))
      (ok (eq :double type)))))

(deftest bool-option-round-trip
  (highs:with-highs (h)
    (ok (eq t (setf (highs:bool-option h "output_flag") t)) "SETF returns the new value")
    (ok (eq t (highs:bool-option h "output_flag")))
    (setf (highs:bool-option h "output_flag") nil)
    (ok (null (highs:bool-option h "output_flag")))
    (setf (highs:bool-option h "output_flag") 42)
    (ok (eq t (highs:bool-option h "output_flag")) "a generalized boolean in, T or NIL out")
    (setf (highs:bool-option h "output_flag") nil)))

(deftest int-option-round-trip
  (highs:with-highs (h)
    (ok (= 123 (setf (highs:int-option h "simplex_iteration_limit") 123)))
    (ok (= 123 (highs:int-option h "simplex_iteration_limit")))
    (setf (highs:int-option h "simplex_iteration_limit") 0)
    (ok (= 0 (highs:int-option h "simplex_iteration_limit")))))

(deftest double-option-round-trip
  (highs:with-highs (h)
    (setf (highs:double-option h "time_limit") 12.5d0)
    (let ((value (highs:double-option h "time_limit")))
      (ok (typep value 'double-float))
      (ok (= 12.5d0 value)))
    (setf (highs:double-option h "time_limit") 3)
    (ok (eql 3d0 (highs:double-option h "time_limit")) "any real is coerced to a double")
    (setf (highs:double-option h "time_limit") 1/4)
    (ok (eql 0.25d0 (highs:double-option h "time_limit")))
    (setf (highs:double-option h "time_limit") (highs:infinity))
    (ok (= (highs:infinity) (highs:double-option h "time_limit")))))

(deftest string-option-round-trip
  (highs:with-highs (h)
    (ok (equal "off" (setf (highs:string-option h "presolve") "off")))
    (ok (equal "off" (highs:string-option h "presolve")))
    (setf (highs:string-option h "solver") "simplex")
    (ok (equal "simplex" (highs:string-option h "solver")))
    (ok (equal "off" (highs:string-option h "presolve")) "options are independent")))

(deftest-parametrize generic-option-round-trip
    ((name value expected type)
     :ids ("bool" "int" "double" "double-from-integer" "string")
     ("output_flag" t t :bool)
     ("simplex_iteration_limit" 77 77 :int)
     ("time_limit" 2.5d0 2.5d0 :double)
     ("time_limit" 7 7d0 :double)
     ("presolve" "off" "off" :string))
  ;; OPTION dispatches on the option's own type.
  (highs:with-highs (h)
    (ok (equal value (setf (highs:option h name) value)) "SETF returns the value given")
    (ok (equal (list expected type) (multiple-value-list (highs:option h name))))
    (when (eq type :bool)
      (setf (highs:option h name) nil)
      (ok (equal '(nil :bool) (multiple-value-list (highs:option h name)))))))

(defun highs-error-of (function)
  "The HIGHS-ERROR that calling FUNCTION signals, or NIL."
  (handler-case (progn (funcall function) nil)
    (highs:highs-error (condition) condition)))

(deftest-parametrize unknown-option
    ((operation)
     :ids ("option" "setf-option" "option-type"
           "bool-option" "int-option" "double-option" "string-option"
           "setf-bool-option" "setf-int-option" "setf-double-option" "setf-string-option")
     ((lambda (h) (highs:option h "no_such_option")))
     ((lambda (h) (setf (highs:option h "no_such_option") 1)))
     ((lambda (h) (highs:option-type h "no_such_option")))
     ((lambda (h) (highs:bool-option h "no_such_option")))
     ((lambda (h) (highs:int-option h "no_such_option")))
     ((lambda (h) (highs:double-option h "no_such_option")))
     ((lambda (h) (highs:string-option h "no_such_option")))
     ((lambda (h) (setf (highs:bool-option h "no_such_option") t)))
     ((lambda (h) (setf (highs:int-option h "no_such_option") 1)))
     ((lambda (h) (setf (highs:double-option h "no_such_option") 1d0)))
     ((lambda (h) (setf (highs:string-option h "no_such_option") "x"))))
  (highs:with-highs (h)
    (let ((condition (highs-error-of (lambda () (funcall operation h)))))
      (ok (typep condition 'highs:highs-error))
      (ok (not (typep condition 'highs:highs-closed-error)))
      (ok (eql -1 (highs:highs-error-status condition)) "kHighsStatusError, from the C API")
      (ok (stringp (highs:highs-error-operation condition)))
      (ok (eql 0 (search "Highs_" (highs:highs-error-operation condition)))
          "the operation is the C function that failed")
      (ok (search (highs:highs-error-operation condition) (princ-to-string condition))
          "the report names it"))
    (ok (equal "choose" (highs:string-option h "presolve")) "the handle is still usable")))

(deftest unknown-option-signals
  (highs:with-highs (h)
    (ok (signals (highs:option h "no_such_option") 'highs:highs-error))
    (ok (signals (setf (highs:option h "no_such_option") 1) 'highs:highs-error))))

(deftest-parametrize typed-accessor-of-another-type
    ((operation)
     :ids ("int-of-string" "string-of-double" "bool-of-double" "double-of-int"
           "setf-int-of-string" "setf-string-of-double" "setf-double-of-int" "setf-bool-of-string")
     ((lambda (h) (highs:int-option h "presolve")))
     ((lambda (h) (highs:string-option h "time_limit")))
     ((lambda (h) (highs:bool-option h "time_limit")))
     ((lambda (h) (highs:double-option h "simplex_iteration_limit")))
     ((lambda (h) (setf (highs:int-option h "presolve") 1)))
     ;; HiGHS itself would parse the string "3" into the double option; the
     ;; typed writer is strict.
     ((lambda (h) (setf (highs:string-option h "time_limit") "3")))
     ((lambda (h) (setf (highs:double-option h "simplex_iteration_limit") 3d0)))
     ((lambda (h) (setf (highs:bool-option h "presolve") t))))
  (highs:with-highs (h)
    (ok (typep (highs-error-of (lambda () (funcall operation h))) 'highs:highs-error))
    (ok (equal "choose" (highs:string-option h "presolve")) "nothing was changed")
    (ok (= (highs:infinity) (highs:double-option h "time_limit")))
    (ok (= 2147483647 (highs:int-option h "simplex_iteration_limit")))))

(deftest-parametrize value-highs-refuses
    ((operation)
     :ids ("string" "int" "double" "generic")
     ((lambda (h) (setf (highs:string-option h "presolve") "banana")))
     ((lambda (h) (setf (highs:int-option h "simplex_iteration_limit") -5)))
     ((lambda (h) (setf (highs:double-option h "primal_feasibility_tolerance") -1d0)))
     ((lambda (h) (setf (highs:option h "presolve") "banana"))))
  ;; A value outside what HiGHS allows for the option: the C API answers error.
  (highs:with-highs (h)
    (let ((condition (highs-error-of (lambda () (funcall operation h)))))
      (ok (typep condition 'highs:highs-error))
      (ok (eql -1 (highs:highs-error-status condition))))
    (ok (equal "choose" (highs:string-option h "presolve")))
    (ok (= 2147483647 (highs:int-option h "simplex_iteration_limit")))
    (ok (approx= 1d-7 (highs:double-option h "primal_feasibility_tolerance") 1d-12))))

(deftest-parametrize value-of-the-wrong-lisp-type
    ((operation)
     :ids ("int" "int-fraction" "double" "string" "generic-int" "generic-string" "generic-double")
     ((lambda (h) (setf (highs:int-option h "simplex_iteration_limit") "many")))
     ((lambda (h) (setf (highs:int-option h "simplex_iteration_limit") 1.5d0)))
     ((lambda (h) (setf (highs:double-option h "time_limit") "long")))
     ((lambda (h) (setf (highs:string-option h "presolve") 5)))
     ((lambda (h) (setf (highs:option h "simplex_iteration_limit") "many")))
     ((lambda (h) (setf (highs:option h "presolve") 5)))
     ((lambda (h) (setf (highs:option h "time_limit") "long"))))
  ;; Not HiGHS's business: a TYPE-ERROR before the C API is reached.
  (highs:with-highs (h)
    (ok (eq :type-error
            (handler-case (progn (funcall operation h) :no-error)
              (type-error () :type-error))))))

(deftest info-before-a-run
  ;; HiGHS has info values only after a run. Before, the value is NIL.
  (highs:with-highs (h)
    (apply #'highs:load-lp h *diet-lp*)
    (ok (equal '(nil :int) (multiple-value-list (highs:info h "simplex_iteration_count"))))
    (ok (equal '(nil :double) (multiple-value-list (highs:info h "objective_function_value"))))
    (ok (null (highs:simplex-iteration-count h)))
    (ok (null (highs:objective-value h)))))

(deftest info-after-a-run
  (with-solved (h status *diet-lp* '(("presolve" "off") ("solver" "simplex")))
    (ok (eq :optimal status))
    (multiple-value-bind (count type) (highs:info h "simplex_iteration_count")
      (ok (eq :int type))
      (ok (integerp count))
      (ok (<= 2 count 4) "two columns enter the basis: at least two iterations")
      (ok (eql count (highs:simplex-iteration-count h))))
    (multiple-value-bind (value type) (highs:info h "objective_function_value")
      (ok (eq :double type))
      (ok (typep value 'double-float))
      (ok (approx= 14 value))
      (ok (eql value (highs:objective-value h))))
    (multiple-value-bind (value type) (highs:info h "mip_node_count")
      (ok (eq :int64 type))
      (ok (integerp value)))
    (multiple-value-bind (value type) (highs:info h "primal_solution_status")
      (ok (eq :int type))
      (ok (eql 2 value) "kHighsSolutionStatusFeasible"))))

(deftest unknown-info
  (with-solved (h status *diet-lp*)
    (let ((condition (highs-error-of (lambda () (highs:info h "no_such_info")))))
      (ok (typep condition 'highs:highs-error))
      (ok (eql -1 (highs:highs-error-status condition)))
      (ok (eql 0 (search "Highs_" (highs:highs-error-operation condition)))))
    (ok (approx= 14 (highs:objective-value h)) "the handle is still usable")))
