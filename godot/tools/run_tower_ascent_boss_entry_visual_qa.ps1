param(
    [ValidateSet(
        "floor_02_molewang",
        "floor_02_arachne",
        "floor_03_teddy_bear",
        "floor_03_alice",
        "floor_05_danhong",
        "floor_05_mukhyeon",
        "floor_04_biyeon",
        "floor_04_ure"
    )]
    [string]$SlotId = "floor_02_molewang",
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$qaCaller = [System.Diagnostics.Process]::GetCurrentProcess()
$qaOriginalPriority = $qaCaller.PriorityClass
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Tower-ascent boss-entry Vulkan visual QA" `
        -AllowDuringPlay
    $qaCaller.PriorityClass = 'BelowNormal'
    if ($qaCaller.PriorityClass -ne 'BelowNormal') { throw 'Tower boss QA requires BelowNormal priority.' }

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/tower_ascent_boss_entry_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("tower_boss_entry_visual_qa_{0}_{1}_{2}.log" -f `
        $SlotId,
        $PID,
        [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath `
            -- `
            "--tower-boss-slot=$SlotId" 2>&1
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
    $okMarker = "tower_ascent_boss_entry_visual_qa: ok"
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($okMarker)) {
        Write-Host "Tower boss-entry visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its ok marker"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Tower-ascent boss-entry Vulkan visual QA passed: $SlotId"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    if ($qaCaller.PriorityClass -ne $qaOriginalPriority) { $qaCaller.PriorityClass = $qaOriginalPriority }
}
