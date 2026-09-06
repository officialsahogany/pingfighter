param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = "",
    [switch]$LiveDegenerateInput
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Pillar liquid fast-LOD Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/pillar_liquid_fast_lod_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("pillar_liquid_fast_lod_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\pillar_liquid_fast_lod"
    }

    $previousErrorActionPreference = $ErrorActionPreference
    $qaArguments = @("--output-dir=$OutputDir")
    if ($LiveDegenerateInput) { $qaArguments += '--live-degenerate-input' }
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 2020x1246 `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath `
            -- `
            @qaArguments 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    $output | ForEach-Object { Write-Host $_ }
    $outputText = ($output | Out-String)
    $seriousErrors = @($output | Where-Object {
        Test-GodotSeriousErrorLine -Line $_.ToString()
    })
    $lowCapture = Join-Path $OutputDir "pillar_liquid_low_fill_008_2020x1246.png"
    $normalCapture = Join-Path $OutputDir "pillar_liquid_normal_fill_055_2020x1246.png"
    if ($LiveDegenerateInput -and (
        $outputText -notmatch 'live_degenerate_surface_pixels=[1-9][0-9]*' -or
        -not (Test-Path -LiteralPath (Join-Path $OutputDir 'pillar_liquid_live_degenerate_surface.png'))
    )) { throw 'Captured production liquid input did not retain a visible fallback' }
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("production_paths=dash_token_fill,gauge_orb_fill lod=0.58 captures=2") `
        -or -not $outputText.Contains("pillar_liquid_fast_lod_visual_qa: ok") `
        -or -not (Test-Path -LiteralPath $lowCapture -PathType Leaf) `
        -or -not (Test-Path -LiteralPath $normalCapture -PathType Leaf)
    ) {
        Write-Host "Pillar liquid visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its terminal markers or both captures"
    }

    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Pillar liquid fast-LOD Vulkan visual QA passed: $OutputDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
