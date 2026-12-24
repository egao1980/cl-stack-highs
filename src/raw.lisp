(in-package #:cl-stack-highs)

;;; The raw layer: highs/interfaces/highs_c_api.h of HiGHS v1.16.1, one to one,
;;; in the header's order. Highs_fooBar is HIGHS-FOO-BAR and kHighsFooBar is
;;; +HIGHS-FOO-BAR+. Arguments are the header's, in its order: HighsInt is
;;; HIGHS-INT, double is :DOUBLE, const char* is :STRING, the solver and every
;;; array or out-parameter is :POINTER. Statuses are returned, never signalled.
;;; Callers wrap their calls in WITHOUT-FLOAT-TRAPS.

(cffi:defctype highs-int :int32
  "HighsInt of highs_c_api.h: 32 bits in the library this binding is built for.")

;;; --- constants

(defconstant +highs-maximum-string-length+ 512
  "kHighsMaximumStringLength: the size of the buffer of HIGHS-GET-STRING-OPTION-VALUE.")

(defconstant +highs-status-error+ -1 "kHighsStatusError")
(defconstant +highs-status-ok+ 0 "kHighsStatusOk")
(defconstant +highs-status-warning+ 1 "kHighsStatusWarning")

(defconstant +highs-var-type-continuous+ 0 "kHighsVarTypeContinuous")
(defconstant +highs-var-type-integer+ 1 "kHighsVarTypeInteger")
(defconstant +highs-var-type-semi-continuous+ 2 "kHighsVarTypeSemiContinuous")
(defconstant +highs-var-type-semi-integer+ 3 "kHighsVarTypeSemiInteger")
(defconstant +highs-var-type-implicit-integer+ 4 "kHighsVarTypeImplicitInteger")

(defconstant +highs-option-type-bool+ 0 "kHighsOptionTypeBool")
(defconstant +highs-option-type-int+ 1 "kHighsOptionTypeInt")
(defconstant +highs-option-type-double+ 2 "kHighsOptionTypeDouble")
(defconstant +highs-option-type-string+ 3 "kHighsOptionTypeString")

(defconstant +highs-info-type-int64+ -1 "kHighsInfoTypeInt64")
(defconstant +highs-info-type-int+ 1 "kHighsInfoTypeInt")
(defconstant +highs-info-type-double+ 2 "kHighsInfoTypeDouble")

(defconstant +highs-obj-sense-minimize+ 1 "kHighsObjSenseMinimize")
(defconstant +highs-obj-sense-maximize+ -1 "kHighsObjSenseMaximize")

(defconstant +highs-matrix-format-colwise+ 1 "kHighsMatrixFormatColwise")
(defconstant +highs-matrix-format-rowwise+ 2 "kHighsMatrixFormatRowwise")

(defconstant +highs-hessian-format-triangular+ 1 "kHighsHessianFormatTriangular")
(defconstant +highs-hessian-format-square+ 2 "kHighsHessianFormatSquare")

(defconstant +highs-solution-status-none+ 0 "kHighsSolutionStatusNone")
(defconstant +highs-solution-status-infeasible+ 1 "kHighsSolutionStatusInfeasible")
(defconstant +highs-solution-status-feasible+ 2 "kHighsSolutionStatusFeasible")

(defconstant +highs-basis-validity-invalid+ 0 "kHighsBasisValidityInvalid")
(defconstant +highs-basis-validity-valid+ 1 "kHighsBasisValidityValid")

(defconstant +highs-presolve-status-not-presolved+ -1 "kHighsPresolveStatusNotPresolved")
(defconstant +highs-presolve-status-not-reduced+ 0 "kHighsPresolveStatusNotReduced")
(defconstant +highs-presolve-status-infeasible+ 1 "kHighsPresolveStatusInfeasible")
(defconstant +highs-presolve-status-unbounded-or-infeasible+ 2
  "kHighsPresolveStatusUnboundedOrInfeasible")
(defconstant +highs-presolve-status-reduced+ 3 "kHighsPresolveStatusReduced")
(defconstant +highs-presolve-status-reduced-to-empty+ 4 "kHighsPresolveStatusReducedToEmpty")
(defconstant +highs-presolve-status-timeout+ 5 "kHighsPresolveStatusTimeout")
(defconstant +highs-presolve-status-null-error+ 6 "kHighsPresolveStatusNullError")
(defconstant +highs-presolve-status-options-error+ 7 "kHighsPresolveStatusOptionsError")
(defconstant +highs-presolve-status-out-of-memory+ 8 "kHighsPresolveStatusOutOfMemory")
(defconstant +highs-presolve-status-exception+ 9 "kHighsPresolveStatusException")

(defconstant +highs-model-status-notset+ 0 "kHighsModelStatusNotset")
(defconstant +highs-model-status-load-error+ 1 "kHighsModelStatusLoadError")
(defconstant +highs-model-status-model-error+ 2 "kHighsModelStatusModelError")
(defconstant +highs-model-status-presolve-error+ 3 "kHighsModelStatusPresolveError")
(defconstant +highs-model-status-solve-error+ 4 "kHighsModelStatusSolveError")
(defconstant +highs-model-status-postsolve-error+ 5 "kHighsModelStatusPostsolveError")
(defconstant +highs-model-status-model-empty+ 6 "kHighsModelStatusModelEmpty")
(defconstant +highs-model-status-optimal+ 7 "kHighsModelStatusOptimal")
(defconstant +highs-model-status-infeasible+ 8 "kHighsModelStatusInfeasible")
(defconstant +highs-model-status-unbounded-or-infeasible+ 9
  "kHighsModelStatusUnboundedOrInfeasible")
(defconstant +highs-model-status-unbounded+ 10 "kHighsModelStatusUnbounded")
(defconstant +highs-model-status-objective-bound+ 11 "kHighsModelStatusObjectiveBound")
(defconstant +highs-model-status-objective-target+ 12 "kHighsModelStatusObjectiveTarget")
(defconstant +highs-model-status-time-limit+ 13 "kHighsModelStatusTimeLimit")
(defconstant +highs-model-status-iteration-limit+ 14 "kHighsModelStatusIterationLimit")
(defconstant +highs-model-status-unknown+ 15 "kHighsModelStatusUnknown")
(defconstant +highs-model-status-solution-limit+ 16 "kHighsModelStatusSolutionLimit")
(defconstant +highs-model-status-interrupt+ 17 "kHighsModelStatusInterrupt")
(defconstant +highs-model-status-memory-limit+ 18 "kHighsModelStatusMemoryLimit")
(defconstant +highs-model-status-highs-interrupt+ 19 "kHighsModelStatusHighsInterrupt")

(defconstant +highs-basis-status-lower+ 0 "kHighsBasisStatusLower")
(defconstant +highs-basis-status-basic+ 1 "kHighsBasisStatusBasic")
(defconstant +highs-basis-status-upper+ 2 "kHighsBasisStatusUpper")
(defconstant +highs-basis-status-zero+ 3 "kHighsBasisStatusZero")
(defconstant +highs-basis-status-nonbasic+ 4 "kHighsBasisStatusNonbasic")

;;; --- functions, in the header's order

(cffi:defcfun ("Highs_lpCall" highs-lp-call) highs-int
  "Highs_lpCall: formulate and solve a linear program in one call, without a
solver instance. The model arrays are those of HIGHS-PASS-LP; the answer is
written to COL-VALUE, COL-DUAL, ROW-VALUE, ROW-DUAL, the two basis status
arrays and MODEL-STATUS. Returns a status."
  (num-col highs-int) (num-row highs-int) (num-nz highs-int)
  (a-format highs-int) (sense highs-int) (offset :double)
  (col-cost :pointer) (col-lower :pointer) (col-upper :pointer)
  (row-lower :pointer) (row-upper :pointer)
  (a-start :pointer) (a-index :pointer) (a-value :pointer)
  (col-value :pointer) (col-dual :pointer) (row-value :pointer) (row-dual :pointer)
  (col-basis-status :pointer) (row-basis-status :pointer) (model-status :pointer))

(cffi:defcfun ("Highs_create" highs-create) :pointer
  "Highs_create: create a solver instance and return its pointer. Release it
with HIGHS-DESTROY.")

(cffi:defcfun ("Highs_destroy" highs-destroy) :void
  "Highs_destroy: destroy the solver instance HIGHS and free its memory.
Returns nothing."
  (highs :pointer))

(cffi:defcfun ("Highs_version" highs-version) :string
  "Highs_version: the version of the library as a string, \"1.16.1\".")

(cffi:defcfun ("Highs_versionMajor" highs-version-major) highs-int
  "Highs_versionMajor: the major version number of the library.")

(cffi:defcfun ("Highs_versionMinor" highs-version-minor) highs-int
  "Highs_versionMinor: the minor version number of the library.")

(cffi:defcfun ("Highs_versionPatch" highs-version-patch) highs-int
  "Highs_versionPatch: the patch version number of the library.")

(cffi:defcfun ("Highs_githash" highs-githash) :string
  "Highs_githash: the git hash the library was built from, as a string.")

(cffi:defcfun ("Highs_readModel" highs-read-model) highs-int
  "Highs_readModel: read a model from the file FILENAME. Returns a status."
  (highs :pointer) (filename :string))

(cffi:defcfun ("Highs_writeModel" highs-write-model) highs-int
  "Highs_writeModel: write the model to the file FILENAME. Returns a status."
  (highs :pointer) (filename :string))

(cffi:defcfun ("Highs_clear" highs-clear) highs-int
  "Highs_clear: reset the options, then clear the model and the solver.
Returns a status."
  (highs :pointer))

(cffi:defcfun ("Highs_clearModel" highs-clear-model) highs-int
  "Highs_clearModel: remove the model and what was computed for it, keeping
the options. Returns a status."
  (highs :pointer))

(cffi:defcfun ("Highs_clearSolver" highs-clear-solver) highs-int
  "Highs_clearSolver: forget the solution and the basis, keeping the model and
the options. Returns a status."
  (highs :pointer))

(cffi:defcfun ("Highs_presolve" highs-presolve) highs-int
  "Highs_presolve: presolve the model. Returns a status."
  (highs :pointer))

(cffi:defcfun ("Highs_run" highs-run) highs-int
  "Highs_run: optimize the model. Returns a status; the outcome is
HIGHS-GET-MODEL-STATUS. Call it with floating-point traps masked."
  (highs :pointer))

(cffi:defcfun ("Highs_writeSolution" highs-write-solution) highs-int
  "Highs_writeSolution: write the solution to the file FILENAME (the empty
string is stdout). Returns a status."
  (highs :pointer) (filename :string))

(cffi:defcfun ("Highs_writeSolutionPretty" highs-write-solution-pretty) highs-int
  "Highs_writeSolutionPretty: write the solution to the file FILENAME in a
human-readable format. Returns a status."
  (highs :pointer) (filename :string))

(cffi:defcfun ("Highs_passLp" highs-pass-lp) highs-int
  "Highs_passLp: replace the model by a linear program. A-FORMAT is a
+HIGHS-MATRIX-FORMAT-...+ constant, SENSE a +HIGHS-OBJ-SENSE-...+ constant;
the cost and bound arrays have NUM-COL or NUM-ROW doubles, A-START one
HighsInt per column (row), A-INDEX and A-VALUE NUM-NZ entries. Returns a status."
  (highs :pointer) (num-col highs-int) (num-row highs-int) (num-nz highs-int)
  (a-format highs-int) (sense highs-int) (offset :double)
  (col-cost :pointer) (col-lower :pointer) (col-upper :pointer)
  (row-lower :pointer) (row-upper :pointer)
  (a-start :pointer) (a-index :pointer) (a-value :pointer))

(cffi:defcfun ("Highs_passMip" highs-pass-mip) highs-int
  "Highs_passMip: replace the model by a mixed-integer linear program: the
arguments of HIGHS-PASS-LP and INTEGRALITY, one +HIGHS-VAR-TYPE-...+ constant
per column. Returns a status."
  (highs :pointer) (num-col highs-int) (num-row highs-int) (num-nz highs-int)
  (a-format highs-int) (sense highs-int) (offset :double)
  (col-cost :pointer) (col-lower :pointer) (col-upper :pointer)
  (row-lower :pointer) (row-upper :pointer)
  (a-start :pointer) (a-index :pointer) (a-value :pointer)
  (integrality :pointer))

(cffi:defcfun ("Highs_passModel" highs-pass-model) highs-int
  "Highs_passModel: replace the model by a general one: a constraint matrix,
a Hessian (Q-NUM-NZ entries in Q-START, Q-INDEX, Q-VALUE, Q-FORMAT a
+HIGHS-HESSIAN-FORMAT-...+ constant; null pointers for a linear model) and
INTEGRALITY (a null pointer for a continuous model). Returns a status."
  (highs :pointer) (num-col highs-int) (num-row highs-int) (num-nz highs-int)
  (q-num-nz highs-int) (a-format highs-int) (q-format highs-int)
  (sense highs-int) (offset :double)
  (col-cost :pointer) (col-lower :pointer) (col-upper :pointer)
  (row-lower :pointer) (row-upper :pointer)
  (a-start :pointer) (a-index :pointer) (a-value :pointer)
  (q-start :pointer) (q-index :pointer) (q-value :pointer)
  (integrality :pointer))

(cffi:defcfun ("Highs_passHessian" highs-pass-hessian) highs-int
  "Highs_passHessian: set the Hessian of a quadratic objective, DIM by DIM with
NUM-NZ entries, FORMAT being +HIGHS-HESSIAN-FORMAT-TRIANGULAR+. Returns a status."
  (highs :pointer) (dim highs-int) (num-nz highs-int) (format highs-int)
  (start :pointer) (index :pointer) (value :pointer))

(cffi:defcfun ("Highs_setBoolOptionValue" highs-set-bool-option-value) highs-int
  "Highs_setBoolOptionValue: set the boolean option OPTION to VALUE (0 or 1).
Returns a status."
  (highs :pointer) (option :string) (value highs-int))

(cffi:defcfun ("Highs_setIntOptionValue" highs-set-int-option-value) highs-int
  "Highs_setIntOptionValue: set the integer option OPTION to VALUE. Returns a
status."
  (highs :pointer) (option :string) (value highs-int))

(cffi:defcfun ("Highs_setDoubleOptionValue" highs-set-double-option-value) highs-int
  "Highs_setDoubleOptionValue: set the double option OPTION to VALUE. Returns a
status."
  (highs :pointer) (option :string) (value :double))

(cffi:defcfun ("Highs_setStringOptionValue" highs-set-string-option-value) highs-int
  "Highs_setStringOptionValue: set the option OPTION from the string VALUE.
HiGHS parses VALUE for an option that is not a string option. Returns a status."
  (highs :pointer) (option :string) (value :string))

(cffi:defcfun ("Highs_getBoolOptionValue" highs-get-bool-option-value) highs-int
  "Highs_getBoolOptionValue: write the boolean option OPTION to the HighsInt
at VALUE. Returns a status."
  (highs :pointer) (option :string) (value :pointer))

(cffi:defcfun ("Highs_getIntOptionValue" highs-get-int-option-value) highs-int
  "Highs_getIntOptionValue: write the integer option OPTION to the HighsInt at
VALUE. Returns a status."
  (highs :pointer) (option :string) (value :pointer))

(cffi:defcfun ("Highs_getDoubleOptionValue" highs-get-double-option-value) highs-int
  "Highs_getDoubleOptionValue: write the double option OPTION to the double at
VALUE. Returns a status."
  (highs :pointer) (option :string) (value :pointer))

(cffi:defcfun ("Highs_getStringOptionValue" highs-get-string-option-value) highs-int
  "Highs_getStringOptionValue: copy the string option OPTION to VALUE, a
buffer of +HIGHS-MAXIMUM-STRING-LENGTH+ chars. Returns a status."
  (highs :pointer) (option :string) (value :pointer))

(cffi:defcfun ("Highs_getOptionType" highs-get-option-type) highs-int
  "Highs_getOptionType: write the +HIGHS-OPTION-TYPE-...+ constant of the
option OPTION to the HighsInt at TYPE. Returns a status."
  (highs :pointer) (option :string) (type :pointer))

(cffi:defcfun ("Highs_resetOptions" highs-reset-options) highs-int
  "Highs_resetOptions: set every option to its default. Returns a status."
  (highs :pointer))

(cffi:defcfun ("Highs_getIntInfoValue" highs-get-int-info-value) highs-int
  "Highs_getIntInfoValue: write the integer info value INFO to the HighsInt at
VALUE. Returns a status: a warning when the info is not valid (before a run)."
  (highs :pointer) (info :string) (value :pointer))

(cffi:defcfun ("Highs_getDoubleInfoValue" highs-get-double-info-value) highs-int
  "Highs_getDoubleInfoValue: write the double info value INFO to the double at
VALUE. Returns a status: a warning when the info is not valid (before a run)."
  (highs :pointer) (info :string) (value :pointer))

(cffi:defcfun ("Highs_getInt64InfoValue" highs-get-int64-info-value) highs-int
  "Highs_getInt64InfoValue: write the 64-bit info value INFO to the int64_t at
VALUE. Returns a status: a warning when the info is not valid (before a run)."
  (highs :pointer) (info :string) (value :pointer))

(cffi:defcfun ("Highs_getInfoType" highs-get-info-type) highs-int
  "Highs_getInfoType: write the +HIGHS-INFO-TYPE-...+ constant of the info
value INFO to the HighsInt at TYPE. Returns a status."
  (highs :pointer) (info :string) (type :pointer))

(cffi:defcfun ("Highs_getSolution" highs-get-solution) highs-int
  "Highs_getSolution: copy the primal and dual solution to COL-VALUE and
COL-DUAL (one double per column), ROW-VALUE and ROW-DUAL (one per row).
Returns a status."
  (highs :pointer) (col-value :pointer) (col-dual :pointer)
  (row-value :pointer) (row-dual :pointer))

(cffi:defcfun ("Highs_getBasis" highs-get-basis) highs-int
  "Highs_getBasis: copy the +HIGHS-BASIS-STATUS-...+ constants of the basis to
COL-STATUS (one HighsInt per column) and ROW-STATUS (one per row). Returns a
status."
  (highs :pointer) (col-status :pointer) (row-status :pointer))

(cffi:defcfun ("Highs_getModelStatus" highs-get-model-status) highs-int
  "Highs_getModelStatus: the +HIGHS-MODEL-STATUS-...+ constant of the model."
  (highs :pointer))

(cffi:defcfun ("Highs_getDualRay" highs-get-dual-ray) highs-int
  "Highs_getDualRay: write whether a dual ray (a certificate of primal
infeasibility) exists to the HighsInt at HAS-DUAL-RAY and, when it does, the
ray to DUAL-RAY-VALUE (one double per row). Asked when the model status is
not infeasible, HiGHS may solve again. Returns a status."
  (highs :pointer) (has-dual-ray :pointer) (dual-ray-value :pointer))

