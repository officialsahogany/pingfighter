param([string]$GodotExe = '', [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$priority = $null
try {
    $priority = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'c07 isolated editor import' -AllowDuringPlay
    Assert-MeasurementLaneFree -OperationName 'c07 editor import'
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $scratch = Join-Path $ProjectPath ('.godot/ember_top_bar_import_' + $token)
    $asset = 'assets/ui/hud/top_bar_chrome_imagegen_v1.png'
    New-Item -ItemType Directory -Force -Path (Join-Path $scratch 'assets/ui/hud') | Out-Null
    Copy-Item -LiteralPath (Join-Path $ProjectPath $asset) -Destination (Join-Path $scratch $asset)
    @'
config_version=5
[rendering]
textures/vram_compression/import_s3tc_bptc=true
textures/vram_compression/import_etc2_astc=true
'@ | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $scratch 'project.godot')
    $sidecar = Join-Path $scratch ($asset + '.import')
    @'
[remap]
importer="texture"
type="CompressedTexture2D"
[params]
compress/mode=2
compress/high_quality=true
mipmaps/generate=true
process/fix_alpha_border=true
'@ | Set-Content -Encoding UTF8 -LiteralPath $sidecar
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $log = Join-Path $scratch ('editor_' + $token + '.log')
    # A private, windowed editor imports just this one PNG. The user's open
    # editor and its cache are never written, focused, closed or reimported.
    $process = Start-Process -FilePath $godot -WindowStyle Hidden -PassThru -ArgumentList @('--editor', '--import', '--path', ('"' + $scratch + '"'), '--log-file', ('"' + $log + '"'))
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'Editor priority verification failed' }
    $process.WaitForExit()
    if ($process.ExitCode -ne 0) { throw "Editor import exit=$($process.ExitCode), log=$log" }
    $text = Get-Content -Raw -LiteralPath $sidecar
    if ($text -notmatch 'compress/mode=2' -or $text -notmatch 'vram_texture": true') { throw 'VRAM import missing' }
    $destinations = @([regex]::Matches($text, 'res://(\.godot/imported/[^"\r\n]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    foreach ($relative in $destinations) {
        $source = Join-Path $scratch $relative
        if (-not (Test-Path -LiteralPath $source)) { throw "Missing imported file: $source" }
        $target = Join-Path $ProjectPath $relative
        New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
        Copy-Item -LiteralPath $source -Destination $target
        if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash) { throw 'Import hash mismatch' }
    }
    Copy-Item -LiteralPath $sidecar -Destination (Join-Path $ProjectPath ($asset + '.import'))
    Write-Host "EMBER_TOP_BAR_IMPORT PASS editor_exit=$($process.ExitCode) ctex=$($destinations.Count) priority=BelowNormal log=$log"
}
finally { Restore-GodotValidationPriority -Context $priority }
