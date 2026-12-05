param([string]$GodotExe = '', [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$previous = $caller.PriorityClass
try {
    if ([IO.Path]::GetFullPath($ProjectPath).StartsWith('C:\main\bosspong', [StringComparison]::OrdinalIgnoreCase)) { throw 'Isolated tree only' }
    if (Test-Path 'D:\tmp\stutter_audit_0902\LANE_BUSY.flag') { throw 'Measurement lane busy' }
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Single-window asset import' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal required' }
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $scratch = Join-Path $ProjectPath ('.godot/single_window_import_' + $token)
    $relative = 'assets/sprites/hud'
    New-Item -ItemType Directory -Force -Path (Join-Path $scratch $relative) | Out-Null
    [IO.File]::WriteAllText((Join-Path $scratch 'project.godot'), "config_version=5`n")
    $stem = 'round_result_hwangyeokjeon_scroll_imagegen_v2'
    $template = Get-Content -Raw (Join-Path $ProjectPath "$relative/round_result_hwangyeokjeon_scroll_imagegen_v1.png.import")
    $params = '[remap]' + "`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[params]" + ($template -split '\[params\]', 2)[1]
    foreach ($suffix in @('', '_source', '_alpha')) {
        $asset = "$relative/$stem$suffix.png"
        Copy-Item -LiteralPath (Join-Path $ProjectPath $asset) -Destination (Join-Path $scratch $asset)
        [IO.File]::WriteAllText((Join-Path $scratch "$asset.import"), $params)
    }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $log = Join-Path $scratch "import_$token.log"
    $output = & $godot --headless --editor --import --path $scratch --log-file $log 2>&1
    $code = $LASTEXITCODE
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count) { $output | Write-Output; throw "Import exit=$code errors=$($errors.Count)" }
    foreach ($suffix in @('', '_source', '_alpha')) {
        $asset = "$relative/$stem$suffix.png"
        $sidecar = Get-Content -Raw (Join-Path $scratch "$asset.import")
        foreach ($m in [regex]::Matches($sidecar, 'res://(\.godot/imported/[^"\r\n]+)')) {
            $file = $m.Groups[1].Value
            if (-not (Test-Path (Join-Path $scratch $file))) { throw "Missing $file" }
            Copy-Item -LiteralPath (Join-Path $scratch $file) -Destination (Join-Path $ProjectPath $file)
        }
        Copy-Item -LiteralPath (Join-Path $scratch "$asset.import") -Destination (Join-Path $ProjectPath "$asset.import")
    }
    Write-Host "SINGLE_WINDOW_IMPORT_OK engine_exit=$code textures=3 priority=BelowNormal log=$log"
}
finally {
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $previous
    $caller.Dispose()
}
