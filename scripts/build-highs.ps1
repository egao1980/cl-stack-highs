# Build the HiGHS shared library from source into lib/windows-amd64/.
# Requires: Visual Studio Build Tools (MSVC x64), cmake, tar.
# Usage: .\scripts\build-highs.ps1
# Env: HIGHS_VERSION (default 1.16.1), DEST_DIR (optional)
$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$HighsVersion = if ($env:HIGHS_VERSION) { $env:HIGHS_VERSION } else { "1.16.1" }
$Os = "windows"
$Arch = "amd64"
$Out = if ($env:DEST_DIR) { $env:DEST_DIR } else { Join-Path $Root "lib\$Os-$Arch" }
$Build = Join-Path $Root "build\highs-$HighsVersion-$Os-$Arch"
$SrcTgz = Join-Path $Root "build\highs-$HighsVersion.tar.gz"
$SrcUrl = "https://github.com/ERGO-Code/HiGHS/archive/refs/tags/v$HighsVersion.tar.gz"

New-Item -ItemType Directory -Force -Path (Join-Path $Root "build") | Out-Null
New-Item -ItemType Directory -Force -Path $Out | Out-Null

if (-not (Test-Path $SrcTgz)) {
  Write-Host "==> download $SrcUrl"
  Invoke-WebRequest -Uri $SrcUrl -OutFile $SrcTgz
}

if (Test-Path $Build) { Remove-Item -Recurse -Force $Build }
$Src = Join-Path $Build "src"
New-Item -ItemType Directory -Force -Path $Src | Out-Null
# Windows' own bsdtar: a GNU tar earlier on PATH reads "D:" as a remote host.
$tar = Join-Path $env:SystemRoot "System32\tar.exe"
if (-not (Test-Path $tar)) { $tar = "tar" }
& $tar -xzf $SrcTgz -C $Src --strip-components=1
if ($LASTEXITCODE -ne 0) { throw "tar failed: $SrcTgz" }

# MSVC x64 environment. Without it cmake may pick another compiler on PATH
# (a MinGW gcc), whose DLL needs libstdc++ and libgcc DLLs at run time.
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vswhere) {
  $vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
    -property installationPath
  if ($vsPath) {
    $devCmd = Join-Path $vsPath "Common7\Tools\VsDevCmd.bat"
    if (Test-Path $devCmd) {
      Write-Host "==> enter VS x64 env via VsDevCmd.bat"
      cmd /c "`"$devCmd`" -arch=amd64 -host_arch=amd64 && set" | ForEach-Object {
        if ($_ -match '^(.*?)=(.*)$') { Set-Item -Path "env:$($matches[1])" -Value $matches[2] }
      }
    }
  }
}

if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) { throw "cmake not found" }
if (-not (Get-Command cl -ErrorAction SilentlyContinue)) { throw "cl.exe (MSVC) not found: install the Visual Studio Build Tools C++ workload" }

$Prefix = Join-Path $Build "prefix"
$CmakeBuild = Join-Path $Build "build"

# Ninja (shipped with the Build Tools) compiles in parallel with cl.exe; without
# it the default Visual Studio generator is used, with /MP for the same effect.
$generator = @()
if (Get-Command ninja -ErrorAction SilentlyContinue) {
  $generator = @("-G", "Ninja", "-DCMAKE_C_COMPILER=cl", "-DCMAKE_CXX_COMPILER=cl")
} else {
  $generator = @("-A", "x64")
  $env:CL = "/MP $($env:CL)"
}

Write-Host "==> cmake/build HiGHS $HighsVersion -> $Out"
# Static C runtime (/MT): the DLL then needs no vcruntime140 / msvcp140 DLLs,
# which a clean Windows does not have. BUILD_SHARED_EXTRAS_LIB=OFF links the
# highs_extras plugin into highs.dll: one file, nothing loaded by name later.
cmake -S $Src -B $CmakeBuild @generator `
  -DCMAKE_BUILD_TYPE=Release `
  -DCMAKE_INSTALL_PREFIX="$Prefix" `
  -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded `
  -DBUILD_SHARED_LIBS=ON `
  -DBUILD_SHARED_EXTRAS_LIB=OFF `
  -DBUILD_CXX_EXE=OFF `
  -DBUILD_TESTING=OFF `
  -DBUILD_EXAMPLES=OFF `
  -DZLIB=OFF `
  -DFORTRAN=OFF `
  -DCSHARP=OFF
if ($LASTEXITCODE -ne 0) { throw "cmake configure failed" }
$cache = Get-Content (Join-Path $CmakeBuild "CMakeCache.txt")
$cxx = ($cache | Select-String '^CMAKE_CXX_COMPILER:' | Select-Object -First 1).Line
Write-Host "==> $cxx"
if ($cxx -notmatch '(?i)[\\/=]cl(\.exe)?$') { throw "not the MSVC compiler: $cxx" }
cmake --build $CmakeBuild --config Release -j
if ($LASTEXITCODE -ne 0) { throw "cmake build failed" }
cmake --install $CmakeBuild --config Release
if ($LASTEXITCODE -ne 0) { throw "cmake install failed" }

Write-Host "==> stage DLLs into $Out"
if (Test-Path $Out) { Remove-Item -Recurse -Force $Out }
New-Item -ItemType Directory -Force -Path $Out | Out-Null

$search = @(
  (Join-Path $Prefix "bin"),
  (Join-Path $Prefix "lib"),
  (Join-Path $CmakeBuild "bin"),
  (Join-Path $CmakeBuild "bin\Release"),
  (Join-Path $CmakeBuild "Release"),
  $CmakeBuild
)
$names = @("highs.dll", "libhighs.dll")
$copied = $false
foreach ($dir in $search) {
  if (-not (Test-Path $dir)) { continue }
  foreach ($name in $names) {
    $src = Join-Path $dir $name
    if (Test-Path $src) {
      Copy-Item $src (Join-Path $Out "highs.dll") -Force
      $copied = $true
      Write-Host "  copied $src -> highs.dll"
      break
    }
  }
  if ($copied) { break }
}

if (-not $copied) {
  Get-ChildItem -Recurse $Prefix -Filter *.dll -ErrorAction SilentlyContinue | Format-Table FullName
  Get-ChildItem -Recurse $CmakeBuild -Filter *.dll -ErrorAction SilentlyContinue | Format-Table FullName
  throw "highs.dll not found under $Prefix"
}

# The DLL must stand alone: report what it imports, refuse a dynamic C/C++ runtime.
if (Get-Command dumpbin -ErrorAction SilentlyContinue) {
  $deps = @(& dumpbin /nologo /dependents (Join-Path $Out "highs.dll") | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '(?i)\.dll$' -and $_ -notmatch '(?i)^Dump of file' })
  Write-Host "==> imports: $($deps -join ', ')"
  $bad = @($deps | Where-Object { $_ -match '(?i)^(vcruntime|msvcp|vcomp|concrt|libstdc|libgcc|libwinpthread)' })
  if ($bad.Count) { throw "highs.dll needs runtime DLLs a clean Windows lacks: $($bad -join ', ')" }
}

Write-Host "==> staged:"
Get-ChildItem $Out | Format-Table Name, Length
Write-Host "OK: HiGHS $HighsVersion -> $Os/$Arch"
