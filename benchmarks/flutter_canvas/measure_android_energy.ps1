param(
  [ValidateRange(30, 1800)]
  [int]$PhaseSeconds = 120,

  [ValidateRange(1, 60)]
  [int]$SampleIntervalSeconds = 5,

  [string]$DeviceSerial = '',

  [string]$OutputDirectory = '',

  [string]$FlutterRoot = (Split-Path (Split-Path (Get-Command flutter.bat -ErrorAction Stop).Source)),

  [string]$AndroidSdkRoot = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { $env:ANDROID_SDK_ROOT }),

  [switch]$Worker
)

$ErrorActionPreference = 'Stop'
$benchmarkRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repositoryRoot = (Resolve-Path (Join-Path $benchmarkRoot '..\..')).Path
$flutter = Join-Path $FlutterRoot 'bin\flutter.bat'
$adb = Join-Path $AndroidSdkRoot 'platform-tools\adb.exe'
$package = 'dev.vectory.vectory_flutter_benchmark'
$activity = "$package/.MainActivity"
$variant = 'editor_interaction_effects'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$invariant = [Globalization.CultureInfo]::InvariantCulture

if (-not (Test-Path $flutter)) { throw "Flutter no encontrado en $flutter" }
if (-not (Test-Path $adb)) { throw "ADB no encontrado en $adb" }

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $OutputDirectory = Join-Path $repositoryRoot (
    "portfolio-local\benchmark-runs\android-energy-$stamp"
  )
} elseif (-not [IO.Path]::IsPathRooted($OutputDirectory)) {
  $OutputDirectory = Join-Path $repositoryRoot $OutputDirectory
}
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

$statusPath = Join-Path $OutputDirectory 'status.txt'
$stdoutPath = Join-Path $OutputDirectory 'runner.stdout.log'
$stderrPath = Join-Path $OutputDirectory 'runner.stderr.log'
$samplesPath = Join-Path $OutputDirectory 'samples.csv'
$summaryPath = Join-Path $OutputDirectory 'summary.txt'
$pidPath = Join-Path $OutputDirectory 'pid.txt'

if (-not $Worker) {
  [IO.File]::WriteAllText($stdoutPath, '', $utf8NoBom)
  [IO.File]::WriteAllText($stderrPath, '', $utf8NoBom)
  [IO.File]::WriteAllText($statusPath, "state=starting`n", $utf8NoBom)
  $arguments = @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath),
    '-Worker', '-PhaseSeconds', $PhaseSeconds,
    '-SampleIntervalSeconds', $SampleIntervalSeconds,
    '-OutputDirectory', ('"{0}"' -f $OutputDirectory),
    '-FlutterRoot', ('"{0}"' -f $FlutterRoot),
    '-AndroidSdkRoot', ('"{0}"' -f $AndroidSdkRoot)
  )
  if (-not [string]::IsNullOrWhiteSpace($DeviceSerial)) {
    $arguments += @('-DeviceSerial', ('"{0}"' -f $DeviceSerial))
  }
  $process = Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') `
    -ArgumentList $arguments `
    -RedirectStandardOutput $stdoutPath `
    -RedirectStandardError $stderrPath `
    -WindowStyle Hidden `
    -PassThru
  [IO.File]::WriteAllText($pidPath, "$($process.Id)`n", $utf8NoBom)
  Write-Output "energy_directory=$OutputDirectory"
  Write-Output "status_file=$statusPath"
  Write-Output "samples_file=$samplesPath"
  Write-Output "summary_file=$summaryPath"
  Write-Output "pid=$($process.Id)"
  exit 0
}

function Write-Status {
  param([string]$State, [string]$Message = '')
  $lines = @(
    "state=$State",
    "updated_at=$((Get-Date).ToUniversalTime().ToString('o'))",
    "pid=$PID",
    "phase_seconds=$PhaseSeconds",
    "sample_interval_seconds=$SampleIntervalSeconds",
    "device_serial=$DeviceSerial"
  )
  if (-not [string]::IsNullOrWhiteSpace($Message)) {
    $lines += "message=$($Message -replace '[\r\n]+', ' ')"
  }
  [IO.File]::WriteAllText($statusPath, ($lines -join "`n") + "`n", $utf8NoBom)
}

function Invoke-Adb {
  param([string[]]$Arguments)
  $output = & $adb -s $DeviceSerial @Arguments
  if ($LASTEXITCODE -ne 0) {
    throw "ADB fallo: $($Arguments -join ' ')"
  }
  return $output
}

