param(
  [double[]]$Scales = @(0.75, 1.25, 2.0),

  [double[]]$AtlasPixelRatios = @(1.5, 3.0, 6.0),

  [string]$OutputDirectory = '',

  [string]$FlutterRoot = (Split-Path (Split-Path (Get-Command flutter.bat -ErrorAction Stop).Source)),

  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$benchmarkRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repositoryRoot = Resolve-Path (Join-Path $benchmarkRoot '..\..')
$windowsToolPaths = @(
  (Join-Path $env:SystemRoot 'System32'),
  $env:SystemRoot,
  (Join-Path $env:SystemRoot 'System32\Wbem'),
  'C:\Program Files\Git\cmd'
) | Where-Object { Test-Path $_ }
$env:Path = ($windowsToolPaths + $env:Path) -join ';'
$env:PATHEXT = '.COM;.EXE;.BAT;.CMD;.VBS;.VBE;.JS;.JSE;.WSF;.WSH;.MSC;.CPL'

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $OutputDirectory = Join-Path $repositoryRoot "portfolio-local\atlas-quality-$stamp"
}
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

$flutter = Join-Path $FlutterRoot 'bin\flutter.bat'
if (-not (Test-Path $flutter)) {
  throw "Flutter no encontrado en $flutter"
}

Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class VectoryWindowCapture {
  [StructLayout(LayoutKind.Sequential)]
  public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

  [DllImport("user32.dll")]
  public static extern bool GetWindowRect(IntPtr handle, out RECT rect);
}
'@

Push-Location $benchmarkRoot
try {
  if (-not $SkipBuild) {
    $build = Start-Process -FilePath $flutter -ArgumentList @(
      'build',
      'windows',
      '--release'
    ) -NoNewWindow -PassThru -Wait
    if ($build.ExitCode -ne 0) {
      throw "flutter build fallo con codigo $($build.ExitCode)"
    }
  }

  $executable = Join-Path $benchmarkRoot 'build\windows\x64\runner\Release\vectory_flutter_benchmark.exe'
  if (-not (Test-Path $executable)) {
    throw "Ejecutable no encontrado en $executable"
  }

  $commit = (git rev-parse HEAD).Trim()
  git -c core.autocrlf=false diff --ignore-space-at-eol --quiet --
  $workingTreeDirty = $LASTEXITCODE -ne 0
  git -c core.autocrlf=false diff --cached --quiet --
  $workingTreeDirty = $workingTreeDirty -or $LASTEXITCODE -ne 0
  $workingTreeDirty = $workingTreeDirty -or
    ((git ls-files --others --exclude-standard).Count -gt 0)
  $scaleValues = $Scales | ForEach-Object {
    $_.ToString([Globalization.CultureInfo]::InvariantCulture)
  }
  $ratioValues = $AtlasPixelRatios | ForEach-Object {
    $_.ToString([Globalization.CultureInfo]::InvariantCulture)
  }
  $metadata = @(
    'Vectory atlas quality captures',
    "captured_at=$((Get-Date).ToUniversalTime().ToString('o'))",
    "commit=$commit",
    "working_tree_dirty=$($workingTreeDirty.ToString().ToLowerInvariant())",
    "scales=$($scaleValues -join ',')",
    "atlas_pixel_ratios=$($ratioValues -join ',')"
  )
  Set-Content -Path (Join-Path $OutputDirectory 'metadata.txt') -Value $metadata

  foreach ($scale in $Scales) {
    foreach ($ratio in $AtlasPixelRatios) {
      if ($ratio -notin @(1.5, 3.0, 6.0)) {
        throw "AtlasPixelRatios solo admite 1.5, 3.0 o 6.0: $ratio"
      }
      if ($scale -lt 0.25 -or $scale -gt 2.5) {
        throw "Scales debe estar entre 0.25 y 2.5: $scale"
      }

      $process = Start-Process -FilePath $executable -ArgumentList @(
        '--variant=cached_text_atlas_adaptive_no_effects',
        "--preview-scale=$($scale.ToString([Globalization.CultureInfo]::InvariantCulture))",
        "--atlas-pixel-ratio=$($ratio.ToString([Globalization.CultureInfo]::InvariantCulture))"
      ) -PassThru

      try {
        $deadline = (Get-Date).AddSeconds(10)
        while ($process.MainWindowHandle -eq [IntPtr]::Zero -and (Get-Date) -lt $deadline) {
          Start-Sleep -Milliseconds 100
          $process.Refresh()
        }
        if ($process.MainWindowHandle -eq [IntPtr]::Zero) {
          throw 'La ventana del benchmark no aparecio en 10 segundos'
        }
        Start-Sleep -Seconds 2
        $process.Refresh()

        $rect = New-Object VectoryWindowCapture+RECT
        if (-not [VectoryWindowCapture]::GetWindowRect($process.MainWindowHandle, [ref]$rect)) {
          throw 'No se pudo obtener el rectangulo de la ventana'
        }
        $width = $rect.Right - $rect.Left
        $height = $rect.Bottom - $rect.Top
        $bitmap = New-Object System.Drawing.Bitmap $width, $height
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        try {
          $graphics.CopyFromScreen($rect.Left, $rect.Top, 0, 0, $bitmap.Size)
          $scaleName = $scale.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture).Replace('.', '_')
          $ratioName = $ratio.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture).Replace('.', '_')
          $path = Join-Path $OutputDirectory "atlas-${ratioName}x-zoom-${scaleName}x.png"
          $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
          Write-Host "capture=$path"
        } finally {
          $graphics.Dispose()
          $bitmap.Dispose()
        }
      } finally {
        if (-not $process.HasExited) {
          $null = $process.CloseMainWindow()
          if (-not $process.WaitForExit(3000)) {
            $process.Kill()
            $process.WaitForExit()
          }
        }
      }
    }
  }

  Write-Host "capture_directory=$OutputDirectory"
} finally {
  Pop-Location
}
