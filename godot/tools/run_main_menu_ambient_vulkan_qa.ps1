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
        -OperationName "Main-menu ambient Vulkan visual QA" `
        -AllowDuringPlay

    if (-not [bool]$validationPriorityContext.Demoted) {
        $originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
        [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
        $validationPriorityContext = [pscustomobject]@{
            Demoted = $true
            OriginalPriorityClass = $originalPriority
        }
    }
    $effectivePriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    if ($effectivePriority -ne "BelowNormal" -and $effectivePriority -ne "Idle") {
        throw "Main-menu ambient Vulkan visual QA requires BelowNormal priority; got $effectivePriority"
    }
    Write-Host "Verified validation priority: $effectivePriority"

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/main_menu_ambient_vulkan_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $logPath = Join-Path $logDir ("main_menu_ambient_vulkan_qa_{0}.log" -f $runToken)

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 1920x1080 `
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
    $outputText = $output | Out-String
    $seriousErrors = @($output | Where-Object {
        Test-GodotSeriousErrorLine -Line $_.ToString()
    })
    $okMarker = "main_menu_ambient_vulkan_qa: ok"
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($okMarker)) {
        Write-Host "Main-menu ambient Vulkan QA log preserved for triage: $logPath"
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
    Write-Host "Main-menu ambient Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
