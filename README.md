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
