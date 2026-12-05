param([string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path, [switch]$BossHitAudio)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority = $null
$process = $null
$previousAppData = $env:APPDATA
try {
    if ([IO.Path]::GetFullPath($ProjectPath).StartsWith('C:\main\bosspong', [StringComparison]::OrdinalIgnoreCase)) { throw 'RS1 isolated tree only' }
    $priority = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Ricochet approved asset editor reimport' -AllowDuringPlay
    Assert-MeasurementLaneFree -OperationName 'RS1 focused editor launch'
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $scratch = Join-Path $ProjectPath ('.godot/rs1_rev1_editor_' + $token)
    $assets = @('assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v2.png', 'assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v2.png')
    $template = [IO.File]::ReadAllText((Join-Path $ProjectPath 'assets/sprites/skills/viper_wall_leap_raid_skill_orb_imagegen_v1.png.import'))
    $params = "[remap]`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[params]" + ($template -split '\[params\]', 2)[1]
    $terminal = 'RS1_EDITOR_IMPORT_OK textures=2 focus_reimport=true'
    $editorArgs = @()
    if ($BossHitAudio) {
        $assets = @('assets/sounds/viper_ricochet_boss_hit.wav')
        $template = [IO.File]::ReadAllText((Join-Path $ProjectPath 'assets/sounds/venomattack.wav.import'))
        $params = "[remap]`nimporter=`"wav`"`ntype=`"AudioStreamWAV`"`n`n[params]" + ($template -split '\[params\]', 2)[1]
        $terminal = 'RS10_EDITOR_IMPORT_OK audio=1 focus_reimport=true'
        $editorArgs = @('--', '--rs10-audio')
    }
    foreach ($asset in $assets) {
        $target = Join-Path $scratch $asset
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath (Join-Path $ProjectPath $asset) -Destination $target
        [IO.File]::WriteAllText(($target + '.import'), $params)
    }
    $pluginTarget = Join-Path $scratch 'addons/rs1_import'
    New-Item -ItemType Directory -Force -Path $pluginTarget | Out-Null
    foreach ($file in @('plugin.gd', 'plugin.cfg')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot ('ricochet_slash_editor_import/' + $file)) -Destination (Join-Path $pluginTarget $file)
    }
    [IO.File]::WriteAllText((Join-Path $scratch 'project.godot'), "config_version=5`n[application]`nconfig/name=`"RS1 approved icon reimport`"`n[editor_plugins]`nenabled=PackedStringArray(`"res://addons/rs1_import/plugin.cfg`")`n[rendering]`nrenderer/rendering_method=`"mobile`"`n")
    $env:APPDATA = Join-Path $scratch 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $engine = Resolve-GodotConsolePath
    $log = Join-Path $scratch ('editor_' + $token + '.log')
    $stdout = Join-Path $scratch ('stdout_' + $token + '.log')
    $stderr = Join-Path $scratch ('stderr_' + $token + '.log')
    $process = Start-Process -FilePath $engine -ArgumentList (@('--editor', '--path', $scratch, '--rendering-method', 'mobile', '--log-file', $log, '--quit-after', '900') + $editorArgs) -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $null = $process.Handle
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'RS1 editor priority verification failed' }
    Write-Output ('RS1_EDITOR_PID={0} PRIORITY=BelowNormal scratch={1}' -f $process.Id,$scratch)
    $deadline = [DateTime]::UtcNow.AddSeconds(90)
    while (-not $process.WaitForExit(250)) {
        $hasError = (Test-Path -LiteralPath $stderr) -and ([string](Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue) -match '(?m)^(SCRIPT ERROR:|ERROR:)')
        if ($hasError -or [DateTime]::UtcNow -ge $deadline) {
            # This exact process was launched above for this scratch project.
            $null = $process.CloseMainWindow()
            if (-not $process.WaitForExit(3000)) { Stop-Process -Id $process.Id -Force }
            break
        }
    }
    $output = [IO.File]::ReadAllText($stdout) + [IO.File]::ReadAllText($stderr)
    Write-Output $output
    $seriousErrors = @($output -split '\r?\n' | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    if ($process.ExitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $output.Contains($terminal)) { throw 'Ricochet focused editor import failed' }
    foreach ($asset in $assets) {
        $source = Join-Path $ProjectPath $asset
        if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath (Join-Path $scratch $asset)).Hash) { throw 'RS1 import source changed' }
        $sidecarPath = Join-Path $scratch ($asset + '.import')
        $sidecar = [IO.File]::ReadAllText($sidecarPath)
        foreach ($match in [regex]::Matches($sidecar, 'res://(\.godot/imported/[^"\r\n]+)')) {
            $artifact = $match.Groups[1].Value
            $target = Join-Path $ProjectPath $artifact
            Copy-Item -LiteralPath (Join-Path $scratch $artifact) -Destination $target
            $md5 = [IO.Path]::ChangeExtension($artifact, '.md5')
            Copy-Item -LiteralPath (Join-Path $scratch $md5) -Destination (Join-Path $ProjectPath $md5)
        }
        Copy-Item -LiteralPath $sidecarPath -Destination ($source + '.import')
        Write-Output ('RS1_EDITOR_MATERIALIZED ' + $asset + '.import')
    }
    Write-Output ('RS1_EDITOR_WRAPPER_PASS exit=0 assets=' + $assets.Count)
} finally {
    if ($null -ne $process -and -not $process.HasExited) {
        $null = $process.CloseMainWindow()
        if (-not $process.WaitForExit(3000)) { Stop-Process -Id $process.Id -Force }
    }
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priority
}
