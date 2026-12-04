param(
  [Parameter(Mandatory = $true)]
  [string]$SuiteDirectory,

  [ValidateRange(1, 100)]
  [int]$ExpectedRuns = 10
)

$ErrorActionPreference = 'Stop'
$invariant = [Globalization.CultureInfo]::InvariantCulture
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$SuiteDirectory = [IO.Path]::GetFullPath($SuiteDirectory)
if (-not (Test-Path $SuiteDirectory -PathType Container)) {
  throw "Suite no encontrada en $SuiteDirectory"
}

function Get-Median {
  param([double[]]$Values)

  $sorted = @($Values | Sort-Object)
  if ($sorted.Count -eq 0) {
    throw 'No hay valores para calcular la mediana'
  }
  $middle = [int][math]::Floor($sorted.Count / 2)
  if ($sorted.Count % 2 -eq 1) {
    return $sorted[$middle]
  }
  return ($sorted[$middle - 1] + $sorted[$middle]) / 2
}

function Format-Number {
  param([double]$Value)

  return $Value.ToString('0.000', $invariant)
}

function Read-Report {
  param([string]$Path)

  $values = @{}
  foreach ($line in Get-Content $Path) {
    if ($line -match '^([^=]+)=(.*)$') {
      $values[$Matches[1]] = $Matches[2]
    }
  }
  return $values
}

$medianMetrics = @(
  'total_p50_ms',
  'total_p95_ms',
  'total_p99_ms',
  'total_max_ms',
  'build_p95_ms',
  'build_p99_ms',
  'raster_p95_ms',
  'raster_p99_ms',
  'pipeline_p95_ms',
  'pipeline_p99_ms',
  'frame_interval_p50_ms',
  'frame_interval_p95_ms',
  'frame_interval_p99_ms',
  'frame_interval_max_ms',
  'rss_mb'
)
$optionalMedianMetrics = @(
  'refresh_period_ms',
  'frame_interval_max_periods',
  'touch_scale_start_events',
  'touch_scale_update_events',
  'touch_scale_end_events',
  'touch_input_events',
  'touch_input_latency_samples',
  'touch_input_latency_unmatched',
  'touch_input_to_next_raster_p50_ms',
  'touch_input_to_next_raster_p95_ms',
  'touch_input_to_next_raster_p99_ms',
  'touch_input_to_next_raster_max_ms',
  'touch_final_scale',
  'touch_final_pan_x',
  'touch_final_pan_y',
  'touch_final_selected_id',
  'touch_final_selected_delta_x',
  'touch_final_selected_delta_y',
  'atlas_cache_revision',
  'atlas_pixel_ratio',
  'atlas_page_limit_px',
  'atlas_pages',
  'atlas_max_page_width_px',
  'atlas_max_page_height_px',
  'atlas_texture_pixels',
  'atlas_texture_estimated_mb',
  'atlas_build_ms',
  'atlas_items_per_page',
  'atlas_page_rebuild_ms',
  'atlas_deferred_page_rebuild_ms',
  'atlas_quality_recommended_pixel_ratio',
  'atlas_quality_screen_pixels_per_logical_pixel',
  'atlas_quality_transition_rebuild_ms',
  'atlas_quality_transition_start_offset_ms',
  'atlas_quality_transition_end_offset_ms',
  'atlas_quality_transition_window_frames',
  'atlas_quality_transition_window_pipeline_max_ms',
  'atlas_quality_transition_window_total_max_ms',
  'atlas_quality_transition_window_frame_interval_max_ms',
  'atlas_quality_overlay_pixel_ratio',
  'atlas_quality_overlay_items',
  'atlas_quality_overlay_page_limit_px',
  'atlas_quality_overlay_pages',
  'atlas_quality_overlay_texture_estimated_mb',
  'atlas_quality_combined_texture_estimated_mb',
  'atlas_quality_live_visible_items',
  'atlas_rebuild_start_offset_ms',
  'atlas_rebuild_end_offset_ms',
  'atlas_rebuild_window_frames',
  'atlas_rebuild_window_pipeline_max_ms',
  'atlas_rebuild_window_total_max_ms',
  'atlas_rebuild_window_frame_interval_max_ms'
)
$interactionPhaseMetrics = @(
  'frames',
  'build_p95_ms',
  'raster_p95_ms',
  'pipeline_p95_ms',
  'pipeline_p99_ms',
  'pipeline_max_ms',
  'frame_interval_max_ms',
  'frame_interval_max_periods'
)
foreach ($phase in @('pan', 'zoom', 'select_transform', 'text_edit', 'settle')) {
  foreach ($metric in $interactionPhaseMetrics) {
    $optionalMedianMetrics += "interaction_phase_${phase}_${metric}"
  }
}
$sumMetrics = @(
  'frames',
  'pipeline_frames_over_8_33_ms',
  'pipeline_frames_over_16_67_ms',
  'frame_interval_samples',
  'frame_intervals_over_8_33_ms',
  'frame_intervals_over_16_67_ms'
)
$optionalSumMetrics = @(
  'pipeline_frames_over_refresh_budget',
  'frame_intervals_over_1_5_periods',
  'frame_intervals_over_2_5_periods'
)
$variantDirectories = @(
  Get-ChildItem $SuiteDirectory -Directory |
    Where-Object { (Get-ChildItem $_.FullName -Filter '*.txt' -File).Count -gt 0 } |
    Sort-Object Name
)
if ($variantDirectories.Count -eq 0) {
  throw "No hay directorios de variante con informes en $SuiteDirectory"
}