function Get-BatterySample {
  param([string]$Phase, [double]$ElapsedSeconds)
  $text = (Invoke-Adb -Arguments @('shell', 'dumpsys', 'battery')) -join "`n"
  function Read-Value([string]$Name) {
    if ($text -notmatch "(?m)^\s*$([regex]::Escape($Name)):\s*(\S+)") {
      throw "Falta $Name en dumpsys battery"
    }
    return $Matches[1]
  }
  return [pscustomobject]@{
    captured_at = (Get-Date).ToUniversalTime().ToString('o')
    phase = $Phase
    elapsed_s = $ElapsedSeconds.ToString('0.000', $invariant)
    charge_uah = [long](Read-Value 'Charge counter')
    level_pct = [int](Read-Value 'level')
    voltage_mv = [int](Read-Value 'voltage')
    temperature_decic = [int](Read-Value 'temperature')
    ac_powered = Read-Value 'AC powered'
    usb_powered = Read-Value 'USB powered'
    status = [int](Read-Value 'status')
  }
}

$allSamples = [Collections.Generic.List[object]]::new()

function Measure-Phase {
  param([string]$Name, [bool]$RunsWorkload)
  Write-Status -State 'running' -Message "phase=$Name"
  if ($RunsWorkload) {
    Invoke-Adb -Arguments @('shell', 'am', 'force-stop', $package) | Out-Null
  } else {
    Invoke-Adb -Arguments @('shell', 'am', 'force-stop', $package) | Out-Null
    Invoke-Adb -Arguments @(
      'shell', 'am', 'start', '-a', 'android.intent.action.MAIN',
      '-c', 'android.intent.category.HOME'
    ) | Out-Null
  }
  $watch = [Diagnostics.Stopwatch]::StartNew()
  $nextLaunchSeconds = 0.0
  while ($watch.Elapsed.TotalSeconds -lt $PhaseSeconds) {
    if ($RunsWorkload -and $watch.Elapsed.TotalSeconds -ge $nextLaunchSeconds) {
      Invoke-Adb -Arguments @(
        'shell', 'am', 'start', '-S', '-n', $activity
      ) | Out-Null
      $nextLaunchSeconds += 24.0
    }
    $sample = Get-BatterySample -Phase $Name `
      -ElapsedSeconds $watch.Elapsed.TotalSeconds
    if ($sample.ac_powered -ne 'false' -or $sample.usb_powered -ne 'false') {
      throw "El dispositivo empezó a cargar durante $Name"
    }
    $allSamples.Add($sample)
    $sample | Export-Csv -Path $samplesPath -NoTypeInformation `
      -Encoding utf8 -Append
    Start-Sleep -Seconds $SampleIntervalSeconds
  }
  $watch.Stop()
}

function Get-PhaseSummary {
  param([string]$Name)
  $samples = @($allSamples | Where-Object { $_.phase -eq $Name })
  if ($samples.Count -lt 2) { throw "Muestras insuficientes para $Name" }
  $first = $samples[0]
  $last = $samples[-1]
  $durationSeconds = [double]$last.elapsed_s - [double]$first.elapsed_s
  $consumedUah = [long]$first.charge_uah - [long]$last.charge_uah
  $chargeUpdates = 0
  for ($index = 1; $index -lt $samples.Count; $index++) {
    if ([long]$samples[$index].charge_uah -ne [long]$samples[$index - 1].charge_uah) {
      $chargeUpdates++
    }
  }
  $meanVoltageMv = ($samples.voltage_mv | Measure-Object -Average).Average
  $energyMwh = ($consumedUah / 1000.0) * ($meanVoltageMv / 1000.0)
  $powerMw = if ($durationSeconds -gt 0) {
    $energyMwh / ($durationSeconds / 3600.0)
  } else { 0 }
  return [pscustomobject]@{
    name = $Name
    samples = $samples.Count
    duration_s = $durationSeconds
    start_charge_uah = [long]$first.charge_uah
    end_charge_uah = [long]$last.charge_uah
    consumed_uah = $consumedUah
    charge_updates = $chargeUpdates
    mean_voltage_mv = $meanVoltageMv
    estimated_energy_mwh = $energyMwh
    estimated_power_mw = $powerMw
    start_temperature_c = [int]$first.temperature_decic / 10.0
    end_temperature_c = [int]$last.temperature_decic / 10.0
  }
}

$originalTimeout = $null
$originalBrightnessMode = $null
$originalBrightness = $null