(cffi:defcfun ("Highs_getDualUnboundednessDirection"
               highs-get-dual-unboundedness-direction)
    highs-int
  "Highs_getDualUnboundednessDirection: write whether a dual unboundedness
direction exists to the HighsInt at HAS-DUAL-UNBOUNDEDNESS-DIRECTION and, when
it does, the direction to DUAL-UNBOUNDEDNESS-DIRECTION-VALUE (one double per
column). Returns a status."
  (highs :pointer) (has-dual-unboundedness-direction :pointer)
  (dual-unboundedness-direction-value :pointer))

(cffi:defcfun ("Highs_getPrimalRay" highs-get-primal-ray) highs-int
  "Highs_getPrimalRay: write whether a primal ray (a certificate of
unboundedness) exists to the HighsInt at HAS-PRIMAL-RAY and, when it does, the
ray to PRIMAL-RAY-VALUE (one double per column). Returns a status."
  (highs :pointer) (has-primal-ray :pointer) (primal-ray-value :pointer))

(cffi:defcfun ("Highs_getObjectiveValue" highs-get-objective-value) :double
  "Highs_getObjectiveValue: the primal objective function value."
  (highs :pointer))

(cffi:defcfun ("Highs_setBasis" highs-set-basis) highs-int
  "Highs_setBasis: set the basis from COL-STATUS and ROW-STATUS, arrays of
+HIGHS-BASIS-STATUS-...+ constants. Returns a status."
  (highs :pointer) (col-status :pointer) (row-status :pointer))

