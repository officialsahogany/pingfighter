param(
    [string]$GodotExe = "",
    [string]$ProjectPath = ""
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($ProjectPath)) {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
}
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath -OperationName "Pododaejang sprite Vulkan QA" -AllowDuringPlay
    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath "logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("pododaejang_sprite_qa_{0}_{1}.log" -f $PID,[DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $qaArgs = @("--path",$ProjectPath,"--windowed","--resolution","1920x1080",
        "--rendering-method","mobile","--rendering-driver","vulkan","--log-file",$logPath,
        "--quit-after","1800","-s","res://tools/stage1_pododaejang_sprite_visual_qa.gd")
    Assert-MeasurementLaneFree -OperationName "Pododaejang sprite Vulkan launch"
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot @qaArgs 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'stage1_pododaejang_sprite_visual_qa: ok') {
        throw "Pododaejang sprite Vulkan QA failed (engine exit $exitCode). Log: $logPath"
    }
    Write-Host "Pododaejang sprite Vulkan QA passed. Log: $logPath"
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
