param(
  [ValidateRange(1, 100)]
  [int]$Runs = 10,

  [ValidateSet('full', 'cached_text', 'cached_text_no_effects', 'cached_text_only_no_effects', 'cached_text_atlas_no_effects', 'cached_text_atlas_active_rebuild_no_effects', 'cached_text_atlas_dirty_label_no_effects', 'cached_text_atlas_adaptive_no_effects', 'cached_text_atlas_adaptive_transition_no_effects', 'cached_text_atlas_adaptive_visible_transition_no_effects', 'cached_text_atlas_adaptive_live_transition_no_effects', 'cached_text_atlas_adaptive_live_transition_effects', 'editor_interaction_effects', 'touch_input_effects', 'cached_text_atlas_512_no_effects', 'cached_text_atlas_768_no_effects', 'raster_only_no_effects', 'no_effects', 'geometry_only')]
  [string]$Variant = 'geometry_only',

  [string]$OutputDirectory = '',

  [string]$FlutterRoot = (Split-Path (Split-Path (Get-Command flutter.bat -ErrorAction Stop).Source)),

  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$benchmarkRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repositoryRoot = Resolve-Path (Join-Path $benchmarkRoot '..\..')

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
  $OutputDirectory = Join-Path $repositoryRoot 'portfolio-local\benchmark-runs'
}
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

$flutter = Join-Path $FlutterRoot 'bin\flutter.bat'
if (-not (Test-Path $flutter)) {
  throw "Flutter no encontrado en $flutter"
}

Push-Location $benchmarkRoot
try {
  if (-not $SkipBuild) {
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
      & $flutter build windows --release
      $buildExitCode = $LASTEXITCODE
    } finally {
      $ErrorActionPreference = $previousErrorActionPreference
    }
    if ($buildExitCode -ne 0) {
      throw "flutter build fallo con codigo $buildExitCode"
    }
  }

  $executable = Join-Path $benchmarkRoot 'build\windows\x64\runner\Release\vectory_flutter_benchmark.exe'
  if (-not (Test-Path $executable)) {
    throw "Ejecutable no encontrado en $executable"
  }

  $campaignStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  for ($run = 1; $run -le $Runs; $run++) {
    $output = Join-Path $OutputDirectory (
      'flutter-v11-{0}-{1}-run-{2:d2}.txt' -f $Variant, $campaignStamp, $run
    )
    Write-Host "campaign_run=$run variant=$Variant output=$output"
    $process = Start-Process -FilePath $executable -ArgumentList @(
      '--autorun',
      "--variant=$Variant",
      "--output=$output"
    ) -PassThru -Wait

    if ($process.ExitCode -ne 0) {
      throw "benchmark fallo con codigo $($process.ExitCode) en run $run"
    }
    if (-not (Test-Path $output)) {
      throw "benchmark no genero $output"
    }
  }
} finally {
  Pop-Location
}
