param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputRoot = "D:/tmp/feedback24_f_visual"
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Feedback24 F character select Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runDir = Join-Path $OutputRoot ("{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    New-Item -ItemType Directory -Force -Path $runDir | Out-Null
    $log = Join-Path $runDir 'godot.log'
    Assert-MeasurementLaneFree -OperationName 'Feedback24 F Vulkan launch'
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --rendering-method forward_plus --rendering-driver vulkan --log-file $log -s res://tools/feedback24_f_character_select_visual_qa.gd -- "--output=$runDir" 2>&1
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorAction }
    $output | ForEach-Object { Write-Host $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    Write-Host "Feedback24 F evidence: $runDir"
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains('feedback24_f_character_select_visual_qa: PASS')) {
        throw "Feedback24 F Vulkan QA failed: exit=$code serious=$($serious.Count)"
    }
    Write-Host 'Feedback24 F Vulkan QA passed.'
} finally { Restore-GodotValidationPriority -Context $priorityContext }
