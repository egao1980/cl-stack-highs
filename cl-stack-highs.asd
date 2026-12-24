(defsystem "cl-stack-highs"
  :version "1.16.1.0"
  :description "CFFI binding and native overlays for the HiGHS optimization solver"
  :author "Nikolai Matiushev"
  :license "MIT"
  :defsystem-depends-on ("asdf-native")
  :depends-on ("cffi")
  :serial t
  :pathname "src"
  :components ((:file "package")
               ;; $CL_STACK_HIGHS_NATIVE, native/ (overlay), lib/<os>-<arch>/ (checkout).
               ;; Not optional and no :system fall-back: the binding is written for
               ;; this HiGHS version, so a missing library is an error at load.
               (:native-library "highs" :versions ("1.16") :env "CL_STACK_HIGHS_NATIVE")
               (:file "macros")
               (:file "conditions")
               (:file "raw")
               (:file "handle")
               (:file "options")
               (:file "model"))
  :in-order-to ((test-op (test-op "cl-stack-highs/tests")))
  ;; Overlays: lib/<os>-<arch>/ per platform, from the :native-library component.
  :properties (:cl-repo (:provides ("cl-stack-highs"))))

(defsystem "cl-stack-highs/tests"
  :depends-on ("cl-stack-highs" "cffi" "asdf-native" "rove")
  :pathname "tests"
  :serial t
  :components ((:file "package")
               (:file "support")
               (:file "smoke-test")
               (:file "raw-test")
               (:file "handle-test")
               (:file "options-test")
               (:file "lp-test")
               (:file "certificates-test")
               (:file "limits-test"))
  :perform (test-op (o c)
                    (unless (symbol-call :rove :run c)
                      (error "tests failed for ~A" (component-name c)))))
