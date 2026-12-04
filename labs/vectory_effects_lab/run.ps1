param([string]$Device='windows',[string]$FlutterSdk='', [switch]$Profile)
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
if ($FlutterSdk) { $flutter=Join-Path $FlutterSdk 'bin\flutter.bat' }
else {
  $command=Get-Command flutter.bat -ErrorAction SilentlyContinue
  if ($command) { $flutter=$command.Source }
  else { $flutter=Join-Path $env:USERPROFILE 'development\flutter-3.47.4\bin\flutter.bat' }
}
if (!(Test-Path $flutter)) { throw 'Indica -FlutterSdk con la ruta del SDK Flutter.' }
& $flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if ($Profile) { & $flutter run -d $Device --profile }
else { & $flutter run -d $Device }
exit $LASTEXITCODE
