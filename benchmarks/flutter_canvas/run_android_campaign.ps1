param(
  [ValidateRange(1, 100)]
  [int]$Runs = 10,

  [ValidateSet('full', 'cached_text', 'cached_text_no_effects', 'cached_text_only_no_effects', 'cached_text_atlas_no_effects', 'cached_text_atlas_active_rebuild_no_effects', 'cached_text_atlas_dirty_label_no_effects', 'cached_text_atlas_adaptive_no_effects', 'cached_text_atlas_adaptive_transition_no_effects', 'cached_text_atlas_adaptive_visible_transition_no_effects', 'cached_text_atlas_adaptive_live_transition_no_effects', 'cached_text_atlas_adaptive_live_transition_effects', 'editor_interaction_effects', 'touch_input_effects', 'cached_text_atlas_512_no_effects', 'cached_text_atlas_768_no_effects', 'raster_only_no_effects', 'no_effects', 'geometry_only')]
  [string]$Variant = 'geometry_only',

  [string]$OutputDirectory = '',

  [string]$FlutterRoot = (Split-Path (Split-Path (Get-Command flutter.bat -ErrorAction Stop).Source)),

  [string]$AndroidSdkRoot = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { $env:ANDROID_SDK_ROOT }),

  [ValidateRange(0, 300)]
  [int]$CooldownSeconds = 5,

  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$benchmarkRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repositoryRoot = Resolve-Path (Join-Path $benchmarkRoot '..\..')
$package = 'dev.vectory.vectory_flutter_benchmark'
$activity = "$package/.MainActivity"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-ImpellerRenderer {
  $flutterLog = (& $adb logcat -d -v raw -s 'flutter:I' '*:S' 2>$null) -join "`n"
  $rendererMatches = [regex]::Matches(
    $flutterLog,
    'Using the Impeller rendering backend \(([^)]+)\)'
  )
  if ($rendererMatches.Count -eq 0) {
    return ''
  }
  $renderer = $rendererMatches[$rendererMatches.Count - 1].Groups[1].Value
  return 'impeller_' + $renderer.ToLowerInvariant()
}

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
  $OutputDirectory = Join-Path $repositoryRoot 'portfolio-local\benchmark-runs'
}
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

$flutter = Join-Path $FlutterRoot 'bin\flutter.bat'
$adb = Join-Path $AndroidSdkRoot 'platform-tools\adb.exe'
if (-not (Test-Path $flutter)) {
  throw "Flutter no encontrado en $flutter"
}
if (-not (Test-Path $adb)) {
  throw "ADB no encontrado en $adb"
}

$deviceDeadline = (Get-Date).AddSeconds(15)
do {
  $deviceOutput = & $adb devices
  $devices = @(
    $deviceOutput |
      Select-Object -Skip 1 |
      Where-Object { $_ -match '^\S+\s+device(?:\s|$)' }
  )
  if ($devices.Count -eq 1 -or $devices.Count -gt 1) {
    break
  }
  Start-Sleep -Seconds 1
} while ((Get-Date) -lt $deviceDeadline)
if ($devices.Count -ne 1) {
  throw "Se esperaba exactamente un dispositivo ADB autorizado; encontrados: $($devices.Count)"
}

