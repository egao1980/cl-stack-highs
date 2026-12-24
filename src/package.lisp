(defpackage #:cl-stack-highs
  (:use #:cl)
  (:documentation "CFFI binding of the HiGHS C API (highs_c_api.h, HiGHS v1.16.1).
Two layers. The raw layer is the C API one to one: HIGHS-<name> functions on a
foreign pointer, +HIGHS-...+ constants, statuses as integers. The safe layer
works on a HIGHS handle, owns the foreign memory, takes and returns Lisp
vectors of double-floats and keywords, and signals HIGHS-ERROR when the C API
answers kHighsStatusError. Contract: cl-stack docs/capabilities/optimize.md,
\"OP5a contract: cl-stack-highs 1.16.1.0\".")
  (:export
   ;; --- conditions
   #:highs-error #:highs-error-status #:highs-error-operation
   #:highs-closed-error
   #:highs-argument-error
   ;; --- safe layer: the handle
   #:highs #:make-highs #:close-highs #:highs-open-p #:highs-pointer
   #:with-highs #:call-with-highs
   #:without-float-traps #:call-without-float-traps
   ;; --- safe layer: the model
   #:load-lp #:num-col #:num-row #:num-nz #:infinity
   ;; --- safe layer: options and info
   #:option #:option-type
   #:bool-option #:int-option #:double-option #:string-option
   #:info #:simplex-iteration-count #:objective-value
   ;; --- safe layer: solving and answers
   #:run #:model-status #:solution #:basis #:dual-ray #:primal-ray
   #:model-status-keyword #:basis-status-keyword
   ;; --- raw layer: types and constants
   #:highs-int
   #:+highs-maximum-string-length+
   #:+highs-status-error+ #:+highs-status-ok+ #:+highs-status-warning+
   #:+highs-var-type-continuous+ #:+highs-var-type-integer+
   #:+highs-var-type-semi-continuous+ #:+highs-var-type-semi-integer+
   #:+highs-var-type-implicit-integer+
   #:+highs-option-type-bool+ #:+highs-option-type-int+
   #:+highs-option-type-double+ #:+highs-option-type-string+
   #:+highs-info-type-int64+ #:+highs-info-type-int+ #:+highs-info-type-double+
   #:+highs-obj-sense-minimize+ #:+highs-obj-sense-maximize+
   #:+highs-matrix-format-colwise+ #:+highs-matrix-format-rowwise+
   #:+highs-hessian-format-triangular+ #:+highs-hessian-format-square+
   #:+highs-solution-status-none+ #:+highs-solution-status-infeasible+
   #:+highs-solution-status-feasible+
   #:+highs-basis-validity-invalid+ #:+highs-basis-validity-valid+
   #:+highs-presolve-status-not-presolved+ #:+highs-presolve-status-not-reduced+
   #:+highs-presolve-status-infeasible+
   #:+highs-presolve-status-unbounded-or-infeasible+
   #:+highs-presolve-status-reduced+ #:+highs-presolve-status-reduced-to-empty+
   #:+highs-presolve-status-timeout+ #:+highs-presolve-status-null-error+
   #:+highs-presolve-status-options-error+ #:+highs-presolve-status-out-of-memory+
   #:+highs-presolve-status-exception+
   #:+highs-model-status-notset+ #:+highs-model-status-load-error+
   #:+highs-model-status-model-error+ #:+highs-model-status-presolve-error+
   #:+highs-model-status-solve-error+ #:+highs-model-status-postsolve-error+
   #:+highs-model-status-model-empty+ #:+highs-model-status-optimal+
   #:+highs-model-status-infeasible+
   #:+highs-model-status-unbounded-or-infeasible+
   #:+highs-model-status-unbounded+ #:+highs-model-status-objective-bound+
   #:+highs-model-status-objective-target+ #:+highs-model-status-time-limit+
   #:+highs-model-status-iteration-limit+ #:+highs-model-status-unknown+
   #:+highs-model-status-solution-limit+ #:+highs-model-status-interrupt+
   #:+highs-model-status-memory-limit+ #:+highs-model-status-highs-interrupt+
   #:+highs-basis-status-lower+ #:+highs-basis-status-basic+
   #:+highs-basis-status-upper+ #:+highs-basis-status-zero+
   #:+highs-basis-status-nonbasic+
   ;; --- raw layer: functions (Highs_fooBar is HIGHS-FOO-BAR)
   #:highs-lp-call
   #:highs-create #:highs-destroy
   #:highs-version #:highs-version-major #:highs-version-minor
   #:highs-version-patch #:highs-githash
   #:highs-read-model #:highs-write-model
   #:highs-clear #:highs-clear-model #:highs-clear-solver
   #:highs-presolve #:highs-run
   #:highs-write-solution #:highs-write-solution-pretty
   #:highs-pass-lp #:highs-pass-mip #:highs-pass-model #:highs-pass-hessian
   #:highs-set-bool-option-value #:highs-set-int-option-value
   #:highs-set-double-option-value #:highs-set-string-option-value
   #:highs-get-bool-option-value #:highs-get-int-option-value
   #:highs-get-double-option-value #:highs-get-string-option-value
   #:highs-get-option-type #:highs-reset-options
   #:highs-get-int-info-value #:highs-get-double-info-value
   #:highs-get-int64-info-value #:highs-get-info-type
   #:highs-get-solution #:highs-get-basis #:highs-get-model-status
   #:highs-get-dual-ray #:highs-get-dual-unboundedness-direction
   #:highs-get-primal-ray #:highs-get-objective-value
   #:highs-set-basis #:highs-set-logical-basis #:highs-set-solution
   #:highs-get-run-time
   #:highs-add-col #:highs-add-cols #:highs-add-var #:highs-add-vars
   #:highs-add-row #:highs-add-rows
   #:highs-change-objective-sense #:highs-change-objective-offset
   #:highs-change-col-integrality #:highs-change-col-cost
   #:highs-change-col-bounds #:highs-change-row-bounds #:highs-change-coeff
   #:highs-get-objective-sense #:highs-get-objective-offset
   #:highs-delete-cols-by-range #:highs-delete-rows-by-range
   #:highs-get-infinity #:highs-get-sizeof-highs-int
   #:highs-get-num-col #:highs-get-num-row #:highs-get-num-nz
   #:highs-get-hessian-num-nz
   #:highs-reset-thread-scheduler #:highs-get-thread-scheduler-num-threads))
