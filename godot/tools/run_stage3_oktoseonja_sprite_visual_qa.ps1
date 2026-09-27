param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [switch]$RevertSpriteFixture
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath -OperationName "Oktoseonja sprite Vulkan QA" -AllowDuringPlay
    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath "logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("oktoseonja_sprite_qa_{0}_{1}.log" -f $PID,[DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $qaArgs = @("--path",$ProjectPath,"--windowed","--resolution","1920x1080",
        "--rendering-method","mobile","--rendering-driver","vulkan","--log-file",$logPath,
        "--quit-after","1800","-s","res://tools/stage3_oktoseonja_sprite_visual_qa.gd")
    if ($RevertSpriteFixture) { $qaArgs += @("--", "--oktoseonja-sprite-revert-fixture") }
    Assert-MeasurementLaneFree -OperationName "Oktoseonja sprite Vulkan launch"
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot @qaArgs 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'stage3_oktoseonja_sprite_visual_qa: ok') {
        throw "Oktoseonja sprite Vulkan QA failed (engine exit $exitCode). Log: $logPath"
    }
    Write-Host "Oktoseonja sprite Vulkan QA passed. Log: $logPath"
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
