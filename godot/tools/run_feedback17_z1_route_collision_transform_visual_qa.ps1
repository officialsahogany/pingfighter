param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback17 Z1 route collision transform Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback17_z1_route_collision_transform"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback17_z1_route_collision_transform_visual_qa_{0}_{1}.log" -f `
        $PID,
        [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 2020x1246 `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s "res://tools/feedback17_z1_route_collision_transform_visual_qa.gd" `
            -- "--output-dir=$OutputDir" 2>&1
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
    $capturePath = Join-Path $OutputDir "feedback17_z1_route_collision_transform_2020x1246.png"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not (Test-Path -LiteralPath $capturePath) `
        -or -not $outputText.Contains("raw_top_left_lit=0") `
        -or -not $outputText.Contains("formula=offset+(position+shake)*scale") `
        -or -not $outputText.Contains("feedback17_z1_route_collision_transform_visual_qa: ok")
    ) {
        Write-Host "Feedback17 Z1 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "Feedback17 Z1 visual QA failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "Feedback17 Z1 visual QA emitted a Godot error despite exit code 0"
        }
        throw "Feedback17 Z1 visual QA did not emit its capture/pixel terminal seals"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback17 Z1 route collision transform Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
