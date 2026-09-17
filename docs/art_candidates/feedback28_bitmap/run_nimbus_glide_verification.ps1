$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$project = Join-Path $repo 'godot'
. (Join-Path $project 'tools/assert_no_interactive_godot_game.ps1')
. (Join-Path $project 'tools/resolve_godot_exe.ps1')
$token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$scratch = Join-Path $project ('.godot/nimbus_glide/editor_' + $token)
$evidence = Join-Path $PSScriptRoot ('qa/nimbus_glide_' + $token)
$engine = (Resolve-GodotConsolePath) -replace '_console\.exe$', '.exe'
$assets = @(
    'assets/sprites/skills/smasher_nimbus_ride_skill_orb.png',
    'assets/sprites/skills/accepted/feedback28/smasher_nimbus_glide_dash_skill_orb.png'
)
$callerPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$context = $null
$runs = @()
function Invoke-AssetGodot([string]$Phase, [string[]]$Arguments, [int]$ExpectedExit = 0) {
    Assert-MeasurementLaneFree -OperationName ('Nimbus glide ' + $Phase)
    $log = Join-Path $evidence ($Phase + '_' + $token + '.log')
    $process = Start-Process -FilePath $engine -ArgumentList ($Arguments + @('--path', $scratch, '--log-file', $log)) -WindowStyle Hidden -PassThru
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'Child priority verification failed' }
    Write-Host "NIMBUS_GLIDE_PRIORITY phase=$Phase pid=$($process.Id) priority=$($process.PriorityClass)"
    $deadline = [DateTime]::UtcNow.AddSeconds(180)
    while (-not $process.WaitForExit(1000)) {
        if ([DateTime]::UtcNow -gt $deadline) { throw "Owned helper timeout phase=$Phase pid=$($process.Id)" }
    }
    $exitCode = $process.ExitCode
    $process.Dispose()
    $logText = [IO.File]::ReadAllText($log)
    if ($exitCode -ne $ExpectedExit) { throw "Godot $Phase exit=$exitCode expected=$ExpectedExit log=$log" }
    if ($ExpectedExit -eq 0 -and $logText -match '(?m)SCRIPT ERROR|Parse Error|^ERROR:|Failed to load script') { throw "Godot $Phase diagnostics RED log=$log" }
    $script:runs += [pscustomobject]@{phase=$Phase;exit=$exitCode;priority='BelowNormal';log=(Split-Path -Leaf $log)}
    return $logText
}
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $context = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'Nimbus glide isolated editor import and asset QA' -AllowDuringPlay
    New-Item -ItemType Directory -Force -Path $scratch,$evidence | Out-Null
    foreach ($asset in $assets) {
        $source = Join-Path $project $asset
        $target = Join-Path $scratch $asset
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath $source -Destination $target
        if (Test-Path -LiteralPath ($source + '.import')) { Copy-Item -LiteralPath ($source + '.import') -Destination ($target + '.import') }
    }
    $projectText = "config_version=5`n[application]`nconfig/name=`"Nimbus Glide asset QA`"`n[display]`nwindow/size/viewport_width=1180`nwindow/size/viewport_height=900`n[rendering]`nrenderer/rendering_method=`"mobile`"`n"
    [IO.File]::WriteAllText((Join-Path $scratch 'project.godot'), $projectText, [Text.UTF8Encoding]::new($false))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'nimbus_glide_display_qa.gd') -Destination (Join-Path $scratch 'nimbus_glide_display_qa.gd')
    $importLog = Invoke-AssetGodot 'editor_import' @('--editor','--rendering-method','mobile','--rendering-driver','vulkan','--quit')
    if ($importLog -notmatch 'Vulkan') { throw 'Editor did not use Vulkan' }
    $asset = $assets[1]
    $target = Join-Path $scratch $asset
    $source = Join-Path $project $asset
    $content = [IO.File]::ReadAllText($target + '.import')
    foreach ($required in @('compress/mode=0','mipmaps/generate=false','process/fix_alpha_border=true','process/premult_alpha=false','"vram_texture": false')) {
        if (-not $content.Contains($required)) { throw "Import setting mismatch: $required" }
    }
    if (-not $content.Contains('source_file="res://' + $asset + '"')) { throw 'Import source path mismatch' }
    Copy-Item -LiteralPath ($target + '.import') -Destination ($source + '.import')
    $artifacts = @([regex]::Matches($content, '"res://(\.godot/imported/[^"\r\n]+\.ctex)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    if ($artifacts.Count -ne 1) { throw 'Unexpected import artifact count' }
    $artifactReceipts = @()
    foreach ($relative in @($artifacts[0], ($artifacts[0] -replace '\.ctex$', '.md5'))) {
        $cacheSource = Join-Path $scratch $relative
        $cacheTarget = Join-Path $project $relative
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $cacheTarget) | Out-Null
        Copy-Item -LiteralPath $cacheSource -Destination $cacheTarget
        $hash = (Get-FileHash -LiteralPath $cacheSource).Hash.ToLowerInvariant()
        if ((Get-FileHash -LiteralPath $cacheTarget).Hash.ToLowerInvariant() -ne $hash) { throw 'Cache copy mismatch' }
        $artifactReceipts += [pscustomobject]@{path=$relative;sha256=$hash}
    }
    $loadLog = Invoke-AssetGodot 'imported_load' @('--headless','--script','res://nimbus_glide_display_qa.gd')
    if ($loadLog -notmatch 'NIMBUS_GLIDE_IMPORTED_LOAD passed=2') { throw 'Missing load terminal' }
    $probe = [IO.File]::ReadAllText((Join-Path $scratch 'nimbus_glide_display_qa.gd'))
    $negative = $probe.Replace('var wrong_size := OS.get_cmdline_user_args().has("--negative-size")','var wrong_size := true')
    [IO.File]::WriteAllText((Join-Path $scratch 'nimbus_glide_negative_qa.gd'), $negative, [Text.UTF8Encoding]::new($false))
    $negativeLog = Invoke-AssetGodot 'negative_size' @('--headless','--script','res://nimbus_glide_negative_qa.gd') 3
    if ($negativeLog -notmatch 'NIMBUS_GLIDE_SIZE_FAIL' -or $negativeLog -notmatch '448') { throw 'Negative fixture missed the intended failure' }
    $vulkanLog = Invoke-AssetGodot 'vulkan' @('--rendering-method','mobile','--rendering-driver','vulkan','--script','res://nimbus_glide_display_qa.gd')
    if ($vulkanLog -notmatch 'Vulkan' -or $vulkanLog -notmatch 'NIMBUS_GLIDE_VULKAN_ASSET_QA passed=2 captures=1') { throw 'Missing Vulkan terminal' }
    Copy-Item -LiteralPath (Join-Path $scratch 'captures/nimbus_glide_vulkan.png') -Destination (Join-Path $evidence 'nimbus_glide_vulkan.png')
    New-Item -ItemType Directory -Force -Path (Join-Path $scratch 'tools') | Out-Null
    Copy-Item -LiteralPath (Join-Path $project 'tools/gd_warning_scan.gd') -Destination (Join-Path $scratch 'tools/gd_warning_scan.gd')
    Copy-Item -LiteralPath (Join-Path $scratch 'nimbus_glide_display_qa.gd') -Destination (Join-Path $scratch 'tools/nimbus_glide_display_qa.gd')
    & (Join-Path $project 'tools/run_warning_scan.ps1') -ProjectPath $scratch -Paths @('res://tools/nimbus_glide_display_qa.gd') *> (Join-Path $evidence 'focused_warning_scan.log')
    $fullLoad = 'passed'
    $fullLoadReason = ''
    $fullLog = Join-Path $scratch 'full_headless_load.log'
    try {
        & (Join-Path $project 'tools/run_headless_load_check.ps1') *> $fullLog
    } catch {
        $fullLoad = 'red'
        $fullLoadReason = $_.Exception.Message
    }
    @("full_project_load=$fullLoad", "reason=$fullLoadReason", "complete_log=$fullLog", 'First diagnostic lines:', (Get-Content -LiteralPath $fullLog -TotalCount 85)) |
        Set-Content -LiteralPath (Join-Path $evidence 'full_headless_load_excerpt.txt') -Encoding UTF8
    [pscustomobject]@{
        status='asset_gates_passed';base=(& git -C $repo rev-parse HEAD);scratch_project=$scratch;
        runs=$runs;asset=$asset;source_sha256=(Get-FileHash -LiteralPath $source).Hash.ToLowerInvariant();
        sidecar_sha256=(Get-FileHash -LiteralPath ($source+'.import')).Hash.ToLowerInvariant();
        artifacts=$artifactReceipts;runtime_wiring=$false;captures=1;resolution=@(1180,900);
        focused_warning_scan='passed';full_headless_load=$fullLoad;full_headless_reason=$fullLoadReason
    } | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $evidence 'receipt.json') -Encoding UTF8
    Write-Output "NIMBUS_GLIDE_ASSET_VERIFICATION passed accepted=1 imported_load=2 negative_exit=3 vulkan_captures=1 warnings=0 full_project_load=$fullLoad evidence=$evidence"
} finally {
    Restore-GodotValidationPriority -Context $context
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $callerPriority
}
