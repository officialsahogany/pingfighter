param([string]$ReuseImportProject = '')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$project = Join-Path $repo 'godot'
. (Join-Path $project 'tools/assert_no_interactive_godot_game.ps1')
. (Join-Path $project 'tools/resolve_godot_exe.ps1')
$assets = @(
    'assets/sprites/perks/accepted/feedback28/smasher_nimbus_ride_manual_icon.png',
    'assets/ui/hud/accepted/feedback28/scoreboard_defeat_skull.png',
    'assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon.png',
    'assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon_sheet.png'
)
$token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$scratch = Join-Path $project ('.godot/feedback28_bitmap/editor_' + $token)
if ($ReuseImportProject) {
    $resolvedScratch = (Resolve-Path -LiteralPath $ReuseImportProject).Path
    $scratchRoot = [IO.Path]::GetFullPath((Join-Path $project '.godot/feedback28_bitmap')).TrimEnd('\') + '\'
    if (-not $resolvedScratch.StartsWith($scratchRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Reuse project must stay inside this task cache' }
    $scratch = $resolvedScratch
}
$evidence = Join-Path $PSScriptRoot ('qa/accepted_' + $token)
$engine = (Resolve-GodotConsolePath) -replace '_console\.exe$', '.exe'
$callerPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$context = $null
$runs = @()
function Invoke-AssetGodot([string]$Phase, [string[]]$Arguments, [int]$ExpectedExit = 0) {
    Assert-MeasurementLaneFree -OperationName ('Feedback28 ' + $Phase)
    $log = Join-Path $evidence ($Phase + '_' + $token + '.log')
    $process = Start-Process -FilePath $engine -ArgumentList ($Arguments + @('--path', $scratch, '--log-file', $log)) -WindowStyle Hidden -PassThru
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'Child priority verification failed' }
    Write-Host "FEEDBACK28_PRIORITY phase=$Phase pid=$($process.Id) priority=$($process.PriorityClass)"
    $deadline = [DateTime]::UtcNow.AddSeconds(180)
    while (-not $process.WaitForExit(1000)) {
        if ([DateTime]::UtcNow -gt $deadline) { throw "Owned helper timeout phase=$Phase pid=$($process.Id)" }
    }
    $exitCode = $process.ExitCode
    $process.Dispose()
    $logText = [IO.File]::ReadAllText($log)
    if ($exitCode -ne $ExpectedExit) { throw "Godot $Phase exit=$exitCode expected=$ExpectedExit log=$log" }
    if ($ExpectedExit -eq 0 -and $logText -match '(?m)SCRIPT ERROR|Parse Error|^ERROR:|Failed to load script') { throw "Godot $Phase diagnostics RED log=$log" }
    $script:runs += [pscustomobject]@{phase=$Phase;exit=$exitCode;priority='BelowNormal';log=$log}
    return $logText
}
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $context = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'Feedback28 isolated editor import and asset QA' -AllowDuringPlay
    New-Item -ItemType Directory -Force -Path $scratch,$evidence | Out-Null
    $entries = @()
    foreach ($asset in $assets) {
        $source = Join-Path $project $asset
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing asset: $asset" }
        $target = Join-Path $scratch $asset
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath $source -Destination $target
        # On rechecks reuse stable UIDs and import settings from the accepted sidecar.
        if (Test-Path -LiteralPath ($source + '.import')) { Copy-Item -LiteralPath ($source + '.import') -Destination ($target + '.import') }
        $entries += [pscustomobject]@{path=$asset;source=$source;target=$target;sha256=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant()}
    }
    $projectText = "config_version=5`n[application]`nconfig/name=`"Feedback28 asset QA`"`n[display]`nwindow/size/viewport_width=1280`nwindow/size/viewport_height=840`n[rendering]`nrenderer/rendering_method=`"mobile`"`ntextures/default_filters/use_nearest_mipmap_filter=false`n"
    [IO.File]::WriteAllText((Join-Path $scratch 'project.godot'), $projectText, [Text.UTF8Encoding]::new($false))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'asset_display_qa.gd') -Destination (Join-Path $scratch 'asset_display_qa.gd')
    $importLog = Invoke-AssetGodot 'editor_import' @('--editor','--rendering-method','mobile','--rendering-driver','vulkan','--quit')
    if ($importLog -notmatch 'Vulkan') { throw 'Editor did not use Vulkan' }
    $receipts = @()
    foreach ($entry in $entries) {
        $sidecar = $entry.target + '.import'
        $content = [IO.File]::ReadAllText($sidecar)
        foreach ($required in @('compress/mode=0','mipmaps/generate=false','process/fix_alpha_border=true','process/premult_alpha=false','"vram_texture": false')) {
            if (-not $content.Contains($required)) { throw "Import setting mismatch: $($entry.path) $required" }
        }
        if (-not $content.Contains('source_file="res://' + $entry.path + '"')) { throw 'Import source path mismatch' }
        $artifacts = @([regex]::Matches($content, '"res://(\.godot/imported/[^"\r\n]+\.ctex)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
        if ($artifacts.Count -ne 1) { throw 'Unexpected import artifact count' }
        Copy-Item -LiteralPath $sidecar -Destination ($entry.source + '.import')
        $artifactReceipts = @()
        foreach ($artifact in $artifacts) {
            foreach ($relative in @($artifact, ($artifact -replace '\.ctex$', '.md5'))) {
                $cacheSource = Join-Path $scratch $relative
                $cacheTarget = Join-Path $project $relative
                if (-not (Test-Path -LiteralPath $cacheSource -PathType Leaf)) { throw "Missing import artifact: $relative" }
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $cacheTarget) | Out-Null
                Copy-Item -LiteralPath $cacheSource -Destination $cacheTarget
                $hash = (Get-FileHash -LiteralPath $cacheSource).Hash
                if ((Get-FileHash -LiteralPath $cacheTarget).Hash -ne $hash) { throw 'Cache copy mismatch' }
                $artifactReceipts += [pscustomobject]@{path=$relative;sha256=$hash.ToLowerInvariant()}
            }
        }
        if ((Get-FileHash -LiteralPath $entry.source).Hash.ToLowerInvariant() -ne $entry.sha256) { throw 'Source changed during import' }
        $receipts += [pscustomobject]@{path=$entry.path;source_sha256=$entry.sha256;sidecar_sha256=(Get-FileHash -LiteralPath ($entry.source+'.import')).Hash.ToLowerInvariant();artifacts=$artifactReceipts}
    }
    $loadLog = Invoke-AssetGodot 'imported_load' @('--headless','--script','res://asset_display_qa.gd')
    if ($loadLog -notmatch 'FEEDBACK28_IMPORTED_TEXTURES passed=4') { throw 'Missing imported load terminal' }
    # Script arguments must follow -- after all engine arguments, so the negative
    # fixture uses a second script with only its local size expectation changed.
    $probe = [IO.File]::ReadAllText((Join-Path $scratch 'asset_display_qa.gd'))
    $negative = $probe.Replace('var wrong_size := OS.get_cmdline_user_args().has("--negative-size")','var wrong_size := true')
    [IO.File]::WriteAllText((Join-Path $scratch 'asset_negative_qa.gd'), $negative, [Text.UTF8Encoding]::new($false))
    $negativeLog = Invoke-AssetGodot 'negative_size' @('--headless','--script','res://asset_negative_qa.gd') 3
    if ($negativeLog -notmatch 'FEEDBACK28_SIZE_FAIL' -or $negativeLog -notmatch '896') { throw 'Negative size fixture did not reach intended failure' }
    $vulkanLog = Invoke-AssetGodot 'vulkan' @('--rendering-method','mobile','--rendering-driver','vulkan','--script','res://asset_display_qa.gd')
    if ($vulkanLog -notmatch 'Vulkan' -or $vulkanLog -notmatch 'FEEDBACK28_VULKAN_ASSET_QA passed=4 frames=8') { throw 'Missing Vulkan terminal' }
    foreach ($index in 0..7) {
        $captureName = 'frame_{0:d2}.png' -f $index
        Copy-Item -LiteralPath (Join-Path $scratch ('captures/' + $captureName)) -Destination (Join-Path $evidence $captureName)
    }
    New-Item -ItemType Directory -Force -Path (Join-Path $scratch 'tools') | Out-Null
    Copy-Item -LiteralPath (Join-Path $project 'tools/gd_warning_scan.gd') -Destination (Join-Path $scratch 'tools/gd_warning_scan.gd')
    Copy-Item -LiteralPath (Join-Path $scratch 'asset_display_qa.gd') -Destination (Join-Path $scratch 'tools/asset_display_qa.gd')
    & (Join-Path $project 'tools/run_warning_scan.ps1') -ProjectPath $scratch -Paths @('res://tools/asset_display_qa.gd') *> (Join-Path $evidence 'focused_warning_scan.log')
    $fullLoad = 'passed'
    $fullLoadReason = ''
    try {
        & (Join-Path $project 'tools/run_headless_load_check.ps1') *> (Join-Path $evidence 'full_headless_load.log')
    } catch {
        $fullLoad = 'red'
        $fullLoadReason = $_.Exception.Message
        Write-Output "FEEDBACK28_FULL_HEADLESS_RED reason=$fullLoadReason"
    }
    [pscustomobject]@{status='asset_gates_passed';scratch_project=$scratch;runs=$script:runs;assets=$receipts;runtime_wiring=$false;captures=8;resolution=@(1280,840);full_headless_load=$fullLoad;full_headless_reason=$fullLoadReason} |
        ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $evidence 'receipt.json') -Encoding UTF8
    Write-Output "FEEDBACK28_ASSET_VERIFICATION passed assets=4 imports=4 load=4 negative_exit=3 vulkan_frames=8 evidence=$evidence"
} finally {
    Restore-GodotValidationPriority -Context $context
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $callerPriority
}