(cffi:defcfun ("Highs_setLogicalBasis" highs-set-logical-basis) highs-int
  "Highs_setLogicalBasis: set the basis of the slack variables. Returns a status."
  (highs :pointer))

(cffi:defcfun ("Highs_setSolution" highs-set-solution) highs-int
  "Highs_setSolution: set a starting solution. The header's order is
COL-VALUE, ROW-VALUE, COL-DUAL, ROW-DUAL; a null pointer leaves a part out.
Returns a status."
  (highs :pointer) (col-value :pointer) (row-value :pointer)
  (col-dual :pointer) (row-dual :pointer))

(cffi:defcfun ("Highs_getRunTime" highs-get-run-time) :double
  "Highs_getRunTime: the cumulative wall-clock time of the solver, in seconds."
  (highs :pointer))

(cffi:defcfun ("Highs_addCol" highs-add-col) highs-int
  "Highs_addCol: add a column with its COST, bounds and NUM-NEW-NZ matrix
entries (row indices INDEX, values VALUE). Returns a status."
  (highs :pointer) (cost :double) (lower :double) (upper :double)
  (num-new-nz highs-int) (index :pointer) (value :pointer))

(cffi:defcfun ("Highs_addCols" highs-add-cols) highs-int
  "Highs_addCols: add NUM-NEW-COL columns with their costs, bounds and
NUM-NEW-NZ matrix entries in compressed column form. Returns a status."
  (highs :pointer) (num-new-col highs-int)
  (costs :pointer) (lower :pointer) (upper :pointer)
  (num-new-nz highs-int) (starts :pointer) (index :pointer) (value :pointer))

