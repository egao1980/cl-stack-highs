(in-package #:cl-stack-highs)

;;; Options and info values of the safe layer. NAME is HiGHS's own string:
;;; "presolve", "simplex_iteration_limit", "objective_function_value", ...
;;;
;;; Order of the checks of every accessor: the handle is open; the name is a
;;; string; the option exists (Highs_getOptionType; an unknown name is its
;;; status -1); a typed accessor is used on an option of its own type (our
;;; check: Highs_setStringOptionValue would parse "3" into a double option);
;;; the value is of the Lisp type the option takes (a TYPE-ERROR); the C call.

(defun ensure-name (name)
  "NAME when it is a string; a TYPE-ERROR otherwise."
  (if (stringp name)
      name
      (type-failure name 'string)))

(defun option-type (highs name)
  "The type of the option NAME of HIGHS: :BOOL, :INT, :DOUBLE or :STRING.
Signals HIGHS-ERROR when HiGHS has no option of that name."
  (open-pointer highs "Highs_getOptionType")
  (ensure-name name)
  (cffi:with-foreign-object (type 'highs-int)
    (raw-status highs "Highs_getOptionType" #'highs-get-option-type name type)
    (let ((code (cffi:mem-ref type 'highs-int)))
      (cond ((= code +highs-option-type-bool+) :bool)
            ((= code +highs-option-type-int+) :int)
            ((= code +highs-option-type-double+) :double)
            ((= code +highs-option-type-string+) :string)
            (t (error 'highs-error :operation "Highs_getOptionType"
                                   :detail (format nil "option ~S has the unknown type code ~D"
                                                   name code)))))))

(defun ensure-option-type (highs name expected operation)
  "Signal HIGHS-ERROR unless the option NAME of HIGHS is of the type EXPECTED.
OPERATION is the typed C function that is then not called: the status is NIL."
  (let ((actual (option-type highs name)))
    (unless (eq actual expected)
      (error 'highs-error
             :operation operation
             :detail (format nil "option ~S is of type ~(~A~), not ~(~A~)"
                             name actual expected)))))

;;; Readers and writers per type, for an option known to be of that type.

(defun read-bool-option (highs name)
  (cffi:with-foreign-object (value 'highs-int)
    (raw-status highs "Highs_getBoolOptionValue" #'highs-get-bool-option-value name value)
    (/= 0 (cffi:mem-ref value 'highs-int))))

(defun read-int-option (highs name)
  (cffi:with-foreign-object (value 'highs-int)
    (raw-status highs "Highs_getIntOptionValue" #'highs-get-int-option-value name value)
    (cffi:mem-ref value 'highs-int)))

(defun read-double-option (highs name)
  (cffi:with-foreign-object (value :double)
    (raw-status highs "Highs_getDoubleOptionValue" #'highs-get-double-option-value name value)
    (cffi:mem-ref value :double)))

(defun read-string-option (highs name)
  ;; one char more than the header asks for, zeroed: the result is terminated
  ;; whether or not kHighsMaximumStringLength counts the terminator
  (with-foreign-arrays ((value :char (1+ +highs-maximum-string-length+)))
    (raw-status highs "Highs_getStringOptionValue" #'highs-get-string-option-value name value)
    (cffi:foreign-string-to-lisp value)))

(defun write-bool-option (highs name value)
  (raw-status highs "Highs_setBoolOptionValue" #'highs-set-bool-option-value
              name (if value 1 0)))

(defun write-int-option (highs name value)
  (unless (typep value '(signed-byte 32))
    (type-failure value '(signed-byte 32)))
  (raw-status highs "Highs_setIntOptionValue" #'highs-set-int-option-value name value))

(defun write-double-option (highs name value)
  (unless (realp value)
    (type-failure value 'real))
  (raw-status highs "Highs_setDoubleOptionValue" #'highs-set-double-option-value
              name (coerce value 'double-float)))

(defun write-string-option (highs name value)
  (unless (stringp value)
    (type-failure value 'string))
  (raw-status highs "Highs_setStringOptionValue" #'highs-set-string-option-value name value))

;;; The public accessors.

(defun bool-option (highs name)
  "The value of the boolean option NAME of HIGHS: T or NIL. Signals
HIGHS-ERROR when there is no such option or it is not a boolean option."
  (ensure-option-type highs name :bool "Highs_getBoolOptionValue")
  (read-bool-option highs name))

(defun (setf bool-option) (value highs name)
  "Set the boolean option NAME of HIGHS to true or false; VALUE is a
generalized boolean. Returns VALUE. Signals HIGHS-ERROR when there is no such
option or it is not a boolean option; nothing is changed then."
  (ensure-option-type highs name :bool "Highs_setBoolOptionValue")
  (write-bool-option highs name value)
  value)

(defun int-option (highs name)
  "The value of the integer option NAME of HIGHS. Signals HIGHS-ERROR when
there is no such option or it is not an integer option."
  (ensure-option-type highs name :int "Highs_getIntOptionValue")
  (read-int-option highs name))

(defun (setf int-option) (value highs name)
  "Set the integer option NAME of HIGHS to VALUE, a 32-bit integer (anything
else is a TYPE-ERROR). Returns VALUE. Signals HIGHS-ERROR when there is no
such option, it is not an integer option, or HiGHS refuses the value; nothing
is changed then."
  (ensure-option-type highs name :int "Highs_setIntOptionValue")
  (write-int-option highs name value)
  value)

(defun double-option (highs name)
  "The value of the double option NAME of HIGHS, a DOUBLE-FLOAT. Signals
HIGHS-ERROR when there is no such option or it is not a double option."
  (ensure-option-type highs name :double "Highs_getDoubleOptionValue")
  (read-double-option highs name))

(defun (setf double-option) (value highs name)
  "Set the double option NAME of HIGHS to VALUE, a real of any kind (anything
else is a TYPE-ERROR). Returns VALUE as given. Signals HIGHS-ERROR when there
is no such option, it is not a double option, or HiGHS refuses the value;
nothing is changed then."
  (ensure-option-type highs name :double "Highs_setDoubleOptionValue")
  (write-double-option highs name value)
  value)

(defun string-option (highs name)
  "The value of the string option NAME of HIGHS. Signals HIGHS-ERROR when
there is no such option or it is not a string option."
  (ensure-option-type highs name :string "Highs_getStringOptionValue")
  (read-string-option highs name))

(defun (setf string-option) (value highs name)
  "Set the string option NAME of HIGHS to VALUE, a string (anything else is a
TYPE-ERROR). Returns VALUE. Signals HIGHS-ERROR when there is no such option,
it is not a string option (HiGHS itself would parse the string), or HiGHS
refuses the value; nothing is changed then."
  (ensure-option-type highs name :string "Highs_setStringOptionValue")
  (write-string-option highs name value)
  value)

(defun option (highs name)
  "The value of the option NAME of HIGHS and its type, :BOOL, :INT, :DOUBLE
or :STRING: T or NIL, an integer, a DOUBLE-FLOAT or a string. Signals
HIGHS-ERROR when HiGHS has no option of that name."
  (let ((type (option-type highs name)))
    (values (ecase type
              (:bool (read-bool-option highs name))
              (:int (read-int-option highs name))
              (:double (read-double-option highs name))
              (:string (read-string-option highs name)))
            type)))

(defun (setf option) (value highs name)
  "Set the option NAME of HIGHS to VALUE, which must suit the option's type: a
generalized boolean, a 32-bit integer, a real or a string (a TYPE-ERROR
otherwise). Returns VALUE. Signals HIGHS-ERROR when there is no such option or
HiGHS refuses the value; nothing is changed then."
  (ecase (option-type highs name)
    (:bool (write-bool-option highs name value))
    (:int (write-int-option highs name value))
    (:double (write-double-option highs name value))
    (:string (write-string-option highs name value)))
  value)

;;; --- info

(defun info-type (highs name)
  "The type of the info value NAME of HIGHS: :INT, :INT64 or :DOUBLE."
  (cffi:with-foreign-object (type 'highs-int)
    (raw-status highs "Highs_getInfoType" #'highs-get-info-type name type)
    (let ((code (cffi:mem-ref type 'highs-int)))
      (cond ((= code +highs-info-type-int+) :int)
            ((= code +highs-info-type-int64+) :int64)
            ((= code +highs-info-type-double+) :double)
            (t (error 'highs-error :operation "Highs_getInfoType"
                                   :detail (format nil "info ~S has the unknown type code ~D"
                                                   name code)))))))

(defun info (highs name)
  "The info value NAME of HIGHS and its type, :INT, :INT64 or :DOUBLE: an
integer or a DOUBLE-FLOAT. The value is NIL while HiGHS has no valid info:
before a run, and after the model is replaced. Signals HIGHS-ERROR when HiGHS
has no info value of that name."
  (open-pointer highs "Highs_getInfoType")
  (ensure-name name)
  (let ((type (info-type highs name)))
    (flet ((value (operation function foreign-type)
             (cffi:with-foreign-object (value foreign-type)
               ;; a warning is how the C API says the info is not valid: the
               ;; out-parameter is then untouched
               (when (= +highs-status-ok+ (raw-status highs operation function name value))
                 (cffi:mem-ref value foreign-type)))))
      (values (ecase type
                (:int (value "Highs_getIntInfoValue" #'highs-get-int-info-value 'highs-int))
                (:int64 (value "Highs_getInt64InfoValue" #'highs-get-int64-info-value :int64))
                (:double (value "Highs_getDoubleInfoValue" #'highs-get-double-info-value :double)))
              type))))

(defun simplex-iteration-count (highs)
  "The number of simplex iterations of the runs of HIGHS on its model, the
info value \"simplex_iteration_count\"; NIL before a run."
  (values (info highs "simplex_iteration_count")))

(defun objective-value (highs)
  "The objective value HIGHS found, a DOUBLE-FLOAT, the info value
\"objective_function_value\"; NIL before a run."
  (values (info highs "objective_function_value")))
