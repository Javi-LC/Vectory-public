param([string]$FlutterSdk = '', [ValidateRange(1, 10)][int]$Runs = 1, [switch]$Text)
$ErrorActionPreference = 'Stop'
$labDirectory = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$sourceRunner = Join-Path $labDirectory 'build\windows\x64\runner\Release'
$sourceExecutable = Join-Path $sourceRunner 'vectory_effects_lab.exe'
foreach ($running in (Get-Process -Name 'vectory_effects_lab' -ErrorAction SilentlyContinue)) {
  if ($running.Path -and $running.Path -eq $sourceExecutable) {
    throw "Hay un Lab abierto desde $sourceExecutable. Conserva su sesión y ciérralo antes de compilar."
  }
}
$flutterCommand = if ($FlutterSdk) { Join-Path $FlutterSdk 'bin\flutter.bat' } else { (Get-Command flutter.bat -ErrorAction Stop).Source }
$campaignId = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([Guid]::NewGuid().ToString('N').Substring(0,8))
$campaign = Join-Path $labDirectory "build\shadow-evidence\glass-benchmark-runs\$campaignId"
New-Item -ItemType Directory -Path $campaign -Force | Out-Null
Push-Location -LiteralPath $labDirectory
try {
  & $flutterCommand build windows --release --target lib/glass_benchmark_main.dart
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo compilar el harness de cristal.' }
  $isolated = Join-Path $campaign 'runner'
  Copy-Item -LiteralPath $sourceRunner -Destination $isolated -Recurse
  for ($run=1; $run -le $Runs; $run++) {
    $reportPath = Join-Path $campaign "run-$run.json"
    $arguments = @(('"--output={0}"' -f $reportPath))
    if ($Text) { $arguments += '--text' }
    $process = Start-Process (Join-Path $isolated 'vectory_effects_lab.exe') -WorkingDirectory $isolated -ArgumentList $arguments -PassThru
    while (!$process.WaitForExit(1000)) { }
    $process.Refresh()
    if ($process.ExitCode -ne 0 -or !(Test-Path -LiteralPath $reportPath)) { throw 'El harness no produjo un informe válido.' }
    $report = Get-Content -LiteralPath $reportPath -Raw -Encoding utf8 | ConvertFrom-Json
    $expectedPhases = if ($Text) { 5 } else { 4 }
    if ($report.glass_harness_version -ne 2 -or $report.text_mode -ne $Text.IsPresent -or $report.phases.Count -ne $expectedPhases -or ($report.phases | Where-Object { $_.frames -eq 0 -or $_.last_error })) {
      throw "Muestras incompletas o error de render: $reportPath"
    }
  }
  [pscustomobject]@{commit=(& git rev-parse HEAD).Trim(); branch=(& git branch --show-current).Trim(); status=@(& git status --short); captured=(Get-Date).ToUniversalTime().ToString('o')} |
    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $campaign 'provenance.json') -Encoding utf8
  Get-ChildItem -LiteralPath $isolated -Recurse -File | ForEach-Object { Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256 } |
    Export-Csv -LiteralPath (Join-Path $campaign 'runner-sha256.csv') -NoTypeInformation
} finally {
  try {
    # Restore the normal entry, including when a measurement fails.
    & $flutterCommand build windows --release --target lib/main.dart
    if ($LASTEXITCODE -ne 0) { Write-Warning 'No se ha podido reconstruir el Lab normal.' }
  } finally { Pop-Location }
}
Write-Host "Datos crudos: $campaign"
