param([string]$GodotExe = '')

$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$context = $null
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $projectPath -OperationName 'Sustained timer historical baseline' -AllowDuringPlay
    $runToken = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $projectPath ".godot\fb23_d1_baseline\run_$runToken"
    $pythonLauncher = Get-Command py -ErrorAction SilentlyContinue
    $pythonArguments = @()
    if ($null -ne $pythonLauncher) {
        $pythonArguments += '-3'
    }
    else {
        $pythonLauncher = Get-Command python -ErrorAction Stop
    }
    $pythonArguments += @((Join-Path $PSScriptRoot 'prepare_sustained_timer_gauge_baseline.py'), '--output-dir', $outputDir)
    & $pythonLauncher.Source @pythonArguments
    if ($LASTEXITCODE -ne 0) { throw 'Historical baseline fixture preparation failed.' }
    $receipt = Get-Content -LiteralPath (Join-Path $outputDir 'provenance.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($receipt.base -ne '2757034e80cc5c9296e5ce6077e86a85d33093e3') {
        throw 'Historical baseline fixture selected an unexpected revision.'
    }
    foreach ($key in @('active', 'recovery')) {
        $hash = (Get-FileHash -LiteralPath (Join-Path $outputDir "$key.gd") -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($hash -ne $receipt.files.$key.probe_sha256) { throw "Historical $key fixture hash mismatch." }
    }
    $probePath = Join-Path $outputDir 'sustained_timer_gauge_baseline_probe.gd'
    if ((Get-FileHash -LiteralPath $probePath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $receipt.probe.sha256) {
        throw 'Historical baseline probe hash mismatch.'
    }
    & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -GodotExe $GodotExe -ProjectPath $projectPath -Tests @($receipt.probe.res_path)
    Write-Host "SUSTAINED_BASELINE_WRAPPER_OK base=$($receipt.base) receipt=$outputDir\provenance.json"
}
finally {
    Restore-GodotValidationPriority -Context $context
}