(cffi:defcfun ("Highs_addVar" highs-add-var) highs-int
  "Highs_addVar: add a variable with bounds LOWER and UPPER, no cost and no
matrix entries. Returns a status."
  (highs :pointer) (lower :double) (upper :double))

(cffi:defcfun ("Highs_addVars" highs-add-vars) highs-int
  "Highs_addVars: add NUM-NEW-VAR variables with the bounds in LOWER and
UPPER. Returns a status."
  (highs :pointer) (num-new-var highs-int) (lower :pointer) (upper :pointer))

(cffi:defcfun ("Highs_addRow" highs-add-row) highs-int
  "Highs_addRow: add a row with its bounds and NUM-NEW-NZ matrix entries
(column indices INDEX, values VALUE). Returns a status."
  (highs :pointer) (lower :double) (upper :double)
  (num-new-nz highs-int) (index :pointer) (value :pointer))

(cffi:defcfun ("Highs_addRows" highs-add-rows) highs-int
  "Highs_addRows: add NUM-NEW-ROW rows with their bounds and NUM-NEW-NZ matrix
entries in compressed row form. Returns a status."
  (highs :pointer) (num-new-row highs-int) (lower :pointer) (upper :pointer)
  (num-new-nz highs-int) (starts :pointer) (index :pointer) (value :pointer))

