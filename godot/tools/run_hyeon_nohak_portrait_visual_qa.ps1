param(
    [string]$GodotExe = "",
    [switch]$SourcePreview,
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Hyeon Nohak portrait Vulkan QA" -AllowDuringPlay
    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath ".godot/codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("hyeon_nohak_portrait_visual_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $qaArguments = @()
        if ($SourcePreview) { $qaArguments = @('--', '--source-preview') }
        $output = & $godot --path $ProjectPath --windowed --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/hyeon_nohak_portrait_visual_qa.gd @qaArguments 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $outputText = $output | Out-String
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $marker = if ($SourcePreview) { 'hyeon_nohak_source_preview: ok' } else { 'hyeon_nohak_portrait_visual_qa: ok' }
    if ($exitCode -ne 0 -or $serious.Count -gt 0 -or -not $outputText.Contains($marker) -or -not ($outputText -match "captures=20 production_controller_calls=[1-9][0-9]* resolutions=2 poses=6 results=2 missing_portrait=2")) {
        throw "Hyeon Nohak Vulkan QA failed; log: $logPath"
    }
    if ($SourcePreview) { Write-Host "Hyeon Nohak source preview passed; shipping imports remain unverified. Log: $logPath" }
    else { Write-Host "Hyeon Nohak portrait Vulkan QA passed. Log: $logPath" }
} finally { Restore-GodotValidationPriority -Context $validationPriorityContext }
