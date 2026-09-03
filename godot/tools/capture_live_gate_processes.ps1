param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [Parameter(Mandatory = $true)]
    [int]$CurrentPid,
    [string]$LogPath = "",
    [ValidateRange(1, 30)]
    [int]$TimeoutSeconds = 2
)

$ErrorActionPreference = "Stop"
$projectResolved = [System.IO.Path]::GetFullPath($ProjectPath).TrimEnd('\', '/')
$repoRoot = Split-Path -Parent $projectResolved
$tip = ""
try {
    $safeRepo = $repoRoot.Replace('\', '/')
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $tipOutput = @(& git -c "safe.directory=$safeRepo" -C $repoRoot rev-parse HEAD 2>$null)
        $gitExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($gitExitCode -eq 0 -and $tipOutput.Count -gt 0) {
        $tip = ([string]$tipOutput[0]).Trim()
    }
}
catch {
    $tip = ""
}

function Get-Role {
    param([string]$CommandLine)
    $line = if ($null -eq $CommandLine) { "" } else { $CommandLine.ToLowerInvariant() }
    if ($line -match '(?:^|\s)--editor(?:\s|$)' -or $line -match '(?:^|\s)-e(?:\s|$)') { return "editor" }
    if ($line -match '(?:^|\s)--headless(?:\s|$)') {
        if ($line -match 'battle_perf_live_gate_headless_probe') { return "live_gate_headless_probe" }
        if ($line -match 'res://tests/.+_smoke\.gd') { return "smoke" }
        if ($line -match 'res://tools/') { return "headless_tool" }
        return "headless"
    }
    if ($line -match 'res://tests/.+_smoke\.gd') { return "smoke" }
    if ($line -match 'res://tools/') { return "tool" }
    return "game"
}

function Get-ProjectArgument {
    param([string]$CommandLine)
    if ([string]::IsNullOrWhiteSpace($CommandLine)) { return "" }
    $match = [regex]::Match($CommandLine, '(?i)(?:^|\s)--path(?:=|\s+)(?:"([^"]+)"|([^\s]+))')
    if (-not $match.Success) { return "" }
    $value = if ($match.Groups[1].Success) { $match.Groups[1].Value } else { $match.Groups[2].Value }
    try { return [System.IO.Path]::GetFullPath($value).TrimEnd('\', '/') } catch { return $value }
}

$cimRows = @(Get-CimInstance Win32_Process -OperationTimeoutSec $TimeoutSeconds | Where-Object {
    $_.Name -like 'Godot*.exe'
})
$rows = [System.Collections.Generic.List[object]]::new()
foreach ($cim in $cimRows) {
    $priority = "unknown"
    try {
        $priority = (Get-Process -Id ([int]$cim.ProcessId) -ErrorAction Stop).PriorityClass.ToString()
    }
    catch {
        $priority = "exited"
    }
    $rows.Add([ordered]@{
        pid = [int]$cim.ProcessId
        parent_pid = [int]$cim.ParentProcessId
        priority = $priority
        role = Get-Role -CommandLine $cim.CommandLine
        project_path = Get-ProjectArgument -CommandLine $cim.CommandLine
        current = ([int]$cim.ProcessId -eq $CurrentPid)
        session = $false
    })
}

$currentRow = $rows | Where-Object { $_.pid -eq $CurrentPid } | Select-Object -First 1
$sessionPids = [System.Collections.Generic.HashSet[int]]::new()
$editorF5 = $false
if ($null -ne $currentRow) {
    [void]$sessionPids.Add($CurrentPid)

    # A Windows Godot launch can have a console/GUI process pair. Treat the
    # complete non-editor parent/child family as one measured session so its
    # companion process is not mistaken for external contention.
    $cursor = $currentRow
    while ($null -ne $cursor) {
        $parentRow = $rows | Where-Object { $_.pid -eq $cursor.parent_pid } | Select-Object -First 1
        if ($null -eq $parentRow) { break }
        if ($parentRow.role -eq "editor") {
            $editorF5 = $true
            break
        }
        [void]$sessionPids.Add([int]$parentRow.pid)
        $cursor = $parentRow
    }

    $added = $true
    while ($added) {
        $added = $false
        foreach ($row in $rows) {
            if ($row.role -eq "editor" -or $sessionPids.Contains([int]$row.pid)) { continue }
            if ($sessionPids.Contains([int]$row.parent_pid)) {
                [void]$sessionPids.Add([int]$row.pid)
                $added = $true
            }
        }
    }
}
foreach ($row in $rows) {
    $row['session'] = $sessionPids.Contains([int]$row.pid)
}
$contention = @($rows | Where-Object {
    -not $_.session -and $_.role -ne "editor"
})

$result = [ordered]@{
    tip = $tip
    captured_at_utc = [DateTime]::UtcNow.ToString("o")
    current_pid = $CurrentPid
    current_session_pids = @($sessionPids | Sort-Object)
    editor_f5 = $editorF5
    contention_count = $contention.Count
    log_path = $LogPath
    project_path = $projectResolved
    processes = @($rows)
}
Write-Output ($result | ConvertTo-Json -Compress -Depth 6)