(cffi:defcfun ("Highs_changeObjectiveSense" highs-change-objective-sense) highs-int
  "Highs_changeObjectiveSense: set the sense of the objective to SENSE, a
+HIGHS-OBJ-SENSE-...+ constant. Returns a status."
  (highs :pointer) (sense highs-int))

(cffi:defcfun ("Highs_changeObjectiveOffset" highs-change-objective-offset) highs-int
  "Highs_changeObjectiveOffset: set the constant term of the objective.
Returns a status."
  (highs :pointer) (offset :double))

(cffi:defcfun ("Highs_changeColIntegrality" highs-change-col-integrality) highs-int
  "Highs_changeColIntegrality: set the integrality of column COL to
INTEGRALITY, a +HIGHS-VAR-TYPE-...+ constant. Returns a status."
  (highs :pointer) (col highs-int) (integrality highs-int))

(cffi:defcfun ("Highs_changeColCost" highs-change-col-cost) highs-int
  "Highs_changeColCost: set the objective coefficient of column COL. Returns a
status."
  (highs :pointer) (col highs-int) (cost :double))

(cffi:defcfun ("Highs_changeColBounds" highs-change-col-bounds) highs-int
  "Highs_changeColBounds: set the bounds of column COL. Returns a status."
  (highs :pointer) (col highs-int) (lower :double) (upper :double))

