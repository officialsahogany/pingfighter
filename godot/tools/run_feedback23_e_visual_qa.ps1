param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidateSet("orb", "title", "both")]
    [string]$Target = "both"
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback 23 E orb-liquid / floor-title Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null

    $targets = @()
    if ($Target -eq "both" -or $Target -eq "orb") {
        $targets += @{ Name = "orb_liquid"; Script = "res://tools/feedback23_e_orb_liquid_visual_qa.gd" }
    }
    if ($Target -eq "both" -or $Target -eq "title") {
        $targets += @{ Name = "floor_title"; Script = "res://tools/feedback23_e_floor_title_visual_qa.gd" }
    }

    $overall = 0
    foreach ($entry in $targets) {
        $logPath = Join-Path $logDir ("feedback23_e_{0}_visual_qa_{1}_{2}.log" -f $entry.Name, $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
        Write-Host "==> $($entry.Script)"
        $previous = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            $output = & $godot `
                --path $ProjectPath `
                --windowed `
                --rendering-method mobile `
                --rendering-driver vulkan `
                --resolution 1264x964 `
                --log-file $logPath `
                -s $entry.Script 2>&1
            $exitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $previous
        }
        $output | ForEach-Object { Write-Host $_ }
        $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
        if ($exitCode -ne 0) {
            Write-Host "FAILED: $($entry.Script) exit=$exitCode"
            $overall = 1
        } elseif ($seriousErrors.Count -gt 0) {
            Write-Host "FAILED: $($entry.Script) emitted $($seriousErrors.Count) serious error line(s) despite exit 0"
            $seriousErrors | Select-Object -First 10 | ForEach-Object { Write-Host "  $_" }
            $overall = 1
        } else {
            Write-Host "OK: $($entry.Script)"
        }
    }

    if ($overall -ne 0) {
        throw "Feedback 23 E visual QA reported failures"
    }
    Write-Host "feedback23_e visual QA: ok"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
