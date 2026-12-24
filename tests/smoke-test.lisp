(in-package #:cl-stack-highs/tests)

;;; The system loads and the native library is open: asdf-native found it and
;;; the C API's symbols resolve.

(deftest native-library-is-loaded
  (ok (find-package '#:cl-stack-highs))
  (let ((path (asdf-native:library-loaded-path "cl-stack-highs" "highs")))
    (ok path "asdf-native recorded the library it loaded")
    (ok (and path (probe-file path)) "the loaded library is a file"))
  (ok (cffi:foreign-symbol-pointer "Highs_create"))
  (ok (cffi:foreign-symbol-pointer "Highs_version")))