(cffi:defcfun ("Highs_changeRowBounds" highs-change-row-bounds) highs-int
  "Highs_changeRowBounds: set the bounds of row ROW. Returns a status."
  (highs :pointer) (row highs-int) (lower :double) (upper :double))

(cffi:defcfun ("Highs_changeCoeff" highs-change-coeff) highs-int
  "Highs_changeCoeff: set the matrix entry of row ROW and column COL to VALUE.
Returns a status."
  (highs :pointer) (row highs-int) (col highs-int) (value :double))

(cffi:defcfun ("Highs_getObjectiveSense" highs-get-objective-sense) highs-int
  "Highs_getObjectiveSense: write the +HIGHS-OBJ-SENSE-...+ constant of the
objective to the HighsInt at SENSE. Returns a status."
  (highs :pointer) (sense :pointer))

(cffi:defcfun ("Highs_getObjectiveOffset" highs-get-objective-offset) highs-int
  "Highs_getObjectiveOffset: write the constant term of the objective to the
double at OFFSET. Returns a status."
  (highs :pointer) (offset :pointer))

(cffi:defcfun ("Highs_deleteColsByRange" highs-delete-cols-by-range) highs-int
  "Highs_deleteColsByRange: delete the columns FROM-COL to TO-COL, both
included. Returns a status."
  (highs :pointer) (from-col highs-int) (to-col highs-int))

