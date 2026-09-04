param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$callerPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') {
        throw 'FB3-B QA BelowNormal priority verification failed'
    }
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath `
        -OperationName 'FB3-B guardian egg shop Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.godot\codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ('fb3b_guardian_egg_shop_visual_qa_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --rendering-method mobile `
            --rendering-driver vulkan --log-file $logPath `
            -s res://tools/fb3b_guardian_egg_shop_visual_qa.gd 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $outputText = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or
        -not $outputText.Contains('fb3b_guardian_egg_shop_visual_qa: vulkan=ok') -or
        -not $outputText.Contains('fb3b_guardian_egg_shop_visual_qa: ok')) {
        throw "FB3-B Vulkan QA failed (exit=$exitCode); log: $logPath"
    }
    Write-Host "FB3-B guardian egg shop Vulkan visual QA passed. Log: $logPath"
}
finally {
    try { Restore-GodotValidationPriority -Context $validationPriorityContext }
    finally { [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $callerPriority }
}
