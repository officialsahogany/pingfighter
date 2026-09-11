param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidatePattern('^\d{3,5}x\d{3,5}$')]
    [string]$Resolution = "760x750",
    [string]$BaselineRef = "20470955303b1d24d7de830cbd5b85e140687366",
    [switch]$Rev1,
    [string]$OutputPath = "",
    [switch]$VerboseEngine
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$previousRev1 = $env:EMBER_CHROME_REV1_QA
$previousOutput = $env:EMBER_HUD_QA_OUTPUT
try {
    if ($Rev1) { $env:EMBER_CHROME_REV1_QA = '1' }
    if ($OutputPath) { $env:EMBER_HUD_QA_OUTPUT = [IO.Path]::GetFullPath($OutputPath) }
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Ember top mini row Vulkan visual QA" `
        -AllowDuringPlay

    if (Test-Path -LiteralPath "D:\tmp\stutter_audit_0902\LANE_BUSY.flag") { throw "Measurement lane is busy" }
    $originalQaPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "QA priority demotion failed" }
    Write-Host "QA_PRIORITY=BelowNormal"
    & py -3 (Join-Path $PSScriptRoot 'prepare_ember_top_bar_cache.py') --baseline-ref $BaselineRef
    if ($LASTEXITCODE -ne 0) { throw 'Pre-B reference preparation failed' }

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tests/ember_top_mini_row_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("ember_top_mini_row_visual_qa_{0}_{1}.log" -f `
        $PID,
        [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $verboseArguments = @()
        if ($VerboseEngine) { $verboseArguments = @('--verbose') }
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution $Resolution `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath @verboseArguments 2>&1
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
    $okMarker = "ember_top_mini_row_visual_qa: ok"
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($okMarker)) {
        Write-Host "Ember top mini row visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its ok marker"
    }
    if ($outputText -match 'ObjectDB instances leaked') { throw "QA teardown leaked objects; log=$logPath" }
    Write-Host "QA_ENGINE_EXIT=$exitCode log=$logPath"
    Write-Host "Ember top mini row Vulkan visual QA passed ($Resolution)."
}
finally {
    $env:EMBER_CHROME_REV1_QA = $previousRev1
    $env:EMBER_HUD_QA_OUTPUT = $previousOutput
    if ($null -ne $originalQaPriority) { [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalQaPriority }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
