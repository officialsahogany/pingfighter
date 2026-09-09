# Task-scoped counterpart of the existing FB23 validation priority monitor.
# Only descendants of this validation PowerShell process may be demoted.
function Start-ShortHitstopPriorityMonitor {
    param([string]$ProjectPath)
    $stop = [Threading.ManualResetEvent]::new($false)
    $monitor = [PowerShell]::Create()
    [void]$monitor.AddScript({
        param($rootPid, $targetPath, $stopSignal)
        $owned = @{}
        $owned[[int]$rootPid] = $true
        $observed = @{}
        do {
            $processes = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%' OR Name = 'powershell.exe' OR Name = 'pwsh.exe'" -ErrorAction SilentlyContinue)
            do {
                $added = $false
                foreach ($entry in $processes) {
                    if ($owned.ContainsKey([int]$entry.ParentProcessId) -and -not $owned.ContainsKey([int]$entry.ProcessId)) {
                        $owned[[int]$entry.ProcessId] = $true
                        $added = $true
                    }
                }
            } while ($added)
            foreach ($entry in $processes) {
                if (-not $owned.ContainsKey([int]$entry.ProcessId) -or $entry.Name -notlike 'Godot*') { continue }
                if (-not ([string]$entry.CommandLine).Replace('/', '\').Contains($targetPath.Replace('/', '\'))) { continue }
                $child = $null
                try {
                    $child = Get-Process -Id $entry.ProcessId -ErrorAction Stop
                    if ($child.HasExited) { continue }
                    if (-not $observed.ContainsKey($child.Id)) {
                        $observed[$child.Id] = [pscustomobject]@{ PID=$child.Id; StartTime=$child.StartTime; Checks=0; Demotions=0; BelowNormal=$true; LastPriority=''; LastError='' }
                    }
                    if ($observed[$child.Id].StartTime -ne $child.StartTime) { continue }
                    if ($child.PriorityClass -ne 'BelowNormal') {
                        $child.PriorityClass = 'BelowNormal'
                        $observed[$child.Id].Demotions++
                    }
                    $child.Refresh()
                    $priority = $child.PriorityClass
                    # A console launcher can exit between CIM enumeration and
                    # readback. Its zero/empty exit value is not a live priority.
                    if ($child.HasExited) { continue }
                    $observed[$child.Id].Checks++
                    $observed[$child.Id].LastPriority = [string]$priority
                    $observed[$child.Id].BelowNormal = $observed[$child.Id].BelowNormal -and ($priority -eq 'BelowNormal')
                } catch {
                    if ($null -ne $child -and -not $child.HasExited -and $observed.ContainsKey($child.Id)) {
                        $observed[$child.Id].BelowNormal = $false
                        $observed[$child.Id].LastError = $_.Exception.Message
                    }
                }
            }
        } while (-not $stopSignal.WaitOne(250))
        $observed.Values
    }).AddArgument($PID).AddArgument($ProjectPath).AddArgument($stop)
    return @{ Monitor=$monitor; Stop=$stop; Result=$monitor.BeginInvoke() }
}

function Stop-ShortHitstopPriorityMonitor {
    param($Context, [string]$EvidencePath)
    if ($null -eq $Context) { return }
    [void]$Context.Stop.Set()
    try {
        $checks = @($Context.Monitor.EndInvoke($Context.Result))
        $checks | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $EvidencePath -Encoding UTF8
        $verified = $checks.Count -gt 0 -and @($checks | Where-Object { -not $_.BelowNormal }).Count -eq 0
        Write-Output "SWD_CHILD_PRIORITY verified=$verified processes=$($checks.Count) checks=$(($checks | Measure-Object Checks -Sum).Sum) evidence=$EvidencePath"
        if (-not $verified) { throw 'SW-D Godot child priority verification failed' }
    } finally {
        $Context.Monitor.Dispose()
        $Context.Stop.Dispose()
    }
}
