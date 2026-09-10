param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$context = $null
$assets = @('lingpia_main_menu_bg_logo.png', 'lingpia_main_menu_bg_no_logo.png',
    'main_menu_fog_left.png', 'main_menu_fog_right.png', 'main_menu_fog_lower.png', 'main_menu_ink_cloud_mask.png')
function Test-PlateImportsCurrent {
    foreach ($name in $assets) {
        $source = Join-Path $ProjectPath "assets/ui/main_menu/$name"
        if (-not (Test-Path -LiteralPath ($source + '.import'))) { return $false }
        $record = Get-Content -LiteralPath ($source + '.import') -Raw -Encoding UTF8
        $pathMatch = [regex]::Match($record, 'path="res://([^"]+)"')
        if (-not $pathMatch.Success) { return $false }
        $imported = Join-Path $ProjectPath $pathMatch.Groups[1].Value
        $md5Path = [IO.Path]::ChangeExtension($imported, '.md5')
        if (-not (Test-Path -LiteralPath $imported) -or -not (Test-Path -LiteralPath $md5Path)) { return $false }
        $sourceHash = (Get-FileHash -LiteralPath $source -Algorithm MD5).Hash.ToLowerInvariant()
        if ((Get-Content -LiteralPath $md5Path -Raw) -notmatch ('source_md5="' + $sourceHash + '"')) { return $false }
    }
    return $true
}
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'MI-C+MI-D texture import' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal priority required' }
    $editors = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Where-Object {
        $_.CommandLine -match '(?:^|\s)(?:--editor|-e)(?:\s|$)'
    })
    if ($editors.Count -gt 0) {
        Write-Host 'Editor owns reimport; polling the plate and mask source hashes.'
        $deadline = [DateTime]::UtcNow.AddMinutes(3)
        while (-not (Test-PlateImportsCurrent)) {
            if ([DateTime]::UtcNow -gt $deadline) { throw 'Editor-owned reimport has not materialized yet' }
            Start-Sleep -Seconds 2
        }
    } else {
        $logDir = Join-Path $ProjectPath '.godot/codex_logs'
        New-Item -ItemType Directory -Force -Path $logDir | Out-Null
        $log = Join-Path $logDir ('mi_cd_import_{0}_{1}.log' -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
        Assert-MeasurementLaneFree -OperationName 'MI-C+MI-D import launch'
        $previousError = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $output = & (Resolve-GodotConsolePath -GodotExe $GodotExe) --headless --path $ProjectPath --log-file $log --import 2>&1
            $code = $LASTEXITCODE
        } finally { $ErrorActionPreference = $previousError }
        $output | ForEach-Object { Write-Host $_ }
        $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
        if ($code -ne 0 -or $serious.Count -gt 0) { throw "MI-C+MI-D import failed: exit=$code serious=$($serious.Count) log=$log" }
    }
    if (-not (Test-PlateImportsCurrent)) { throw 'Texture imports do not match the newly baked sources' }
    Write-Host "main_menu_ink_plate_import: ok sources=$($assets.Count) priority=BelowNormal"
} finally {
    Restore-GodotValidationPriority -Context $context
    if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
}
