param(
    [string]$GodotExe = '',
    [string]$ProjectPath = '',
    [Parameter(Mandatory = $true)][string]$EvidenceRoot,
    [switch]$VerboseEngine
)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($ProjectPath)) {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
}
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$previousOutput = $env:GUARDIAN_EMBLEM_QA_OUTPUT
$previousAppData = $env:APPDATA
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Guardian emblem Vulkan catalog QA' -AllowDuringPlay
    Assert-MeasurementLaneFree -OperationName 'Guardian emblem Vulkan catalog QA launch'
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $run = Join-Path $EvidenceRoot $token
    New-Item -ItemType Directory -Force -Path $run | Out-Null
    $env:GUARDIAN_EMBLEM_QA_OUTPUT = $run
    $env:APPDATA = Join-Path $run 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $log = Join-Path $run 'godot.log'
    $stdout = Join-Path $run 'stdout.log'
    $stderr = Join-Path $run 'stderr.log'
    $arguments = @('--path', ('"{0}"' -f $ProjectPath), '--windowed', '--resolution', '1920x1080',
        '--rendering-method', 'mobile', '--rendering-driver', 'vulkan',
        '--log-file', ('"{0}"' -f $log), '-s', 'res://tools/guardian_skill_emblem_visual_qa.gd')
    if ($VerboseEngine) { $arguments = @('--verbose') + $arguments }
    $process = Start-Process -FilePath $godot -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $null = $process.Handle
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'QA child priority verification failed' }
    Write-Host "EMBLEM_QA_PID=$($process.Id) PRIORITY=BelowNormal EVIDENCE=$run"
    $process.WaitForExit()
    $code = $process.ExitCode
    $lines = @(Get-Content -LiteralPath $stdout -Encoding UTF8) + @(Get-Content -LiteralPath $stderr -Encoding UTF8)
    $lines | ForEach-Object { Write-Host $_ }
    $serious = @($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    $outputText = $lines -join "`n"
    if ($code -ne 0 -or $serious.Count -gt 0 -or $outputText.Contains('ObjectDB instances leaked') -or -not $outputText.Contains('guardian_skill_emblem_visual_qa: ok')) {
        throw "Guardian emblem Vulkan QA failed, exit=$code, serious=$($serious.Count), evidence=$run"
    }
    Write-Host "Guardian skill emblem Vulkan QA passed. EVIDENCE=$run"
}
finally {
    $env:GUARDIAN_EMBLEM_QA_OUTPUT = $previousOutput
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $context
}
