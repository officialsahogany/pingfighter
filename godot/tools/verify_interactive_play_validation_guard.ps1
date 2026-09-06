param(
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [switch]$RemoveSmokeLaunchGuard,
    [switch]$RemoveWarningLaunchGuard
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")

# These fixtures never launch Godot. Native PowerShell rejects the Godot CLI
# arguments; its captured output proves that a permitted child actually started.
$savedLaneFlag = $env:PINGFIGHTER_MEASUREMENT_LANE_FLAG
$savedLaneToken = $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN
$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) ("godot_lane_guard_{0}_{1}" -f $PID, [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixtureRoot | Out-Null
$fixtureFlag = Join-Path $fixtureRoot "LANE_BUSY.flag"
$env:PINGFIGHTER_MEASUREMENT_LANE_FLAG = $fixtureFlag
$env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN = $null
try {

function Get-InteractiveGodotProjectProcesses {
    param([string]$TargetProjectPath)
    return @([pscustomobject]@{
        ProcessId = 424242
        CommandLine = "godot --path `"$TargetProjectPath`""
    })
}

$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$blocked = $false
try {
    $null = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "interactive-play guard RED fixture"
}
catch {
    $blocked = $true
}
if (-not $blocked) {
    throw "interactive-play guard RED fixture did not fail closed without -AllowDuringPlay"
}

$context = $null
try {
    $context = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "interactive-play guard GREEN fixture" `
        -AllowDuringPlay
    if (-not [bool]$context.Demoted) {
        throw "interactive-play guard GREEN fixture did not report priority demotion"
    }
    $effectivePriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    if ($effectivePriority -ne 'BelowNormal' -and $effectivePriority -ne 'Idle') {
        throw "interactive-play guard GREEN fixture priority is $effectivePriority"
    }
}
finally {
    Restore-GodotValidationPriority -Context $context
}

$restoredPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
if ($restoredPriority -ne $originalPriority) {
    throw "interactive-play guard failed to restore priority: expected $originalPriority, got $restoredPriority"
}

$nativeShell = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
if (-not (Test-Path -LiteralPath $nativeShell -PathType Leaf)) {
    throw "Native PowerShell launch sentinel is unavailable"
}
$smokeHelper = Join-Path $PSScriptRoot "invoke_smoke_process.ps1"
if ($RemoveSmokeLaunchGuard) {
    $helperText = Get-Content -LiteralPath $smokeHelper -Raw
    $guardLine = '    Assert-MeasurementLaneFree -OperationName "Godot smoke process launch"'
    if (-not $helperText.Contains($guardLine)) { throw "Smoke reverse fixture guard not found" }
    $smokeHelper = Join-Path $fixtureRoot "invoke_smoke_process.ps1"
    Set-Content -LiteralPath $smokeHelper -Value $helperText.Replace($guardLine, '') -Encoding UTF8
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1") -Destination $fixtureRoot
}

# Exercise the actual chunk function without running the warning wrapper's
# outer suite. All paths and the native sentinel belong to this fixture.
$parseTokens = $null
$parseErrors = $null
$warningAst = [System.Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $PSScriptRoot "run_warning_scan.ps1"), [ref]$parseTokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw "Warning wrapper failed to parse" }
$chunkAst = $warningAst.Find({ param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-WarningScanChunk'
}, $true)
if ($null -eq $chunkAst) { throw "Production warning chunk function is missing" }
$chunkText = $chunkAst.Extent.Text
if ($RemoveWarningLaunchGuard) {
    $guardLine = '        Assert-MeasurementLaneFree -OperationName "Godot warning scan chunk launch"'
    if (-not $chunkText.Contains($guardLine)) { throw "Warning reverse fixture guard not found" }
    $chunkText = $chunkText.Replace($guardLine, '')
}
. ([ScriptBlock]::Create($chunkText))
$godotPath = $nativeShell
$normalizedIncludePaths = @()
$testToken = [Guid]::NewGuid().ToString('N')
foreach ($caseName in @('free', 'foreign', 'owner', 'empty')) {
    $caseRoot = Join-Path $fixtureRoot $caseName
    New-Item -ItemType Directory -Path $caseRoot | Out-Null
    $scanLogDir = $caseRoot
    if ($caseName -eq 'foreign') {
        # The initial wrapper check passed before a different owner reserved it.
        Assert-MeasurementLaneFree -OperationName "fixture initial wrapper check"
        Set-Content -LiteralPath $fixtureFlag -Value $testToken -NoNewline
    }
    if ($caseName -eq 'owner') { $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN = $testToken }
    if ($caseName -eq 'empty') { Set-Content -LiteralPath $fixtureFlag -Value '' -NoNewline }
    $stdoutPath = Join-Path $caseRoot "native.stdout.log"
    $stderrPath = Join-Path $caseRoot "native.stderr.log"
    $exitCodePath = Join-Path $caseRoot "native.exit.txt"
    $helperLog = Join-Path $caseRoot "helper.log"
    $previousNativePreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $nativeShell -NoProfile -ExecutionPolicy Bypass -File $smokeHelper `
            -GodotPath $nativeShell -ProjectPath $ProjectPath `
            -SmokeLogPath (Join-Path $caseRoot "unused_godot.log") `
            -SmokePath "res://tests/lane_guard_sentinel.gd" `
            -StdoutPath $stdoutPath -StderrPath $stderrPath -ExitCodePath $exitCodePath *> $helperLog
        $helperExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousNativePreference }
    $nativeStarted = (Test-Path -LiteralPath $stdoutPath) -and (Test-Path -LiteralPath $stderrPath)
    $helperText = [IO.File]::ReadAllText($helperLog)
    if ($caseName -in @('foreign', 'empty')) {
        # Windows PowerShell 5.1 wraps native stderr at the host width and splits the
        # message across NativeCommandError records, so compare with whitespace removed.
        # The helper persists the raw block reason beside the exit code; the redirected
        # log is fragmented by NativeCommandError records under Windows PowerShell 5.1.
        $reasonPath = $exitCodePath + '.reason.txt'
        $blockReason = if (Test-Path -LiteralPath $reasonPath) { [IO.File]::ReadAllText($reasonPath) } else { $helperText }
        $blockReasonCompact = $blockReason -replace '\s+', ''
        if ($helperExit -ne 1 -or $nativeStarted -or $blockReasonCompact -notmatch 'exclusiveperformancemeasurementlaneisbusy') {
            throw "Late smoke launch guard failed to block a newly reserved foreign lane"
        }
    } elseif (-not $nativeStarted) {
        throw "Smoke launch guard did not permit the $caseName native sentinel"
    }
    $warningBlocked = $false
    $warningResult = $null
    try { $warningResult = Invoke-WarningScanChunk -StartIndex 0 -CurrentChunkSize 1 }
    catch {
        if (($_.ToString() -replace '\s+', '') -notmatch 'exclusiveperformancemeasurementlaneisbusy') { throw }
        $warningBlocked = $true
    }
    if ($caseName -in @('foreign', 'empty')) {
        if (-not $warningBlocked) { throw "Late warning launch guard failed to block a newly reserved foreign lane" }
    } elseif ($warningBlocked -or $null -eq $warningResult.ExitCode -or @($warningResult.Output).Count -eq 0) {
        throw "Warning launch guard did not permit the $caseName native sentinel"
    }
    Write-Host "measurement-lane launch fixture $caseName`: ok"
}
Write-Host "measurement-lane launch guard verification: ok"
Write-Host "interactive-play validation guard verification: ok"
}
finally {
    [Environment]::SetEnvironmentVariable('PINGFIGHTER_MEASUREMENT_LANE_FLAG', $savedLaneFlag, 'Process')
    [Environment]::SetEnvironmentVariable('PINGFIGHTER_MEASUREMENT_LANE_TOKEN', $savedLaneToken, 'Process')
    if (Test-Path -LiteralPath $fixtureFlag) { Remove-Item -LiteralPath $fixtureFlag }
}

# The launch sentinel deliberately rejects Godot arguments. Its native exit
# status is fixture data, not the verifier's result.
exit 0
