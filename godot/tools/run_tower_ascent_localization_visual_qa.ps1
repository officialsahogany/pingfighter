param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidateSet("ko", "en", "zh", "ja", "es", "pt-BR", "ru")]
    [string[]]$Locales = @("ko", "en", "zh", "ja", "es", "pt-BR", "ru")
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$previousOutputDir = $env:LOCALIZATION_QA_OUTPUT_DIR
$previousLocale = $env:LOCALIZATION_QA_LOCALE
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath `
        -OperationName "Tower localization Vulkan QA" -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $outputDir = Join-Path $ProjectPath (".godot\codex_captures\localization_{0}" -f $runToken)
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    $env:LOCALIZATION_QA_OUTPUT_DIR = $outputDir
    foreach ($locale in $Locales) {
    $env:LOCALIZATION_QA_LOCALE = $locale
    $logPath = Join-Path $outputDir ("godot_{0}.log" -f $locale)
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot --path $ProjectPath --windowed --rendering-method mobile `
            --rendering-driver vulkan --log-file $logPath `
            -s res://tools/tower_ascent_localization_visual_qa.gd 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    $output | ForEach-Object { Write-Host $_ }
    $outputText = $output | Out-String
    $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or
        -not $outputText.Contains("tower_ascent_localization_visual_qa: ok captures=3")) {
        throw "Tower localization Vulkan QA failed; evidence: $outputDir"
    }
    }
    Write-Host "Tower localization Vulkan QA passed. Evidence: $outputDir"
}
finally {
    $env:LOCALIZATION_QA_OUTPUT_DIR = $previousOutputDir
    $env:LOCALIZATION_QA_LOCALE = $previousLocale
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
