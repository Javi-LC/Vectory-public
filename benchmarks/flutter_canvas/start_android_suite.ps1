param(
  [ValidateRange(1, 100)]
  [int]$Runs = 10,

  [string]$Variants = 'cached_text_no_effects,cached_text_atlas_no_effects',

  [string]$OutputDirectory = '',

  [string]$FlutterRoot = (Split-Path (Split-Path (Get-Command flutter.bat -ErrorAction Stop).Source)),

  [string]$AndroidSdkRoot = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { $env:ANDROID_SDK_ROOT }),

  [ValidateRange(0, 300)]
  [int]$CooldownSeconds = 5,

  [switch]$Resume,

  [switch]$Worker
)

$ErrorActionPreference = 'Stop'
$benchmarkRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repositoryRoot = (Resolve-Path (Join-Path $benchmarkRoot '..\..')).Path
$runner = Join-Path $benchmarkRoot 'run_android_campaign.ps1'
$summarizer = Join-Path $benchmarkRoot 'summarize_android_suite.ps1'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$allowedVariants = @(
  'full',
  'cached_text',
  'cached_text_no_effects',
  'cached_text_only_no_effects',
  'cached_text_atlas_no_effects',
  'cached_text_atlas_active_rebuild_no_effects',
  'cached_text_atlas_dirty_label_no_effects',
  'cached_text_atlas_adaptive_no_effects',
  'cached_text_atlas_adaptive_transition_no_effects',
  'cached_text_atlas_adaptive_visible_transition_no_effects',
  'cached_text_atlas_adaptive_live_transition_no_effects',
  'cached_text_atlas_adaptive_live_transition_effects',
  'editor_interaction_effects',
  'touch_input_effects',
  'cached_text_atlas_512_no_effects',
  'cached_text_atlas_768_no_effects',
  'raster_only_no_effects',
  'no_effects',
  'geometry_only'
)
$variantList = @(
  $Variants.Split(',') |
    ForEach-Object { $_.Trim() } |
    Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
    Select-Object -Unique
)

if ($variantList.Count -eq 0) {
  throw 'Debes indicar al menos una variante'
}
foreach ($variant in $variantList) {
  if ($variant -notin $allowedVariants) {
    throw "Variante no valida: $variant"
  }
}
if (-not (Test-Path $runner)) {
  throw "Runner Android no encontrado en $runner"
}
if (-not (Test-Path $summarizer)) {
  throw "Consolidador Android no encontrado en $summarizer"
}

if ($Resume -and [string]::IsNullOrWhiteSpace($OutputDirectory)) {
  throw 'Resume requiere OutputDirectory de una suite existente'
}
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $OutputDirectory = Join-Path $repositoryRoot (
    "portfolio-local\benchmark-runs\android-suite-$stamp"
  )
} elseif (-not [IO.Path]::IsPathRooted($OutputDirectory)) {
  $OutputDirectory = Join-Path $repositoryRoot $OutputDirectory
}
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
if ($Resume -and -not (Test-Path $OutputDirectory -PathType Container)) {
  throw "No se puede reanudar: suite no encontrada en $OutputDirectory"
}
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

$statusPath = Join-Path $OutputDirectory 'status.txt'
$metadataPath = Join-Path $OutputDirectory 'suite-metadata.txt'
$stdoutPath = Join-Path $OutputDirectory 'runner.stdout.log'
$stderrPath = Join-Path $OutputDirectory 'runner.stderr.log'
$pidPath = Join-Path $OutputDirectory 'pid.txt'

function Write-Status {
  param(
    [Parameter(Mandatory = $true)]
    [string]$State,

    [Parameter(Mandatory = $true)]
    [datetime]$StartedAt,

    [string]$Message = ''
  )

  $lines = @(
    "state=$State",
    "started_at=$($StartedAt.ToUniversalTime().ToString('o'))",
    "updated_at=$((Get-Date).ToUniversalTime().ToString('o'))",
    "pid=$PID",
    "runs_per_variant=$Runs",
    "variants=$($variantList -join ',')"
  )
  if (-not [string]::IsNullOrWhiteSpace($Message)) {
    $safeMessage = $Message -replace '[\r\n]+', ' '
    $lines += "message=$safeMessage"
  }
  [IO.File]::WriteAllText($statusPath, ($lines -join "`n") + "`n", $utf8NoBom)
}

function Get-RepositoryCommit {
  $gitEntry = Join-Path $repositoryRoot '.git'
  try {
    if (Test-Path $gitEntry -PathType Leaf) {
      $gitDirectoryValue = [IO.File]::ReadAllText($gitEntry).Trim()
      if ($gitDirectoryValue -notmatch '^gitdir:\s*(.+)$') {
        return 'unknown'
      }
      $gitDirectory = $Matches[1]
      if (-not [IO.Path]::IsPathRooted($gitDirectory)) {
        $gitDirectory = Join-Path $repositoryRoot $gitDirectory
      }
    } else {
      $gitDirectory = $gitEntry
    }

    $head = [IO.File]::ReadAllText((Join-Path $gitDirectory 'HEAD')).Trim()
    if ($head -notmatch '^ref:\s*(.+)$') {
      return $head
    }

    $reference = $Matches[1]
    $looseReference = Join-Path $gitDirectory ($reference -replace '/', '\')
    if (Test-Path $looseReference) {
      return [IO.File]::ReadAllText($looseReference).Trim()
    }

    $packedReferences = Join-Path $gitDirectory 'packed-refs'
    if (Test-Path $packedReferences) {
      $match = Get-Content $packedReferences |
        Where-Object { $_ -match "^([0-9a-f]{40}) $([regex]::Escape($reference))$" } |
        Select-Object -First 1
      if ($match -match '^([0-9a-f]{40}) ') {
        return $Matches[1]
      }
    }
  } catch {
    return 'unknown'
  }
  return 'unknown'
}

function Add-RunnerLog {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,

    [Parameter(Mandatory = $true)]
    [AllowEmptyString()]
    [string]$Text
  )

  [IO.File]::AppendAllText($Path, $Text + "`n", $utf8NoBom)
}

