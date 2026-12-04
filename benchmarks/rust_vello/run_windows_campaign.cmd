@echo off
setlocal

set "WGPU_BACKEND=dx12"
set "VECTORY_RUNS=%~1"
if not defined VECTORY_RUNS set "VECTORY_RUNS=10"
set "VECTORY_VARIANT=%~2"
if not defined VECTORY_VARIANT set "VECTORY_VARIANT=geometry_only"
set "VECTORY_OUTPUT_DIR=%~3"
set "WGPU_ADAPTER_NAME=%~4"

where cargo.exe >nul 2>nul
if errorlevel 1 (
  echo Cargo no encontrado en PATH 1>&2
  exit /b 1
)

pushd "%~dp0"
if errorlevel 1 exit /b 1

if defined VECTORY_OUTPUT_DIR if not exist "%VECTORY_OUTPUT_DIR%" (
  mkdir "%VECTORY_OUTPUT_DIR%"
  if errorlevel 1 (
    popd
    exit /b 1
  )
)

cargo.exe build --release --features gpu-profiler
if errorlevel 1 (
  popd
  exit /b 1
)

for /L %%i in (1,1,%VECTORY_RUNS%) do (
  echo campaign_run=%%i variant=%VECTORY_VARIANT% adapter=%WGPU_ADAPTER_NAME%
  if defined VECTORY_OUTPUT_DIR (
    target\release\vectory-rust-vello.exe --variant "%VECTORY_VARIANT%" > "%VECTORY_OUTPUT_DIR%\rust-vello-v3-%VECTORY_VARIANT%-run-%%i.txt"
  ) else (
    target\release\vectory-rust-vello.exe --variant "%VECTORY_VARIANT%"
  )
  if errorlevel 1 (
    popd
    exit /b 1
  )
)

popd
