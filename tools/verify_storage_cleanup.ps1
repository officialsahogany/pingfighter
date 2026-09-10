$ErrorActionPreference = 'Stop'
$root = Join-Path $env:TEMP ('storage-cleanup-fixture-' + [guid]::NewGuid().ToString('N'))
$repo = Join-Path $root 'repo'
$project = Join-Path $repo 'godot'
$cache = Join-Path $project '.godot\imported'
$donor = Join-Path $root 'donor'
$manifest = Join-Path $root 'manifest.json'
$base = 'fixture.png-0123456789abcdef0123456789abcdef'
$stale = Join-Path $cache "$base.ctex"
$current = Join-Path $cache "$base.bptc.ctex"
$asset = Join-Path $project 'fixture.png'
$sidecar = "$asset.import"
New-Item -ItemType Directory -Force -Path $cache, $donor | Out-Null
Set-Content -LiteralPath (Join-Path $project 'project.godot') -Value 'config_version=5' -Encoding ASCII
Set-Content -LiteralPath $asset -Value 'source-data' -Encoding ASCII
$importText = '[remap] path="res://.godot/imported/' + $base + '.bptc.ctex"'
Set-Content -LiteralPath $sidecar -Value $importText -Encoding ASCII
foreach ($path in @($stale, $current, (Join-Path $donor "$base.ctex"))) {
    Set-Content -LiteralPath $path -Value 'cache-data' -Encoding ASCII
    (Get-Item -LiteralPath $path).LastWriteTimeUtc = [datetime]::UtcNow.AddHours(-2)
}
& git -C $repo init --quiet
& git -C $repo add -- godot/project.godot godot/fixture.png godot/fixture.png.import
& git -C $repo -c user.name=Fixture -c user.email=fixture@example.invalid -c core.hooksPath=NUL commit --quiet -m Fixture
if ($LASTEXITCODE -ne 0) { throw 'Fixture Git initialization failed' }
$linkedSources = Join-Path $project 'linked-sources'
New-Item -ItemType Junction -Path $linkedSources -Target $donor | Out-Null
try {
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        & py -3 (Join-Path $PSScriptRoot 'audit_godot_cache.py') --project $project --donor $donor --manifest $manifest 2> (Join-Path $root 'linked-audit-red.log')
        $linkedExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previousPreference }
    if ($linkedExit -eq 0 -or -not (Test-Path $stale) -or
        (Get-Content -LiteralPath (Join-Path $root 'linked-audit-red.log') -Raw) -notmatch 'Reparse point rejected') { throw 'Linked source folder was not rejected safely' }
}
finally {
    # Delete just the fixture junction, never recurse into its donor target.
    if ([IO.Path]::GetDirectoryName($linkedSources) -ne [IO.Path]::GetFullPath($project) -or
        ((Get-Item -LiteralPath $linkedSources -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0) { throw 'Fixture junction boundary changed' }
    [IO.Directory]::Delete($linkedSources)
}
& py -3 (Join-Path $PSScriptRoot 'audit_godot_cache.py') --project $project --donor $donor --manifest $manifest
if ($LASTEXITCODE -ne 0) { throw 'Fixture audit failed' }
$cleaner = Join-Path $PSScriptRoot 'clear_verified_godot_cache.ps1'
& $cleaner -ProjectPath $project -Manifest $manifest
if (-not (Test-Path $stale)) { throw 'Preview deleted a file' }
function Get-CimInstance {
    param($ClassName, $Filter)
    [pscustomobject]@{ProcessId=424242;CommandLine=('Godot --path "' + $project + '"')}
}
$rejected = $false
try { & $cleaner -ProjectPath $project -Manifest $manifest -Apply }
catch { $rejected = $_.Exception.Message -match 'active Godot process' }
finally { Remove-Item Function:\Get-CimInstance }
if (-not $rejected -or -not (Test-Path $stale)) { throw 'Active engine did not protect cache' }
$originalManifest = Get-Content -LiteralPath $manifest -Raw
$bad = $originalManifest | ConvertFrom-Json
$bad.files[0].path = Join-Path $root 'outside.txt'
$bad | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifest -Encoding UTF8
$rejected = $false
try { & $cleaner -ProjectPath $project -Manifest $manifest -Apply }
catch { $rejected = $_.Exception.Message -match 'escapes cache' }
if (-not $rejected -or -not (Test-Path $stale)) { throw 'Escaped manifest was not rejected safely' }
Set-Content -LiteralPath $manifest -Value $originalManifest -Encoding UTF8
Add-Content -LiteralPath $sidecar -Value ('path.other="res://.godot/imported/' + $base + '.ctex"') -Encoding ASCII
$rejected = $false
try { & $cleaner -ProjectPath $project -Manifest $manifest -Apply }
catch { $rejected = $_.Exception.Message -match 'Reference revalidation failed' }
if (-not $rejected -or -not (Test-Path $stale)) { throw 'New reference did not protect cache' }
Set-Content -LiteralPath $sidecar -Value $importText -Encoding ASCII
# 재검증 명령이 아예 실행되지 못한 경우에도 삭제가 막혀야 한다. 이전에는
# $LASTEXITCODE 가 직전 성공값 0 을 유지해 관문이 조용히 통과했다.
$env:STORAGE_CLEANUP_REVALIDATION_LAUNCH_FAILURE_FIXTURE = '1'
$rejected = $false
try { & $cleaner -ProjectPath $project -Manifest $manifest -Apply }
catch { $rejected = $_.Exception.Message -match 'Reference revalidation did not run' }
finally { Remove-Item Env:\STORAGE_CLEANUP_REVALIDATION_LAUNCH_FAILURE_FIXTURE }
if (-not $rejected -or -not (Test-Path $stale)) { throw 'Unlaunched revalidation did not protect cache' }
Set-Content -LiteralPath (Join-Path $donor "$base.ctex") -Value 'changed-donor' -Encoding ASCII
$rejected = $false
try { & $cleaner -ProjectPath $project -Manifest $manifest -Apply }
catch { $rejected = $_.Exception.Message -match 'Candidate/recovery changed' }
if (-not $rejected -or -not (Test-Path $stale)) { throw 'Changed recovery copy was accepted' }
Set-Content -LiteralPath (Join-Path $donor "$base.ctex") -Value 'cache-data' -Encoding ASCII
& $cleaner -ProjectPath $project -Manifest $manifest -Apply
if ((Test-Path $stale) -or -not (Test-Path $current) -or -not (Test-Path $asset)) { throw 'Exact cache cleanup failed' }
Write-Output "storage cleanup: ok (preview, path escape, new reference, changed donor, exact apply) root=$root"
