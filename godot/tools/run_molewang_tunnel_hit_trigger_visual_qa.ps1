param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Molewang tunnel hit-trigger Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/molewang_tunnel_hit_trigger_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "molewang_tunnel_hit_trigger_visual_qa_{0}_{1}.log" -f `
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
            -s $qaPath 2>&1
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
    $captureDir = Join-Path $ProjectPath ".godot\codex_captures\molewang_tunnel_auto_trigger_20260914"
    $readyCapture = Join-Path $captureDir "01_pre_start_frame_card_charging.png"
    $castingCapture = Join-Path $captureDir "02_auto_start_frame_tunnel_dig_mound.png"
    $requiredMarkers = @(
        "[MolewangTunnelHitTriggerVisualQA] renderer=mobile",
        "captures=2",
        "pre_start_frame=card_charging trigger=instant boss_hit=none",
        "auto_start_frame=casting phase=dig mound=true owner=update",
        "molewang_tunnel_hit_trigger_visual_qa: ok"
    )
    $missingMarker = $requiredMarkers | Where-Object { -not $outputText.Contains($_) } | Select-Object -First 1
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $null -ne $missingMarker `
        -or -not (Test-Path -LiteralPath $readyCapture -PathType Leaf) `
        -or -not (Test-Path -LiteralPath $castingCapture -PathType Leaf)
    ) {
        Write-Host "Molewang tunnel hit-trigger visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if ($null -ne $missingMarker) { throw "$qaPath did not emit required marker: $missingMarker" }
        throw "$qaPath did not save both required captures"
    }
    Write-Host "Molewang tunnel hit-trigger Vulkan visual QA passed. Evidence: $captureDir"
    Write-Host "Molewang tunnel hit-trigger visual QA log: $logPath"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
