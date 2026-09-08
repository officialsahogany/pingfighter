# Shared by the nightly runner and the operation-specific diagnostic wrapper.
# No packaging fallback: only a real Release executable can satisfy this gate.
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')

function Get-ReleaseExportDiagnostics {
    param([AllowEmptyString()][string]$Text)
    $lines = @($Text -split '\r?\n')
    $diagnostics = [Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if (Test-GodotBenignCertificateErrorLine -Line $lines[$i]) { continue }
        if ($lines[$i] -match '(?i)(SCRIPT ERROR|Parse Error|Compile Error|Failed to load script|FATAL:|^\s*ERROR:)') {
            $diagnostics.Add($lines[$i].Trim())
            for ($j = $i + 1; $j -lt [Math]::Min($i + 5, $lines.Count); $j++) {
                if ($lines[$j] -match '(res://[^\r\n]+:\d+|^\s*at:)') {
                    $diagnostics.Add($lines[$j].Trim())
                }
            }
        }
    }
    return @($diagnostics | Select-Object -Unique)
}

function New-ReleaseExportResult {
    param([ValidateSet('PASS', 'FAIL', 'BLOCKED')][string]$Status,
        [string]$Reason, [double]$ElapsedSec, [string]$OutputDir,
        [string[]]$Diagnostics = @(), [string]$Executable = '', [string]$Pack = '')
    [pscustomobject]@{
        Status = $Status; Reason = $Reason; ElapsedSec = [Math]::Round($ElapsedSec, 3)
        Diagnostics = @($Diagnostics); OutputDir = $OutputDir
        Executable = $Executable; Pack = $Pack
    }
}

function Format-ReleaseExportResult {
    param([Parameter(Mandatory = $true)]$GateResult)
    $detail = @($GateResult.Diagnostics) -join ' ; '
    $parserErrors = if ($GateResult.Status -eq 'PASS') { '0' } else { 'see_diagnostics_or_unverified' }
    return ("STAGE=export RESULT={0} REASON={1} ELAPSED={2}s PARSER_ERRORS={3} DIAGNOSTICS={4} OUTPUT={5}" -f
        $GateResult.Status, $GateResult.Reason, $GateResult.ElapsedSec, $parserErrors, $detail, $GateResult.OutputDir)
}

