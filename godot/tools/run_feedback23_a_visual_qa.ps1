param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = "D:/tmp/fb23_a_qa",
    [ValidateSet("before", "after")][string]$Tag = "after"
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$fb23Caller = [System.Diagnostics.Process]::GetCurrentProcess()
$fb23OriginalPriority = $fb23Caller.PriorityClass
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "FB23-A Vulkan QA" -AllowDuringPlay
    $fb23Caller.PriorityClass = 'BelowNormal'
    if ($fb23Caller.PriorityClass -ne 'BelowNormal') { throw 'FB23-A could not verify BelowNormal priority' }
    Write-Host 'FB23_A_PRIORITY BelowNormal'
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logPath = Join-Path $OutputDir ("fb23_a_{0}_{1}_{2}.log" -f $Tag, $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $priorErrorAction = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $startInfo = [Diagnostics.ProcessStartInfo]::new()
        $startInfo.FileName = $godotPath
        $startInfo.Arguments = '--path "{0}" --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file "{1}" -s res://tools/feedback23_a_visual_qa.gd -- "--fb23-output={2}" "--fb23-tag={3}"' -f $ProjectPath, $logPath, $OutputDir, $Tag
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $startInfo.RedirectStandardOutput = $true
        $startInfo.RedirectStandardError = $true
        $startInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new()
        $startInfo.StandardErrorEncoding = [Text.UTF8Encoding]::new()
        $qaProcess = [Diagnostics.Process]::new()
        $qaProcess.StartInfo = $startInfo
        if (-not $qaProcess.Start()) { throw 'Could not start FB23-A Vulkan QA' }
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
                    $ownedProcess.PriorityClass = 'BelowNormal'
                    if ($ownedProcess.PriorityClass -ne 'BelowNormal') { throw 'FB23-A engine priority verification failed' }
                    $prioritySamples += 1
                }
            }
            $null = $qaProcess.WaitForExit(250)
        }
        $qaProcess.WaitForExit()
        $output = ($stdoutTask.GetAwaiter().GetResult() + $stderrTask.GetAwaiter().GetResult()) -split "\r?\n"
        $engineExit = $qaProcess.ExitCode
        $qaProcess.Dispose()
        Write-Host "FB23_A_ENGINE_PRIORITY BelowNormal samples=$prioritySamples"
    }
    finally { $ErrorActionPreference = $priorErrorAction }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains("feedback23_a_visual_qa: ok"))) {
        throw "FB23-A Vulkan QA failed: exit=$engineExit errors=$($errors.Count) log=$logPath"
    }
    Write-Host "FB23_A_VULKAN_OK exit=0 tag=$Tag log=$logPath"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    $fb23Caller.PriorityClass = $fb23OriginalPriority
    if ($fb23Caller.PriorityClass -ne $fb23OriginalPriority) { throw 'FB23-A caller priority was not restored' }
}
