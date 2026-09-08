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

& $python.Source @pythonArgs (Join-Path $RepoRoot 'tools/test_agent_skill_mirror.py')
if ($LASTEXITCODE -ne 0) { throw "Agent skill mirror regression failed ($LASTEXITCODE)" }
& $python.Source @pythonArgs (Join-Path $RepoRoot 'tools/sync_agent_skills.py') --check `
    --source-root (Join-Path $RepoRoot '.claude/skills') `
    --mirror-root (Join-Path $RepoRoot '.agents/skills')
if ($LASTEXITCODE -ne 0) { throw "Agent skill mirror check failed ($LASTEXITCODE)" }
Write-Host 'agent skill mirror verification: ok'
