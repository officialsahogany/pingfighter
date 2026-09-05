param(
    [Parameter(Mandatory=$true)][string]$ProjectPath,
    [string]$GodotExe='',
    [string]$ReversePatch='',
    [ValidateSet('commit','components','observer','attribution')][string]$Matrix='commit',
    [Alias('Repeat')][ValidateRange(1,20)][int]$AttributionRuns=1,
    [ValidateRange(0,120)][double]$DwellSeconds=1,
    [ValidateSet('smasher','viper')][string]$Character='smasher',
    [switch]$DisableH,
    [ValidateSet('keep','transition_off','sized_textures_off','consumer_scripts_off','logo_cache_off')][string]$HRev2Variant='keep',
    [ValidateSet('keep','result_subthreads','script_subthreads_off','early_scripts_off','early_audio_off','ready_work_off','audio_harvest_batch_off')][string]$HRev1Variant='keep',
    [string]$ShaderSeedPath='',
    [switch]$RenderBreakdown,
    [switch]$StopAtWarmup,
    [ValidateRange(0,43200)][int]$WaitSeconds=0
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$GodotExe=Resolve-GodotConsolePath -GodotExe $GodotExe
$runner=Join-Path $PSScriptRoot 'run_stutter_g_probe.ps1'
$shell=(Get-Process -Id $PID).Path
$projectRoot=[IO.Path]::GetFullPath($ProjectPath).TrimEnd('\','/')
$repoRoot=Split-Path $projectRoot -Parent
if ($repoRoot -notlike 'D:\codex_tmp\bosspong_g_gate_*') { throw 'Matrix mutations require the dedicated G gate checkout' }
if ($Matrix -eq 'commit' -and [string]::IsNullOrWhiteSpace($ReversePatch)) { throw 'Commit matrix requires a reviewed reverse patch' }
$matrixRoot=Join-Path $projectRoot ('.godot/codex_captures/stutter_g_matrix_'+$PID+'_'+[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
New-Item -ItemType Directory -Path $matrixRoot -Force | Out-Null
$reversed=$false
$mutex=New-Object Threading.Mutex($false,'Local\BosspongStutterGMeasurement')
$acquired=$mutex.WaitOne(0)
if (-not $acquired) { throw 'Another G measurement matrix already owns the machine lane' }
try {
    & $shell -NoProfile -File $runner -ProjectPath $projectRoot -GodotExe $GodotExe -PreflightOnly -WaitSeconds $WaitSeconds
    if ($LASTEXITCODE -ne 0) { throw 'G matrix waiting: companion Godot or F harness exists; no source/cache mutation performed' }
    $shaderPath=[IO.Path]::GetFullPath((Join-Path $projectRoot '.godot/shader_cache'))
    $shaderSeed=Join-Path $matrixRoot 'shader_seed'
    if (-not [string]::IsNullOrWhiteSpace($ShaderSeedPath)) {
        $sharedSeed=[IO.Path]::GetFullPath($ShaderSeedPath)
        if (-not (Test-Path -LiteralPath $sharedSeed -PathType Container)) { throw 'Shared shader seed is missing' }
        Copy-Item -LiteralPath $sharedSeed -Destination $shaderSeed -Recurse
    } elseif (Test-Path -LiteralPath $shaderPath) {
        Copy-Item -LiteralPath $shaderPath -Destination $shaderSeed -Recurse
    }
    $cacheManifest=@(Get-ChildItem -LiteralPath (Join-Path $projectRoot '.godot/imported') -File | Sort-Object Name | ForEach-Object { '{0}|{1}|{2}' -f $_.Name,$_.Length,$_.LastWriteTimeUtc.Ticks })
    $cacheManifest | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $matrixRoot 'imported_before.tsv')
    $legs=@()
    $order=@('removed','keep','keep','removed','removed','keep')
    switch($Matrix) {
        'commit' { foreach($state in $order){$legs+=@{build=$state;variant='keep';observer='all';diagnostics=$false}} }
        'components' {
            foreach($component in @('pacing_off','batch_off','lookahead_off')) {
                foreach($state in $order){$legs+=@{build='keep';variant=$(if($state -eq 'removed'){$component}else{'keep'});observer='all';diagnostics=$false}}
            }
        }
        'observer' { foreach($observer in @('all','perf','off','off','perf','all')){$legs+=@{build='keep';variant='keep';observer=$observer;diagnostics=$false}} }
        'attribution' { for($repeat=0;$repeat -lt $AttributionRuns;$repeat++){$legs+=@{build='keep';variant='keep';observer='all';diagnostics=$true}} }
    }
    $results=@()
    $ordinal=0
    foreach($leg in $legs) {
        $ordinal++
        & $shell -NoProfile -File $runner -ProjectPath $projectRoot -GodotExe $GodotExe -PreflightOnly -WaitSeconds $WaitSeconds
        if($LASTEXITCODE -ne 0){throw 'Companion appeared between legs; no new measurement launched'}
        # Exact in-gate cache target check before recursive deletion. The seed
        # remains outside shader_cache, and only this task owns either path.
        if($shaderPath -ne ($projectRoot+'\.godot\shader_cache')){throw 'Shader target containment failed'}
        if(Test-Path -LiteralPath $shaderPath){Remove-Item -LiteralPath $shaderPath -Recurse -Force}
        if(Test-Path -LiteralPath $shaderSeed){Copy-Item -LiteralPath $shaderSeed -Destination $shaderPath -Recurse}
        if($leg.build -eq 'removed') {
            & git -c "safe.directory=$repoRoot" -C $repoRoot apply --check $ReversePatch
            if($LASTEXITCODE -ne 0){throw 'Reviewed E reverse patch no longer matches the gate'}
            & git -c "safe.directory=$repoRoot" -C $repoRoot apply $ReversePatch
            if($LASTEXITCODE -ne 0){throw 'E reverse patch failed'}
            $reversed=$true
        }
        try {
            $legArgs=@('-NoProfile','-File',$runner,'-ProjectPath',$projectRoot,'-GodotExe',$GodotExe,'-Variant',$leg.variant,'-Observer',$leg.observer,'-WaitSeconds',$WaitSeconds)
            $legArgs+=@('-DwellSeconds',$DwellSeconds.ToString([Globalization.CultureInfo]::InvariantCulture),'-Character',$Character)
            if($DisableH){$legArgs+='-DisableH'}
            $legArgs+=@('-HRev1Variant',$HRev1Variant)
            $legArgs+=@('-HRev2Variant',$HRev2Variant)
            if($leg.diagnostics){$legArgs+='-Diagnostics'}
            if($RenderBreakdown){$legArgs+='-RenderBreakdown'}
            if($StopAtWarmup){$legArgs+='-StopAtWarmup'}
            # Windows PowerShell 5.1: a native child's stderr under 2>&1 becomes ErrorRecords and,
            # with ErrorActionPreference=Stop, the first stderr line aborts the matrix before the leg
            # exit code is read. Capture with Continue and flatten records to text; the exit code decides.
            $previousEap=$ErrorActionPreference
            $ErrorActionPreference='Continue'
            try {
                $legOutput=@(& $shell @legArgs 2>&1 | ForEach-Object { if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.ToString() } else { [string]$_ } })
                $legExit=$LASTEXITCODE
            } finally {
                $ErrorActionPreference=$previousEap
            }
            $legOutput | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $matrixRoot ('leg_{0:00}.log' -f $ordinal))
            $results+=@{ordinal=$ordinal;leg=$leg;wrapper_exit=$legExit;terminal=[string]($legOutput | Select-Object -Last 1)}
            $results | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $matrixRoot 'matrix.json')
            if($legExit -ne 0){throw "Leg $ordinal rejected: wrapper exit $legExit"}
        } finally {
            if($reversed){
                & git -c "safe.directory=$repoRoot" -C $repoRoot apply --reverse $ReversePatch
                if($LASTEXITCODE -ne 0){throw 'Failed to restore reviewed keep build; preserve gate for inspection'}
                $reversed=$false
            }
        }
        $cacheAfter=@(Get-ChildItem -LiteralPath (Join-Path $projectRoot '.godot/imported') -File | Sort-Object Name | ForEach-Object { '{0}|{1}|{2}' -f $_.Name,$_.Length,$_.LastWriteTimeUtc.Ticks })
        if(Compare-Object $cacheManifest $cacheAfter){throw 'Imported cache changed during matrix; causal comparison invalid'}
    }
    Write-Output "STUTTER_G_MATRIX_COLLECTED exit=0 matrix=$Matrix legs=$ordinal acceptance=diagnostic_only output=$matrixRoot"
} finally {
    if($acquired){$mutex.ReleaseMutex()}
    $mutex.Dispose()
}