$lines = @(
  'Vectory Android benchmark suite summary',
  "generated_at=$((Get-Date).ToUniversalTime().ToString('o'))",
  "suite_directory=$SuiteDirectory",
  "expected_runs_per_variant=$ExpectedRuns",
  "variants=$($variantDirectories.Name -join ',')"
)

foreach ($directory in $variantDirectories) {
  $files = @(Get-ChildItem $directory.FullName -Filter '*.txt' -File | Sort-Object Name)
  if ($files.Count -ne $ExpectedRuns) {
    throw "La variante $($directory.Name) tiene $($files.Count) informes; se esperaban $ExpectedRuns"
  }
  $reports = @($files | ForEach-Object { Read-Report $_.FullName })
  $reportedVariants = @($reports | ForEach-Object { $_['variant'] } | Select-Object -Unique)
  if ($reportedVariants.Count -ne 1 -or $reportedVariants[0] -ne $directory.Name) {
    throw "Los informes no coinciden con el directorio $($directory.Name)"
  }
  $versions = @($reports | ForEach-Object { $_['metric_version'] } | Select-Object -Unique)
  $renderers = @($reports | ForEach-Object { $_['renderer_backend'] } | Select-Object -Unique)

  $lines += ''
  $lines += "[variant $($directory.Name)]"
  $lines += "reports=$($files.Count)"
  $lines += "metric_versions=$($versions -join ',')"
  $lines += "renderer_backends=$($renderers -join ',')"

  $metricsForVariant = [Collections.Generic.List[string]]::new()
  $metricsForVariant.AddRange([string[]]$medianMetrics)
  foreach ($metric in $optionalMedianMetrics) {
    $presentCount = @(
      $reports | Where-Object { $_.ContainsKey($metric) }
    ).Count
    if ($presentCount -eq 0) {
      continue
    }
    if ($presentCount -ne $reports.Count) {
      throw "$metric solo aparece en $presentCount informes de $($directory.Name)"
    }
    $metricsForVariant.Add($metric)
  }

  foreach ($metric in $metricsForVariant) {
    $values = @(
      $reports | ForEach-Object {
        if (-not $_.ContainsKey($metric)) {
          throw "Falta $metric en un informe de $($directory.Name)"
        }
        [double]::Parse($_[$metric], $invariant)
      }
    )
    $sorted = @($values | Sort-Object)
    $mean = ($values | Measure-Object -Average).Average
    $lines += "${metric}_median=$(Format-Number (Get-Median $values))"
    $lines += "${metric}_min=$(Format-Number $sorted[0])"
    $lines += "${metric}_max=$(Format-Number $sorted[-1])"
    $lines += "${metric}_mean=$(Format-Number $mean)"
  }

  $sumMetricsForVariant = [Collections.Generic.List[string]]::new()
  $sumMetricsForVariant.AddRange([string[]]$sumMetrics)
  foreach ($metric in $optionalSumMetrics) {
    $presentCount = @(
      $reports | Where-Object { $_.ContainsKey($metric) }
    ).Count
    if ($presentCount -eq 0) {
      continue
    }
    if ($presentCount -ne $reports.Count) {
      throw "$metric solo aparece en $presentCount informes de $($directory.Name)"
    }
    $sumMetricsForVariant.Add($metric)
  }

  foreach ($metric in $sumMetricsForVariant) {
    $sum = 0L
    foreach ($report in $reports) {
      if (-not $report.ContainsKey($metric)) {
        throw "Falta $metric en un informe de $($directory.Name)"
      }
      $sum += [long]::Parse($report[$metric], $invariant)
    }
    $lines += "${metric}_sum=$sum"
  }
}

$summaryPath = Join-Path $SuiteDirectory 'summary.txt'
[IO.File]::WriteAllText($summaryPath, ($lines -join "`n") + "`n", $utf8NoBom)
Write-Output "summary_file=$summaryPath"
