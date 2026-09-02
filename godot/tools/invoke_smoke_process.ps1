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
    Write-Error $_
}
finally {
    if ($null -ne $process) {
        $process.Dispose()
    }
    Set-Content -LiteralPath $ExitCodePath -Value $exitCode -Encoding ASCII
}

exit $exitCode
