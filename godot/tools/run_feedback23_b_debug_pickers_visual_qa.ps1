param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = "D:\tmp\fb23_b_debug_pickers\captures"
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$caller = [System.Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$previousOutput = $env:FB23_B_CAPTURE_DIR
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "FB23-B debug pickers Vulkan QA" -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw "FB23-B requires BelowNormal priority" }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $env:FB23_B_CAPTURE_DIR = $OutputDir
    $logPath = Join-Path $OutputDir ("vulkan_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $oldErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $startInfo = [Diagnostics.ProcessStartInfo]::new()
        $startInfo.FileName = $godotPath
        $startInfo.Arguments = ('--path "{0}" --windowed --rendering-method mobile --rendering-driver vulkan --log-file "{1}" -s res://tools/feedback23_b_debug_pickers_visual_qa.gd' -f $ProjectPath, $logPath)
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $startInfo.RedirectStandardOutput = $true
        $startInfo.RedirectStandardError = $true
        $startInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new()
        $startInfo.StandardErrorEncoding = [Text.UTF8Encoding]::new()
        $qaProcess = [Diagnostics.Process]::new()
        $qaProcess.StartInfo = $startInfo
        if (-not $qaProcess.Start()) { throw "Could not start FB23-B QA" }
        $stdoutTask = $qaProcess.StandardOutput.ReadToEndAsync()
        $stderrTask = $qaProcess.StandardError.ReadToEndAsync()
        $ownedIds = [Collections.Generic.HashSet[int]]::new()
        $null = $ownedIds.Add($qaProcess.Id)
        $prioritySamples = 0
        while (-not $qaProcess.HasExited) {
            foreach ($ownedId in @($ownedIds)) {
                foreach ($child in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$ownedId")) {
                    if ($child.Name -like 'Godot*') { $null = $ownedIds.Add([int]$child.ProcessId) }
                }
                $ownedProcess = Get-Process -Id $ownedId -ErrorAction SilentlyContinue
                if ($null -ne $ownedProcess -and -not $ownedProcess.HasExited) {
                    try {
                        $ownedProcess.PriorityClass = 'BelowNormal'
                        if ($ownedProcess.PriorityClass -ne 'BelowNormal') { throw "FB23-B Godot priority verification failed" }
                        $prioritySamples += 1
                    } catch {
                        $ownedProcess.Refresh()
                        if (-not $ownedProcess.HasExited) { throw }
                    }
                }
            }
            $null = $qaProcess.WaitForExit(250)
        }
        $qaProcess.WaitForExit()
        $output = ($stdoutTask.GetAwaiter().GetResult() + $stderrTask.GetAwaiter().GetResult()) -split "\r?\n"
        $exitCode = $qaProcess.ExitCode
        $qaProcess.Dispose()
        Write-Host "FB23-B Godot priority verified: BelowNormal samples=$prioritySamples"
    } finally { $ErrorActionPreference = $oldErrorAction }
    $output | ForEach-Object { Write-Host $_ }
    if ($exitCode -ne 0) { throw "FB23-B Vulkan exit=$exitCode log=$logPath" }
    if (($output | Out-String) -notmatch 'feedback23_b_debug_pickers_visual_qa: ok') { throw "FB23-B missing terminal marker" }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($serious.Count -gt 0) { throw "FB23-B Vulkan serious errors=$($serious.Count)" }
    Write-Host "FB23-B debug pickers Vulkan QA passed."
} finally {
    $env:FB23_B_CAPTURE_DIR = $previousOutput
    Restore-GodotValidationPriority -Context $validationPriorityContext
    if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
}
