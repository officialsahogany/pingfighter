param(
    [Parameter(Mandatory = $true)]
    [string]$GodotPath,
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [Parameter(Mandatory = $true)]
    [string]$SmokeLogPath,
    [Parameter(Mandatory = $true)]
    [string]$SmokePath,
    [Parameter(Mandatory = $true)]
    [string]$StdoutPath,
    [Parameter(Mandatory = $true)]
    [string]$StderrPath,
    [Parameter(Mandatory = $true)]
    [string]$ExitCodePath
)

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")

$ErrorActionPreference = "Continue"
$exitCode = 1
$process = $null
try {
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $GodotPath
    $startInfo.Arguments = '--headless --path "{0}" --log-file "{1}" -s "{2}"' -f `
        $ProjectPath.Replace('"', '\"'),
        $SmokeLogPath.Replace('"', '\"'),
        $SmokePath.Replace('"', '\"')
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $startInfo
    # A suite may have passed its initial check before another session acquired
    # the lane. Recheck in the child immediately before creating Godot.
    Assert-MeasurementLaneFree -OperationName "Godot smoke process launch"
    if (-not $process.Start()) {
        throw "Failed to start Godot smoke process"
    }
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrTask = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $stdoutText = $stdoutTask.GetAwaiter().GetResult()
    $stderrText = $stderrTask.GetAwaiter().GetResult()
    $exitCode = $process.ExitCode
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText($StdoutPath, $stdoutText, $utf8NoBom)
    [System.IO.File]::WriteAllText($StderrPath, $stderrText, $utf8NoBom)
}
catch {
    # Windows PowerShell 5.1 fragments native stderr across NativeCommandError
    # records, so the caller cannot recover this message from its log. Persist
    # the raw reason beside the exit code for lane-guard verification.
    try {
        [System.IO.File]::WriteAllText($ExitCodePath + '.reason.txt', [string]$_.Exception.Message, [System.Text.UTF8Encoding]::new($false))
    } catch {}
    Write-Error $_
}
finally {
    if ($null -ne $process) {
        $process.Dispose()
    }
    Set-Content -LiteralPath $ExitCodePath -Value $exitCode -Encoding ASCII
}

exit $exitCode