Push-Location $benchmarkRoot
try {
  if (-not $SkipBuild) {
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
      & $flutter build apk --release --target-platform android-arm64 `
        "--dart-define=VECTORY_AUTORUN=true" `
        "--dart-define=VECTORY_VARIANT=$Variant"
      $buildExitCode = $LASTEXITCODE
    } finally {
      $ErrorActionPreference = $previousErrorActionPreference
    }
    if ($buildExitCode -ne 0) {
      throw "flutter build fallo con codigo $buildExitCode"
    }
  }

  $apk = Join-Path $benchmarkRoot 'build\app\outputs\flutter-apk\app-release.apk'
  if (-not (Test-Path $apk)) {
    throw "APK no encontrado en $apk"
  }

  & $adb install -r $apk
  if ($LASTEXITCODE -ne 0) {
    throw "adb install fallo con codigo $LASTEXITCODE"
  }

  & $adb logcat -c
  $preflightStart = & $adb shell am start -S -W -n $activity
  if ($LASTEXITCODE -ne 0 -or
      ($preflightStart -join "`n") -notmatch '(?m)^Status: ok$') {
    throw 'Android no confirmo el arranque de preflight'
  }
  $rendererDeadline = (Get-Date).AddSeconds(5)
  $verifiedRenderer = ''
  do {
    Start-Sleep -Milliseconds 250
    $verifiedRenderer = Get-ImpellerRenderer
  } while ([string]::IsNullOrWhiteSpace($verifiedRenderer) -and
           (Get-Date) -lt $rendererDeadline)
  & $adb shell am force-stop $package
  if ([string]::IsNullOrWhiteSpace($verifiedRenderer)) {
    throw 'Backend de render no verificado durante el preflight'
  }

  $campaignStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  for ($run = 1; $run -le $Runs; $run++) {
    $output = Join-Path $OutputDirectory (
      'flutter-android-v11-{0}-{1}-run-{2:d2}.txt' -f $Variant, $campaignStamp, $run
    )
    Write-Host "campaign_run=$run variant=$Variant output=$output"

    & $adb logcat -c
    $startOutput = & $adb shell am start -S -W -n $activity
    if ($LASTEXITCODE -ne 0) {
      throw "No se pudo iniciar el benchmark en run $run"
    }
    if (($startOutput -join "`n") -notmatch '(?m)^Status: ok$') {
      throw "Android no confirmo el inicio del benchmark en run $run"
    }

    if ($Variant -eq 'touch_input_effects') {
      $sizeOutput = (& $adb shell wm size) -join "`n"
      if ($sizeOutput -notmatch 'Physical size:\s*(\d+)x(\d+)') {
        throw 'No se pudo obtener el tamaño físico para inyectar entrada'
      }
      $width = [int]$Matches[1]
      $height = [int]$Matches[2]
      $centerX = [int]($width * 0.5)
      $centerY = [int]($height * 0.5)
      $dragX = [int]($width * 0.66)
      $dragY = [int]($height * 0.58)
      $backgroundStartX = [int]($width * 0.31)
      $backgroundEndX = [int]($width * 0.60)
      $backgroundY = [int]($height * 0.70)
      Start-Sleep -Seconds 3
      & $adb shell input tap $centerX $centerY
      if ($LASTEXITCODE -ne 0) { throw 'Fallo al inyectar selección táctil' }
      Start-Sleep -Milliseconds 400
      & $adb shell input touchscreen swipe $centerX $centerY $dragX $dragY 1000
      if ($LASTEXITCODE -ne 0) { throw 'Fallo al inyectar arrastre táctil' }
      Start-Sleep -Milliseconds 500
      & $adb shell input touchscreen swipe `
        $backgroundStartX $backgroundY $backgroundEndX $backgroundY 1000
      if ($LASTEXITCODE -ne 0) { throw 'Fallo al inyectar paneo táctil' }
    }

    $deadline = (Get-Date).AddSeconds(40)
    $report = ''
    do {
      Start-Sleep -Seconds 1
      $report = (& $adb logcat -d -v raw -s 'VectoryBenchmark:I' '*:S' 2>$null) `
        -notmatch '^--------- beginning of'
      $report = ($report -join "`n").Trim()
    } while ($report -notmatch '(?m)^rss_mb=' -and (Get-Date) -lt $deadline)

    if ($report -notmatch '(?m)^metric_version=11$') {
      throw "Informe ausente o incompleto en run $run"
    }
    if ($report -notmatch "(?m)^variant=$([regex]::Escape($Variant))$") {
      throw "La variante del informe no coincide en run $run"
    }

    $currentRenderer = Get-ImpellerRenderer
    if (-not [string]::IsNullOrWhiteSpace($currentRenderer)) {
      $verifiedRenderer = $currentRenderer
      $rendererVerification = 'current_run_logcat'
    } else {
      $rendererVerification = 'campaign_cache'
    }
    $report = [regex]::Replace(
      $report,
      '(?m)^renderer_backend=.*$',
      "renderer_backend=$verifiedRenderer`nrenderer_verification=$rendererVerification"
    )

    $windowMatch = [regex]::Match($report, '(?m)^measurement_window_ms=([0-9.]+)$')
    if (-not $windowMatch.Success) {
      throw "Ventana de medida ausente en run $run"
    }
    $windowMs = [double]::Parse(
      $windowMatch.Groups[1].Value,
      [Globalization.CultureInfo]::InvariantCulture
    )
    if ($windowMs -lt 19500 -or $windowMs -gt 20500) {
      throw "Ventana de medida invalida ($windowMs ms) en run $run"
    }

    [IO.File]::WriteAllText($output, "$report`n", $utf8NoBom)
    if ($run -lt $Runs -and $CooldownSeconds -gt 0) {
      Start-Sleep -Seconds $CooldownSeconds
    }
  }
} finally {
  & $adb shell am force-stop $package 2>$null
  Pop-Location
}
