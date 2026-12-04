param(
  [string]$FlutterSdk = '',
  [ValidateSet('profile', 'release')][string]$Mode = 'profile',
  [ValidateRange(1, 20)][int]$Runs = 3,
  [ValidateRange(500, 60000)][int]$WarmupMs = 2000,
  [ValidateRange(1000, 60000)][int]$MeasureMs = 5000,
  [string]$Scenes = 'rectangle,combined,stress',
  [string]$Interactions = 'pan,edit',
  [ValidateRange(0.125, 8.0)][double]$Zoom = 1,
  [switch]$Distinct,
  [switch]$RetainedOnly,
  [string]$OutputDirectory = '',
  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$labDirectory = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$buildMode = if ($Mode -eq 'profile') { 'Profile' } else { 'Release' }
$sourceRunner = Join-Path $labDirectory "build\windows\x64\runner\$buildMode"
$sourceExecutable = Join-Path $sourceRunner 'vectory_effects_lab.exe'

if (!$SkipBuild) {
  # Protect an application already running from the directory Flutter would write.
  foreach ($running in (Get-Process -Name 'vectory_effects_lab' -ErrorAction SilentlyContinue)) {
    if ($running.Path -and $running.Path -eq $sourceExecutable) {
      throw "Hay un Lab abierto desde $sourceExecutable. El script no reemplaza ni cierra ese proceso."
    }
  }
  if ($FlutterSdk) {
    $flutterCommand = Join-Path $FlutterSdk 'bin\flutter.bat'
  } else {
    $flutterCommand = (Get-Command flutter.bat -ErrorAction Stop).Source
  }
  $commit = (& git -C $labDirectory rev-parse HEAD).Trim()
  $zoomValue = $Zoom.ToString([Globalization.CultureInfo]::InvariantCulture)
  Push-Location -LiteralPath $labDirectory
  try {
    & $flutterCommand build windows "--$Mode" --target lib/benchmark_main.dart `
      "--dart-define=SHADOW_BENCH_WARMUP_MS=$WarmupMs" `
      "--dart-define=SHADOW_BENCH_MEASURE_MS=$MeasureMs" `
      "--dart-define=SHADOW_BENCH_SCENES=$Scenes" `
      "--dart-define=SHADOW_BENCH_INTERACTIONS=$Interactions" `
      "--dart-define=SHADOW_BENCH_ZOOM=$zoomValue" `
      "--dart-define=SHADOW_BENCH_DISTINCT=$($Distinct.IsPresent.ToString().ToLowerInvariant())" `
      "--dart-define=SHADOW_BENCH_COMMIT=$commit"
    if ($LASTEXITCODE -ne 0) { throw "Flutter build ha fallado ($LASTEXITCODE)." }
  } finally {
    Pop-Location
  }
}
if (!(Test-Path -LiteralPath $sourceExecutable)) {
  throw "No se encuentra el harness compilado: $sourceExecutable"
}

if (!$OutputDirectory) {
  $OutputDirectory = Join-Path $labDirectory 'build\shadow-evidence\benchmark-runs'
}
$campaignId = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([Guid]::NewGuid().ToString('N').Substring(0, 8))
$campaignDirectory = [IO.Path]::GetFullPath((Join-Path $OutputDirectory $campaignId))
New-Item -ItemType Directory -Path $campaignDirectory -Force | Out-Null
$isolatedRunner = Join-Path $campaignDirectory 'runner'
# Copy every DLL and asset; never move/delete the application or a previous run.
Copy-Item -LiteralPath $sourceRunner -Destination $isolatedRunner -Recurse
$isolatedExecutable = Join-Path $isolatedRunner 'vectory_effects_lab.exe'

for ($run = 1; $run -le $Runs; $run++) {
  $reportPath = Join-Path $campaignDirectory "run-$run.json"
  $arguments = @(('"--output={0}"' -f $reportPath), "--label=run-$run")
  if ($RetainedOnly) { $arguments += '--retained-only' }
  Write-Host "Benchmark $run/$Runs ($Mode) -> $reportPath"
  $process = Start-Process -FilePath $isolatedExecutable -ArgumentList $arguments `
    -WorkingDirectory $isolatedRunner -WindowStyle Hidden -PassThru
  $waitWatch = [Diagnostics.Stopwatch]::StartNew()
  $nextProgressMs = 30000
  while (!$process.WaitForExit(1000)) {
    if ($waitWatch.ElapsedMilliseconds -ge $nextProgressMs) {
      Write-Host "Benchmark $run sigue activo ($([int]$waitWatch.Elapsed.TotalSeconds) s)."
      $nextProgressMs += 30000
    }
  }
  $process.Refresh()
  if ($process.ExitCode -ne 0) {
    throw "El harness propio ha terminado con código $($process.ExitCode)."
  }
  if (!(Test-Path -LiteralPath $reportPath)) {
    throw "El harness no ha escrito el informe $reportPath"
  }
  $report = Get-Content -LiteralPath $reportPath -Raw -Encoding utf8 | ConvertFrom-Json
  if (!$report.phases -or ($report.phases | Where-Object { $_.frames -eq 0 })) {
    throw "El informe no contiene frames medidos en todas las fases: $reportPath"
  }
  $expectedModes = @($true)
  if (!$RetainedOnly) { $expectedModes += $false }
  if ($report.PSObject.Properties.Name -contains 'retention_modes') {
    $reportedModes = @($report.retention_modes)
  } elseif ($RetainedOnly) {
    throw 'El harness compilado no admite --retained-only. Recompila sin -SkipBuild.'
  } else {
    # Older comparison harnesses always ran retained and reference phases.
    $reportedModes = @($true, $false)
  }
  if ($reportedModes.Count -ne $expectedModes.Count) {
    throw "El informe no coincide con los modos de retención solicitados: $reportPath"
  }
  for ($index = 0; $index -lt $expectedModes.Count; $index++) {
    if ($reportedModes[$index] -isnot [bool] -or $reportedModes[$index] -ne $expectedModes[$index]) {
      throw "El harness no respetó los modos de retención solicitados: $reportPath"
    }
  }
  if ($report.phases | Where-Object { $_.retained -isnot [bool] -or $_.retained -notin $expectedModes }) {
    throw "El informe incluye fases de retención no solicitadas: $reportPath"
  }
}
Write-Host "Informes y ejecutable aislado: $campaignDirectory"