function Invoke-ReleaseGateProcess {
    param([string]$Executable, [string[]]$Arguments, [string]$WorkingDirectory,
        [string]$LogPrefix, [datetime]$Deadline)
    # The caller's BelowNormal priority is inherited at creation, then verified.
    # Recheck the exclusive token immediately before every process launch.
    Assert-MeasurementLaneFree -OperationName 'Release export gate process launch'
    if ([datetime]::UtcNow -ge $Deadline) { throw 'export_budget_exceeded' }
    $startInfo = [Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $Executable
    $startInfo.WorkingDirectory = $WorkingDirectory
    $startInfo.Arguments = (@($Arguments | ForEach-Object {
        if ($_ -match '["\r\n]') { throw 'Unsupported quote/newline in export argument' }
        '"' + $_ + '"'
    }) -join ' ')
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.StandardOutputEncoding = [Text.Encoding]::UTF8
    $startInfo.StandardErrorEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $startInfo
    $timedOut = $false
    $processStarted = $false
    $stdoutTask = $null
    $stderrTask = $null
    try {
        if (-not $process.Start()) { throw 'Release gate process did not start' }
        $processStarted = $true
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        if (-not $process.HasExited) {
            $priority = $process.PriorityClass
            if ($priority -notin @('BelowNormal', 'Idle')) { throw "Unexpected export child priority: $priority" }
            Write-Host "Release process: pid=$($process.Id) priority=$priority"
        }
        while (-not $process.WaitForExit(200)) {
            if ([datetime]::UtcNow -ge $Deadline) {
                $timedOut = $true
                break
            }
        }
    }
    finally {
        # Stop only the process started by this gate, never an editor/game owner.
        if ($processStarted -and -not $process.HasExited) {
            & (Join-Path $env:SystemRoot 'System32\taskkill.exe') /PID $process.Id /T /F *> $null
            $process.WaitForExit()
        }
        if ($null -ne $stdoutTask) {
            $stdout = $stdoutTask.GetAwaiter().GetResult()
            $stderr = $stderrTask.GetAwaiter().GetResult()
            [IO.File]::WriteAllText($LogPrefix + '.stdout.log', $stdout)
            [IO.File]::WriteAllText($LogPrefix + '.stderr.log', $stderr)
        }
    }
    $exitCode = $process.ExitCode
    $process.Dispose()
    $engineLog = $LogPrefix + '.godot.log'
    $text = $stdout + "`n" + $stderr
    if (Test-Path -LiteralPath $engineLog -PathType Leaf) {
        $text += "`n" + [IO.File]::ReadAllText($engineLog)
    }
    [pscustomobject]@{ExitCode=$exitCode; Text=$text; TimedOut=$timedOut}
}

function Invoke-ReleaseExportGate {
    param([Parameter(Mandatory = $true)][string]$ProjectPath,
        [Parameter(Mandatory = $true)][string]$GodotExe,
        [Parameter(Mandatory = $true)][string]$OutputRoot,
        [string]$Preset = 'Windows Desktop', [string]$GodotVersion = '4.6.2.stable',
        [string]$TemplateRoot = '', [ValidateRange(1, 300)][int]$BudgetSec = 300,
        [switch]$KeepArtifacts)
    $started = [datetime]::UtcNow
    $deadline = $started.AddSeconds($BudgetSec)
    $outputDir = Join-Path $OutputRoot ('release_export_{0}_{1}_{2}' -f
        $PID, $started.ToString('yyyyMMdd_HHmmssfff'), [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
    $priorityContext = $null
    $presetBytes = $null
    $result = $null
    try {
        $project = [IO.Path]::GetFullPath($ProjectPath).TrimEnd('\', '/')
        if (-not (Test-Path -LiteralPath (Join-Path $project 'project.godot'))) { throw 'Missing snapshot project.godot' }
        # An export can materialize imports. Any active editor blocks this
        # operation; ordinary non-editor play is explicitly supported.
        $editors = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" |
            Where-Object { $_.CommandLine -match '(?i)(?:^|\s)"?(?:--editor|-e)"?(?:\s|$)' })
        if ($editors.Count -gt 0) { throw 'BLOCKED:editor_import_owner_active' }
        $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'Release export gate' -AllowDuringPlay
        [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
        if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'BelowNormal verification failed' }

        $presetPath = Join-Path $project 'export_presets.cfg'
        $source = [IO.File]::ReadAllText($presetPath)
        $section = @([regex]::Matches($source, '(?ms)^\[preset\.(\d+)\]\s*\r?\n(.*?)(?=^\[|\z)') |
            Where-Object { $_.Groups[2].Value -match ('(?m)^name="' + [regex]::Escape($Preset) + '"\s*$') })
        if ($section.Count -ne 1 -or $section[0].Groups[2].Value -notmatch '(?m)^platform="Windows Desktop"\s*$') {
            throw 'Missing/ambiguous Windows Desktop preset'
        }
        $id = $section[0].Groups[1].Value
        $options = [regex]::Match($source, '(?ms)^\[preset\.' + $id + '\.options\]\s*\r?\n(.*?)(?=^\[|\z)')
        if (-not $options.Success -or $options.Value -notmatch 'binary_format/architecture="x86_64"') { throw 'Unsupported Release architecture' }
        $custom = [regex]::Match($options.Value, '(?m)^custom_template/release="([^"]*)"')
        if ($custom.Success -and $custom.Groups[1].Value) { throw 'BLOCKED:custom_release_template_requires_audited_gate' }
        if (-not $TemplateRoot) { $TemplateRoot = Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'Godot\export_templates' }
        $template = Join-Path $TemplateRoot "$GodotVersion\windows_release_x86_64.exe"
        if (-not (Test-Path -LiteralPath $template -PathType Leaf)) { throw "BLOCKED:release_template_missing:$template" }

        $version = Invoke-ReleaseGateProcess -Executable $GodotExe -Arguments @('--version') `
            -WorkingDirectory $outputDir -LogPrefix (Join-Path $outputDir 'version') -Deadline $deadline
        if ($version.TimedOut) { throw 'export_budget_exceeded' }
        if ($version.ExitCode -ne 0 -or $version.Text.Trim() -notlike "$GodotVersion*") { throw 'BLOCKED:engine_template_version_mismatch' }

        # A separate PCK makes the tested pair explicit. Change only the isolated
        # snapshot's packaging setting; restore its exact bytes even on failure.
        $presetBytes = [IO.File]::ReadAllBytes($presetPath)
        $newOptions = [regex]::Replace($options.Value, '(?m)^binary_format/embed_pck=.*$', 'binary_format/embed_pck=false')
        if ($newOptions -notmatch 'binary_format/embed_pck=false') { $newOptions += "`nbinary_format/embed_pck=false`n" }
        $newSource = $source.Substring(0, $options.Index) + $newOptions + $source.Substring($options.Index + $options.Length)
        [IO.File]::WriteAllText($presetPath, $newSource, [Text.UTF8Encoding]::new($false))
        $exe = Join-Path $outputDir 'DiskHearts_Lingpia.exe'
        $pack = [IO.Path]::ChangeExtension($exe, '.pck')
        $exportPrefix = Join-Path $outputDir 'export'
        Write-Host "STAGE=export PHASE=export-release BUDGET=${BudgetSec}s PROJECT=$project PRESET=$Preset"
        $export = Invoke-ReleaseGateProcess -Executable $GodotExe -Arguments @('--headless', '--path', $project,
            '--log-file', ($exportPrefix + '.godot.log'), '--export-release', $Preset, $exe) `
            -WorkingDirectory $outputDir -LogPrefix $exportPrefix -Deadline $deadline
        $diagnostics = @(Get-ReleaseExportDiagnostics -Text $export.Text)
        if ($export.TimedOut) {
            $result = New-ReleaseExportResult -Status FAIL -Reason 'export_budget_exceeded' `
                -ElapsedSec 0 -OutputDir $outputDir -Diagnostics $diagnostics
        }
        elseif ($export.ExitCode -ne 0 -or $diagnostics.Count -gt 0) {
            $result = New-ReleaseExportResult -Status FAIL -Reason "export_failed_exit_$($export.ExitCode)" `
                -ElapsedSec 0 -OutputDir $outputDir -Diagnostics $diagnostics
        }
        else {
            foreach ($artifact in @($exe, $pack)) {
                if (-not (Test-Path -LiteralPath $artifact -PathType Leaf) -or (Get-Item -LiteralPath $artifact).Length -eq 0) {
                    throw "Missing/nonempty Release artifact: $artifact"
                }
            }
            $bootPrefix = Join-Path $outputDir 'boot'
            Write-Host 'STAGE=export PHASE=artifact-headless-boot'
            # Official Release templates reject path overrides (--main-pack).
            # The EXE loads its same-basename adjacent PCK from this owned folder.
            # Never pass a source --path or substitute the editor for this EXE.
            $boot = Invoke-ReleaseGateProcess -Executable $exe -Arguments @('--headless',
                '--log-file', ($bootPrefix + '.godot.log'), '--quit-after', '1320', '--',
                '--ringpia-headless-load-quit-after=1200', '--ringpia-headless-sync-prewarm') `
                -WorkingDirectory $outputDir -LogPrefix $bootPrefix -Deadline $deadline
            $diagnostics = @(Get-ReleaseExportDiagnostics -Text $boot.Text)
            $reason = 'export_and_artifact_boot_ok'
            $status = 'PASS'
            if ($boot.TimedOut) { $status = 'FAIL'; $reason = 'export_budget_exceeded' }
            elseif ($boot.ExitCode -ne 0 -or $diagnostics.Count -gt 0) { $status = 'FAIL'; $reason = "artifact_boot_failed_exit_$($boot.ExitCode)" }
            elseif ($boot.Text -notmatch '\[ApplicationQuitCoordinator\] graceful headless shutdown complete') {
                $status = 'FAIL'; $reason = 'artifact_boot_terminal_missing'
            }
            elseif ($boot.Text -match 'ObjectDB instances leaked') { $status = 'FAIL'; $reason = 'artifact_boot_object_leak' }
            $result = New-ReleaseExportResult -Status $status -Reason $reason -ElapsedSec 0 `
                -OutputDir $outputDir -Diagnostics $diagnostics -Executable $exe -Pack $pack
            Get-FileHash -LiteralPath $exe, $pack -Algorithm SHA256 |
                Select-Object Path, Hash | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $outputDir 'artifacts.json') -Encoding UTF8
        }
    }
    catch {
        $reason = $_.Exception.Message
        $status = if ($reason -like 'BLOCKED:*' -or $reason -like '*measurement lane is busy*') { 'BLOCKED' } else { 'FAIL' }
        $result = New-ReleaseExportResult -Status $status -Reason $reason -ElapsedSec 0 -OutputDir $outputDir
    }
    finally {
        if ($null -ne $presetBytes) { [IO.File]::WriteAllBytes($presetPath, $presetBytes) }
        Restore-GodotValidationPriority -Context $priorityContext
        [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
        if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne $originalPriority) { throw 'Release caller priority restore mismatch' }
    }
    $result.ElapsedSec = [Math]::Round(([datetime]::UtcNow - $started).TotalSeconds, 3)
    if ($result.Status -eq 'PASS' -and $result.ElapsedSec -gt $BudgetSec) {
        $result.Status = 'FAIL'
        $result.Reason = 'export_budget_exceeded_including_receipt'
    }
    # Nightly keeps diagnostics/hash receipts, not a multi-GB package every day.
    # These exact files are exclusively owned by this invocation's GUID folder.
    if (-not $KeepArtifacts) {
        foreach ($name in @('DiskHearts_Lingpia.exe', 'DiskHearts_Lingpia.pck', 'DiskHearts_Lingpia.console.exe', 'DiskHearts_Lingpia.tmp')) {
            $ownedArtifact = Join-Path $outputDir $name
            if (Test-Path -LiteralPath $ownedArtifact -PathType Leaf) { Remove-Item -LiteralPath $ownedArtifact -Force }
        }
    }
    $result | Add-Member -NotePropertyName ArtifactsRetained -NotePropertyValue $KeepArtifacts.IsPresent
    $result | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $outputDir 'result.json') -Encoding UTF8
    Write-Host (Format-ReleaseExportResult -GateResult $result)
    return $result
}
