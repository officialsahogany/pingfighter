param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [int]$Stage = 1,
    [ValidateSet("smasher", "viper", "soldier")][string]$Character = "smasher",
    [string]$View = "1920x1080",
    [switch]$VerboseGodot
)
# Burrow King Vision Tunnel Dig battle Vulkan QA. Captures: godot/.tmp/molewang_tunnel_battle_qa/<run>/

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$qaCallerPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    # A sibling worktree shares the GPU with the main editor/game even when
    # the standard guard finds no interactive process at this exact path.
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') {
        throw "Could not verify BelowNormal priority for isolated battle QA"
    }
    Write-Host "Verified isolated QA caller priority: BelowNormal"
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath `
        -OperationName "Burrow King Vision Tunnel Dig battle Vulkan QA" -AllowDuringPlay
    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath ".tmp\molewang_tunnel_battle_qa"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $logPath = Join-Path $logDir ("battle_{0}.log" -f $runToken)
    $stdoutPath = Join-Path $logDir ("battle_{0}.stdout.log" -f $runToken)
    $stderrPath = Join-Path $logDir ("battle_{0}.stderr.log" -f $runToken)
    $qaProcess = $null
    $verifiedChildIds = [Collections.Generic.HashSet[int]]::new()
    try {
        $qaArguments = @('--path', "`"$ProjectPath`"", '--windowed', '--rendering-method', 'mobile',
            '--rendering-driver', 'vulkan', '--resolution', $View, '--log-file', "`"$logPath`"",
            '-s', 'res://tests/molewang_vision_tunnel_raid_battle_visual_qa.gd', '--',
            "--stage=$Stage", "--character=$Character", "--view=$View")
        if ($VerboseGodot) { $qaArguments += '--verbose' }
        $qaProcess = Start-Process -FilePath $godot -ArgumentList $qaArguments -WindowStyle Hidden `
            -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
        # Hold the native handle before polling HasExited; Windows PowerShell
        # otherwise may lose ExitCode after the console process terminates.
        $null = $qaProcess.Handle
        $qaProcess.PriorityClass = 'BelowNormal'
        $qaDeadline = [DateTime]::UtcNow.AddMinutes(12)
        while (-not $qaProcess.HasExited) {
            # The console exe launches a GUI child which may select its own
            # initial priority. Verify and maintain that exact owned child,
            # identified by parent PID and this run's unique log path.
            $children = @(Get-CimInstance Win32_Process -Filter "ParentProcessId = $($qaProcess.Id)" |
                Where-Object { $_.Name -like 'Godot*' -and $null -ne $_.CommandLine -and $_.CommandLine.Contains($logPath) })
            foreach ($child in $children) {
                $childProcess = Get-Process -Id $child.ProcessId -ErrorAction SilentlyContinue
                if ($null -eq $childProcess -or $childProcess.HasExited) { continue }
                try {
                    $childProcess.PriorityClass = 'BelowNormal'
                    if ($childProcess.PriorityClass -ne 'BelowNormal') { throw "QA child priority verification failed" }
                    if ($verifiedChildIds.Add([int]$child.ProcessId)) {
                        Write-Host "Verified Vulkan child PID $($child.ProcessId): BelowNormal"
                    }
                } catch {
                    # Confirm this child's exit without skipping other children
                    # or hiding a priority failure in a process that is still live.
                    if (-not $childProcess.HasExited) { throw }
                }
            }
            if ([DateTime]::UtcNow -gt $qaDeadline) { throw "Isolated battle QA exceeded its twelve-minute deadline" }
            Start-Sleep -Milliseconds 200
            $qaProcess.Refresh()
        }
        $qaProcess.WaitForExit()
        $exitCode = $qaProcess.ExitCode
        if ($verifiedChildIds.Count -eq 0) { throw "No owned Vulkan child priority was verified" }
    }
    finally {
        if ($null -ne $qaProcess) {
            if (-not $qaProcess.HasExited) {
                # Only this wrapper's descendants; never the user's session.
                foreach ($childId in $verifiedChildIds) {
                    $ownedChild = Get-CimInstance Win32_Process -Filter "ProcessId = $childId" -ErrorAction SilentlyContinue
                    if ($ownedChild -and $ownedChild.ParentProcessId -eq $qaProcess.Id -and $null -ne $ownedChild.CommandLine -and $ownedChild.CommandLine.Contains($logPath)) {
                        Stop-Process -Id $childId -Force -ErrorAction SilentlyContinue
                    }
                }
                $qaProcess.Kill()
            }
            $qaProcess.Dispose()
        }
    }
    $output = @(Get-Content -LiteralPath $stdoutPath) + @(Get-Content -LiteralPath $stderrPath)
    $output | ForEach-Object { Write-Host $_ }
    $output | Set-Content -Encoding UTF8 (Join-Path $logDir ("battle_{0}.wrapper.log" -f $runToken))
    $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or
        -not (($output | Out-String).Contains("molewang_vision_tunnel_raid_battle_visual_qa: ok"))) {
        throw "Isolated battle Vulkan QA failed (Godot exit=$exitCode); evidence: $logPath"
    }
    Write-Host "Burrow King Vision Tunnel Dig battle Vulkan QA passed. stage=$Stage character=$Character view=$View Godot exit=0; log=$logPath"
}
finally {
    try {
        Restore-GodotValidationPriority -Context $validationPriorityContext
    }
    finally {
        [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $qaCallerPriority
    }
}
