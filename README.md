# cl-stack-highs

MIT. A CFFI binding of the C API of [HiGHS](https://github.com/ERGO-Code/HiGHS)
(linear, mixed-integer and quadratic programming), with the HiGHS shared
library shipped as [cl-repository](https://github.com/egao1980/cl-repository)
platform overlays. The library is loaded at ASDF load.

| | |
|--|--|
| ASDF | `cl-stack-highs` |
| GHCR | `ghcr.io/egao1980/cl-systems/cl-stack-highs:<highs-ver>.<rev>` |
| Tracks | [egao1980/cl-stack#1068](https://github.com/egao1980/cl-stack/issues/1068) (OP5a) |
| Upstream | [ERGO-Code/HiGHS](https://github.com/ERGO-Code/HiGHS) **v1.16.1**, built from source |
| Contract | [optimize.md, "OP5a contract"](https://github.com/egao1980/cl-stack/blob/main/docs/capabilities/optimize.md) |

The protocol backend on top of it is `optimize-backend-highs`
([optimize-protocol](https://github.com/egao1980/optimize-protocol)).

## Platforms

| OS | Arch | Runner |
|----|------|--------|
| linux | amd64 | `ubuntu-latest` |
| linux | arm64 | `ubuntu-24.04-arm` |
| darwin | arm64 | `macos-latest` |
| darwin | amd64 | `macos-latest`, x86_64 cross build (`TARGET_ARCH=amd64`) |
| windows | amd64 | `windows-latest` (MSVC, static C runtime) |

## Consumer

```lisp
(asdf:load-system "cl-stack-highs")   ; finds and opens the HiGHS library
```

The library is looked for in `$CL_STACK_HIGHS_NATIVE`, then `native/` (the
installed overlay), then `lib/<os>-<arch>/` (a checkout). It is not optional
and there is no fall-back to a system HiGHS: when it is missing, loading
signals `asdf-native:native-library-not-found`, which lists the paths tried.

## API

Package `cl-stack-highs`, two layers, both exported. The full contract is the
"OP5a contract" section linked above; every exported function, macro and
condition has a docstring.

### Safe layer

A handle that owns the solver, Lisp sequences in, fresh Lisp vectors out,
conditions for failures.

```lisp
;; maximize 3x + 5y,  x <= 4,  2y <= 12,  3x + 2y <= 18,  x, y >= 0
(cl-stack-highs:with-highs (h)                    ; closed on any exit
  (cl-stack-highs:load-lp h :sense :maximize
                            :col-cost '(3 5) :col-lower '(0 0) :col-upper '(nil nil)
                            :row-lower '(nil nil nil) :row-upper '(4 12 18)
                            :a-start '(0 2) :a-index '(0 2 1 2) :a-value '(1 3 2 2))
  (list (multiple-value-list (cl-stack-highs:run h))
        (cl-stack-highs:objective-value h)
        (multiple-value-list (cl-stack-highs:solution h))
        (multiple-value-list (cl-stack-highs:basis h))))
;; => ((:OPTIMAL :OK)
;;     36.0d0
;;     (#(2.0d0 6.0d0) #(-0.0d0 -0.0d0) #(2.0d0 12.0d0 18.0d0) #(0.0d0 1.5d0 1.0d0))
;;     (#(:BASIC :BASIC) #(:BASIC :UPPER :UPPER)))
```

- **Handle:** `make-highs`, `close-highs`, `highs-open-p`, `highs-pointer`,
  `with-highs` / `call-with-highs`. HiGHS's log is off unless `:output t`.
  There is no finalizer: close what you make.
- **Model:** `load-lp` (lists or vectors of any reals; a bound of `NIL` is no
  bound; `:colwise` or `:rowwise`), `num-col`, `num-row`, `num-nz`, `infinity`.
- **Options and info**, by HiGHS's own names: `option`, `option-type`,
  `bool-option`, `int-option`, `double-option`, `string-option` (all
  `setf`-able; the typed ones are strict about the option's type), `info`,
  `simplex-iteration-count`, `objective-value`.
- **Solving and answers:** `run` returns the model status as a keyword and
  `:ok` or `:warning`; `model-status`, `solution` (column values, column duals,
  row values, row duals), `basis`, `dual-ray` (for `:infeasible`), `primal-ray`
  (for `:unbounded`), `model-status-keyword`, `basis-status-keyword`.

Infeasible, unbounded, a limit that was hit, a missing ray and info before a
run are values, not conditions.

### Conditions

| Condition | When |
|---|---|
| `highs-error` (an `error`) | the C API answered `kHighsStatusError`: an unknown option or info name, a value or a model HiGHS refuses, no solution or basis to give. `highs-error-status` is the C status (-1), or `NIL` when the C API was not called; `highs-error-operation` is the C function's name, e.g. `"Highs_passLp"` |
| `highs-closed-error` (a `highs-error`) | any operation on a closed handle, except `close-highs` and `highs-open-p` |
| `highs-argument-error` (a `highs-error`) | `load-lp` sequences whose lengths do not fit each other; the model on the handle is untouched |

An argument of the wrong Lisp type is a `type-error`, raised before the C API
is reached. There are no restarts in this version.

### Raw layer

The C API of `highs_c_api.h` one to one, for 71 fixed-prototype functions:
`Highs_fooBar` is `highs-foo-bar`, `kHighsFooBar` is `+highs-foo-bar+`, the
arguments are the header's in the header's order (`HighsInt` is the foreign
type `highs-int`, strings are Lisp strings, the solver, arrays and
out-parameters are foreign pointers). Statuses are returned as integers and
never signalled. HiGHS computes with infinities and NaNs, so wrap raw calls in
`without-float-traps`.

```lisp
;; maximize x over 0 <= x <= 4
(let ((p (cl-stack-highs:highs-create)))
  (unwind-protect
       (cl-stack-highs:without-float-traps
         (cl-stack-highs:highs-set-bool-option-value p "output_flag" 0)
         (cl-stack-highs:highs-add-var p 0d0 4d0)
         (cl-stack-highs:highs-change-col-cost p 0 1d0)
         (cl-stack-highs:highs-change-objective-sense
          p cl-stack-highs:+highs-obj-sense-maximize+)
         (list (cl-stack-highs:highs-run p)
               (cl-stack-highs:highs-get-model-status p)
               (cl-stack-highs:highs-get-objective-value p)))
    (cl-stack-highs:highs-destroy p)))
;; => (0 7 4.0d0)     ; kHighsStatusOk, kHighsModelStatusOptimal, the value
```

Raw calls work on a safe handle too, through `(highs-pointer h)`: integrality,
Hessians and incremental changes are reached that way. Not bound in this
version: callbacks, the deprecated functions, the `ByMask` / `BySet` variants
and the range getters, names, the basis inverse, ranging, IIS, crossover.

## Build the native library locally

```bash
./scripts/build-highs.sh                    # HIGHS_VERSION=1.16.1 by default
TARGET_ARCH=amd64 ./scripts/build-highs.sh  # macOS: x86_64 build on an arm64 Mac
# → lib/<os>-<arch>/libhighs*
```

```powershell
.\scripts\build-highs.ps1                   # → lib\windows-amd64\highs.dll
```

Both fetch the source of the tag, build one shared library with CMake
(Release, no executable, tests or examples, no zlib, HIPO off, the
`highs_extras` plugin linked in) and stage it. Linux links the C++ runtime
statically; Windows uses the static C runtime, so `highs.dll` imports only
`KERNEL32.dll`.

## Tests

```bash
cl-repo test --system cl-stack-highs
```
