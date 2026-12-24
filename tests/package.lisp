(defpackage #:cl-stack-highs/tests
  (:use #:cl #:rove)
  ;; Not :use: rove exports RUN too. Every symbol is written highs:name, so a
  ;; symbol the package does not export is a reader error, not a silent local one.
  (:local-nicknames (#:highs #:cl-stack-highs)))