if (-not $Worker) {
  $requestedAt = Get-Date
  $commit = Get-RepositoryCommit
  $metadata = @(
    "requested_at=$($requestedAt.ToUniversalTime().ToString('o'))",
    "commit=$commit",
    "runs_per_variant=$Runs",
    "variants=$($variantList -join ',')",
    "cooldown_seconds=$CooldownSeconds",
    "output_directory=$OutputDirectory"
  )
  if ($Resume) {
    $resumeMetadata = @(
      '',
      "resume_requested_at=$($requestedAt.ToUniversalTime().ToString('o'))",
      "resume_commit=$commit",
      "resume_target_runs_per_variant=$Runs",
      "resume_variants=$($variantList -join ',')"
    )
    [IO.File]::AppendAllText(
      $metadataPath,
      ($resumeMetadata -join "`n") + "`n",
      $utf8NoBom
    )
  } else {
    [IO.File]::WriteAllText(
      $metadataPath,
      ($metadata -join "`n") + "`n",
      $utf8NoBom
    )
  }
  [IO.File]::WriteAllText(
    $statusPath,
    "state=starting`nrequested_at=$($requestedAt.ToUniversalTime().ToString('o'))`n",
    $utf8NoBom
  )
  if ($Resume) {
    Add-RunnerLog -Path $stdoutPath -Text ''
    Add-RunnerLog -Path $stdoutPath -Text "suite_resume_requested=$requestedAt"
    [IO.File]::WriteAllText($stderrPath, '', $utf8NoBom)
  } else {
    [IO.File]::WriteAllText($stdoutPath, '', $utf8NoBom)
    [IO.File]::WriteAllText($stderrPath, '', $utf8NoBom)
  }

  $arguments = @(
    '-NoProfile',
    '-ExecutionPolicy',
    'Bypass',
    '-File',
    ('"{0}"' -f $PSCommandPath),
    '-Worker',
    '-Runs',
    $Runs,
    '-Variants',
    ('"{0}"' -f ($variantList -join ',')),
    '-OutputDirectory',
    ('"{0}"' -f $OutputDirectory),
    '-FlutterRoot',
    ('"{0}"' -f $FlutterRoot),
    '-AndroidSdkRoot',
    ('"{0}"' -f $AndroidSdkRoot),
    '-CooldownSeconds',
    $CooldownSeconds
  )
  if ($Resume) {
    $arguments += '-Resume'
  }
  $process = Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') `
    -ArgumentList $arguments `
    -WindowStyle Hidden `
    -PassThru
  [IO.File]::WriteAllText($pidPath, "$($process.Id)`n", $utf8NoBom)

  Write-Output "suite_directory=$OutputDirectory"
  Write-Output "status_file=$statusPath"
  Write-Output "stdout_log=$stdoutPath"
  Write-Output "stderr_log=$stderrPath"
  Write-Output "pid=$($process.Id)"
  return
}

$startedAt = Get-Date
Write-Status -State 'running' -StartedAt $startedAt
try {
  foreach ($variant in $variantList) {
    $variantDirectory = Join-Path $OutputDirectory $variant
    New-Item -ItemType Directory -Force -Path $variantDirectory | Out-Null
    $existingRuns = @(
      Get-ChildItem $variantDirectory -Filter '*.txt' -File
    ).Count
    if ($existingRuns -gt $Runs) {
      throw "La variante $variant ya tiene $existingRuns informes; el objetivo es $Runs"
    }
    $remainingRuns = $Runs - $existingRuns
    if ($remainingRuns -eq 0) {
      Add-RunnerLog -Path $stdoutPath -Text "suite_variant_skipped=$variant existing=$existingRuns"
      continue
    }
    Add-RunnerLog -Path $stdoutPath -Text "suite_variant_started=$variant"
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
      & $runner `
        -Runs $remainingRuns `
        -Variant $variant `
        -OutputDirectory $variantDirectory `
        -FlutterRoot $FlutterRoot `
        -AndroidSdkRoot $AndroidSdkRoot `
        -CooldownSeconds $CooldownSeconds *>&1 |
          ForEach-Object {
            Add-RunnerLog -Path $stdoutPath -Text ($_ | Out-String).TrimEnd()
          }
    } finally {
      $ErrorActionPreference = $previousErrorActionPreference
    }
    if ($LASTEXITCODE -ne 0) {
      throw "La campaña $variant termino con codigo $LASTEXITCODE"
    }
    Add-RunnerLog -Path $stdoutPath -Text (
      "suite_variant_completed=$variant added=$remainingRuns target=$Runs"
    )
  }
  $summaryOutput = & $summarizer `
    -SuiteDirectory $OutputDirectory `
    -ExpectedRuns $Runs
  foreach ($line in $summaryOutput) {
    Add-RunnerLog -Path $stdoutPath -Text $line
  }
  Write-Status -State 'completed' -StartedAt $startedAt
  Add-RunnerLog -Path $stdoutPath -Text "suite_completed=$OutputDirectory"
} catch {
  Write-Status -State 'failed' -StartedAt $startedAt -Message $_.Exception.Message
  Add-RunnerLog -Path $stderrPath -Text ($_ | Out-String).TrimEnd()
  exit 1
}