(cffi:defcfun ("Highs_deleteRowsByRange" highs-delete-rows-by-range) highs-int
  "Highs_deleteRowsByRange: delete the rows FROM-ROW to TO-ROW, both included.
Returns a status."
  (highs :pointer) (from-row highs-int) (to-row highs-int))

(cffi:defcfun ("Highs_getInfinity" highs-get-infinity) :double
  "Highs_getInfinity: the value HiGHS uses for infinity, a double."
  (highs :pointer))

(cffi:defcfun ("Highs_getSizeofHighsInt" highs-get-sizeof-highs-int) highs-int
  "Highs_getSizeofHighsInt: the size of HighsInt in the library, in bytes (4)."
  (highs :pointer))

(cffi:defcfun ("Highs_getNumCol" highs-get-num-col) highs-int
  "Highs_getNumCol: the number of columns of the model."
  (highs :pointer))

(cffi:defcfun ("Highs_getNumRow" highs-get-num-row) highs-int
  "Highs_getNumRow: the number of rows of the model."
  (highs :pointer))

(cffi:defcfun ("Highs_getNumNz" highs-get-num-nz) highs-int
  "Highs_getNumNz: the number of non-zeros of the constraint matrix."
  (highs :pointer))

(cffi:defcfun ("Highs_getHessianNumNz" highs-get-hessian-num-nz) highs-int
  "Highs_getHessianNumNz: the number of non-zeros of the Hessian."
  (highs :pointer))

(cffi:defcfun ("Highs_resetThreadScheduler" highs-reset-thread-scheduler) :void
  "Highs_resetThreadScheduler: release the resources of the library's thread
scheduler; BLOCKING non-zero waits for its threads. Returns nothing."
  (blocking highs-int))

(cffi:defcfun ("Highs_getThreadSchedulerNumThreads"
               highs-get-thread-scheduler-num-threads)
    highs-int
  "Highs_getThreadSchedulerNumThreads: the number of threads of the library's
thread scheduler, or 0 when it is not initialized.")
