param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = 'Stop'
$python = Get-Command py -ErrorAction SilentlyContinue
$pythonArgs = @('-3', '-B')
if ($null -eq $python) {
    $python = Get-Command python3 -ErrorAction SilentlyContinue
    if ($null -eq $python) { $python = Get-Command python -ErrorAction Stop }
    $pythonArgs = @('-B')
}

# Windows PowerShell 5.1 turns any native stderr line into a terminating
# NativeCommandError while ErrorActionPreference is Stop. unittest writes its
# progress dots to stderr, so the regression below aborted with a message of
# literal dots even when it exited 0. Judge these two calls by $LASTEXITCODE.
$previousPreference = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    & $python.Source @pythonArgs (Join-Path $RepoRoot 'tools/test_agent_skill_mirror.py')
    $regressionExit = $LASTEXITCODE
    & $python.Source @pythonArgs (Join-Path $RepoRoot 'tools/sync_agent_skills.py') --check `
        --source-root (Join-Path $RepoRoot '.claude/skills') `
        --mirror-root (Join-Path $RepoRoot '.agents/skills')
    $checkExit = $LASTEXITCODE
}
finally {
    $ErrorActionPreference = $previousPreference
}
if ($regressionExit -ne 0) { throw "Agent skill mirror regression failed ($regressionExit)" }
if ($checkExit -ne 0) { throw "Agent skill mirror check failed ($checkExit)" }
Write-Host 'agent skill mirror verification: ok'
