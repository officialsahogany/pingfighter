param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$EvidenceDir = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'MF-B combat Vulkan QA' -AllowDuringPlay
    . (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
    . (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    if (-not $EvidenceDir) { $EvidenceDir = Join-Path $ProjectPath ('.godot/codex_captures/mf_b_' + $token) }
    New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null
    $log = Join-Path $EvidenceDir ('vulkan_' + $token + '.log')
    Assert-MeasurementLaneFree -OperationName 'MF-B combat Vulkan launch'
    $oldErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $log -s res://tests/tower_monkey_combat_visual_probe.gd -- "--monkey-evidence-dir=$EvidenceDir" 2>&1
        $code = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $oldErrorAction }
    $output | ForEach-Object { Write-Host $_ }
    $output | Set-Content -LiteralPath (Join-Path $EvidenceDir ('output_' + $token + '.txt')) -Encoding UTF8
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains('tower_monkey_combat_visual_probe: ok')) {
        throw "MF-B Vulkan QA failed: engine_exit=$code serious=$($serious.Count) log=$log"
    }
    Write-Host "MF-B combat Vulkan QA passed: $EvidenceDir"
}
finally { Restore-GodotValidationPriority -Context $validationPriorityContext }