try {
  if ([string]::IsNullOrWhiteSpace($DeviceSerial)) {
    $devices = @(
      & $adb devices |
        Select-Object -Skip 1 |
        Where-Object { $_ -match '^(\S+)\s+device(?:\s|$)' } |
        ForEach-Object { ($_ -split '\s+')[0] }
    )
    if ($devices.Count -ne 1) {
      throw "Se esperaba un dispositivo ADB; encontrados: $($devices.Count)"
    }
    $DeviceSerial = $devices[0]
  }
  Write-Status -State 'building'
  Push-Location $benchmarkRoot
  try {
    & $flutter build apk --release --target-platform android-arm64 `
      '--dart-define=VECTORY_AUTORUN=true' `
      "--dart-define=VECTORY_VARIANT=$variant"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter build fallo' }
  } finally {
    Pop-Location
  }
  $apk = Join-Path $benchmarkRoot 'build\app\outputs\flutter-apk\app-release.apk'
  Invoke-Adb -Arguments @('install', '-r', $apk) | Out-Null

  $originalTimeout = (
    Invoke-Adb -Arguments @('shell', 'settings', 'get', 'system', 'screen_off_timeout')
  ) -join ''
  $originalBrightnessMode = (
    Invoke-Adb -Arguments @('shell', 'settings', 'get', 'system', 'screen_brightness_mode')
  ) -join ''
  $originalBrightness = (
    Invoke-Adb -Arguments @('shell', 'settings', 'get', 'system', 'screen_brightness')
  ) -join ''
  Invoke-Adb -Arguments @('shell', 'settings', 'put', 'system', 'screen_off_timeout', '600000') | Out-Null
  Invoke-Adb -Arguments @('shell', 'settings', 'put', 'system', 'screen_brightness_mode', '0') | Out-Null
  Invoke-Adb -Arguments @('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP') | Out-Null
  Start-Sleep -Seconds 30

  if (Test-Path $samplesPath) { Remove-Item -LiteralPath $samplesPath -Force }
  Measure-Phase -Name 'baseline_before' -RunsWorkload $false
  Measure-Phase -Name 'workload' -RunsWorkload $true
  Measure-Phase -Name 'baseline_after' -RunsWorkload $false

  $before = Get-PhaseSummary 'baseline_before'
  $workload = Get-PhaseSummary 'workload'
  $after = Get-PhaseSummary 'baseline_after'
  $baselinePower = ($before.estimated_power_mw + $after.estimated_power_mw) / 2
  $incrementalPower = $workload.estimated_power_mw - $baselinePower
  $counterResolvedEveryPhase = @(
    @($before, $workload, $after) |
      Where-Object { $_.charge_updates -gt 0 }
  )
  $measurementValid = $counterResolvedEveryPhase.Count -eq 3
  $lines = @(
    'Vectory Android energy proxy',
    "captured_at=$((Get-Date).ToUniversalTime().ToString('o'))",
    "device_serial=$DeviceSerial",
    "variant=$variant",
    "phase_seconds=$PhaseSeconds",
    "sample_interval_seconds=$SampleIntervalSeconds",
    "result=$(if ($measurementValid) { 'measured' } else { 'inconclusive' })"
  )
  foreach ($phase in @($before, $workload, $after)) {
    $prefix = $phase.name
    $lines += "${prefix}_samples=$($phase.samples)"
    $lines += "${prefix}_duration_s=$($phase.duration_s.ToString('0.000', $invariant))"
    $lines += "${prefix}_consumed_uah=$($phase.consumed_uah)"
    $lines += "${prefix}_charge_updates=$($phase.charge_updates)"
    $lines += "${prefix}_estimated_energy_mwh=$($phase.estimated_energy_mwh.ToString('0.000', $invariant))"
    $lines += "${prefix}_estimated_power_mw=$($phase.estimated_power_mw.ToString('0.000', $invariant))"
    $lines += "${prefix}_temperature_c=$($phase.start_temperature_c.ToString('0.0', $invariant))->$($phase.end_temperature_c.ToString('0.0', $invariant))"
  }
  if ($measurementValid) {
    $lines += "baseline_mean_power_mw=$($baselinePower.ToString('0.000', $invariant))"
    $lines += "workload_incremental_power_mw=$($incrementalPower.ToString('0.000', $invariant))"
  } else {
    $lines += 'workload_incremental_power_mw=not_reported'
    $lines += 'inconclusive_reason=charge_counter_did_not_update_in_every_phase'
  }
  $lines += 'method=charge_counter_aba_proxy'
  $lines += 'limitation=system_level_short_window_not_component_energy'
  [IO.File]::WriteAllText($summaryPath, ($lines -join "`n") + "`n", $utf8NoBom)
  Write-Status -State 'completed'
} catch {
  Write-Status -State 'failed' -Message $_.Exception.Message
  throw
} finally {
  try { Invoke-Adb -Arguments @('shell', 'am', 'force-stop', $package) | Out-Null } catch {}
  if ($null -ne $originalTimeout) {
    try { Invoke-Adb -Arguments @('shell', 'settings', 'put', 'system', 'screen_off_timeout', $originalTimeout) | Out-Null } catch {}
  }
  if ($null -ne $originalBrightnessMode) {
    try { Invoke-Adb -Arguments @('shell', 'settings', 'put', 'system', 'screen_brightness_mode', $originalBrightnessMode) | Out-Null } catch {}
  }
  if ($null -ne $originalBrightness) {
    try { Invoke-Adb -Arguments @('shell', 'settings', 'put', 'system', 'screen_brightness', $originalBrightness) | Out-Null } catch {}
  }
}
