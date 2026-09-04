param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [switch]$AllowBaselineErrors
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")

$ProjectPath = [System.IO.Path]::GetFullPath($ProjectPath).TrimEnd(
    [System.IO.Path]::DirectorySeparatorChar,
    [System.IO.Path]::AltDirectorySeparatorChar
)
if (-not (Test-Path -LiteralPath (Join-Path $ProjectPath "project.godot") -PathType Leaf)) {
    throw "Godot project not found: $ProjectPath"
}

$validationPriorityContext = $null
$caller = [System.Diagnostics.Process]::GetCurrentProcess()
$manualOriginalPriority = $caller.PriorityClass
$logPath = Join-Path ([System.IO.Path]::GetTempPath()) (
    "uid_hygiene_import_seed_{0}_{1}_{2}.log" -f $PID,
    [datetime]::UtcNow.ToString("yyyyMMddHHmmssfff"),
    [guid]::NewGuid().ToString("N")
)

try {
    $guardArguments = @{
        ProjectPath = $ProjectPath
        OperationName = "UID hygiene windowed editor import seed"
        AllowDuringPlay = $true
    }
    $validationPriorityContext = Assert-NoInteractiveGodotGame @guardArguments

    if ($caller.PriorityClass -notin @("BelowNormal", "Idle")) {
        $caller.PriorityClass = "BelowNormal"
    }
    if ($caller.PriorityClass -notin @("BelowNormal", "Idle")) {
        throw "UID import seed requires BelowNormal priority; got $($caller.PriorityClass)"
    }

    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    Write-Output ("UID_IMPORT_SEED_START project={0} priority={1} log={2}" -f $ProjectPath.Replace("\", "/"), $caller.PriorityClass, $logPath.Replace("\", "/"))

    $godotArguments = @(
        "--editor",
        "--path", $ProjectPath,
        "--rendering-driver", "opengl3",
        "--rendering-method", "gl_compatibility",
        "--log-file", $logPath,
        "--quit"
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godotPath @godotArguments 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    $output | ForEach-Object { Write-Output $_ }
    $seriousErrorLines = @($output | Where-Object {
        Test-GodotSeriousErrorLine -Line $_.ToString()
    })
    if ($exitCode -ne 0) {
        throw "UID import seed failed with exit code $exitCode"
    }
    if ($seriousErrorLines.Count -gt 0) {
        if (-not $AllowBaselineErrors) {
            throw "UID import seed emitted $($seriousErrorLines.Count) serious error line(s)"
        }
        Write-Output ("UID_IMPORT_SEED_BASELINE_RED exit={0} serious_errors={1} priority={2}" -f $exitCode, $seriousErrorLines.Count, $caller.PriorityClass)
    }
    else {
        Write-Output ("UID_IMPORT_SEED_OK exit={0} serious_errors={1} priority={2}" -f $exitCode, $seriousErrorLines.Count, $caller.PriorityClass)
    }
}
finally {
    if (Test-Path -LiteralPath $logPath -PathType Leaf) {
        Remove-Item -LiteralPath $logPath -Force
    }
    if ($null -ne $validationPriorityContext -and $validationPriorityContext.Demoted) {
        Restore-GodotValidationPriority -Context $validationPriorityContext
    }
    elseif ($caller.PriorityClass -ne $manualOriginalPriority) {
        $caller.PriorityClass = $manualOriginalPriority
    }
    if ($caller.PriorityClass -ne $manualOriginalPriority) {
        throw "UID import seed failed to restore caller priority to $manualOriginalPriority"
    }
}
