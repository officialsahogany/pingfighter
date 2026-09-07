[CmdletBinding()]
param(
    [string]$GodotExe = ""
)

$ErrorActionPreference = "Stop"

$productionTool = Join-Path $PSScriptRoot "verify_committed_symbol_integrity.ps1"
$scannerSource = Join-Path $PSScriptRoot "gd_warning_scan.gd"
foreach ($requiredPath in @($productionTool, $scannerSource)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Missing committed-symbol-integrity test dependency: $requiredPath"
    }
}

$tempBase = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
$fixtureRoot = Join-Path $tempBase ("bosspong-symbol-integrity-fixture-{0}-{1}" -f $PID, [Guid]::NewGuid().ToString("N"))
$utf8NoBom = [Text.UTF8Encoding]::new($false)
$shellPath = (Get-Process -Id $PID).Path

function Write-FixtureFile {
    param(
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$Content
    )

    $absolutePath = Join-Path $fixtureRoot $RelativePath
    $parent = Split-Path -Parent $absolutePath
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    [IO.File]::WriteAllText($absolutePath, $Content.Replace("`r`n", "`n"), $utf8NoBom)
}

function Invoke-FixtureGit {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = @(& git -c "safe.directory=$($fixtureRoot.Replace('\', '/'))" -C $fixtureRoot @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    if ($exitCode -ne 0) {
        throw "fixture git $($Arguments -join ' ') failed:`n$(($output | Out-String).Trim())"
    }
    return @($output | ForEach-Object { $_.ToString() })
}

function Commit-Fixture {
    param([Parameter(Mandatory = $true)][string]$Message)

    Invoke-FixtureGit -Arguments @("add", "--", "godot") | Out-Null
    Invoke-FixtureGit -Arguments @("-c", "user.name=R5F Fixture", "-c", "user.email=r5f-fixture@example.invalid", "commit", "--quiet", "-m", $Message) | Out-Null
}

function Invoke-GateLeg {
    param([switch]$Incremental)

    $arguments = @(
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $productionTool,
        "-RepoRoot", $fixtureRoot, "-Treeish", "HEAD", "-ChunkSize", "20"
    )
    if ($Incremental) {
        $arguments += @("-BaseTreeish", "HEAD^")
    }
    else {
        $arguments += "-Full"
    }
    if (-not [string]::IsNullOrWhiteSpace($GodotExe)) {
        $arguments += @("-GodotExe", $GodotExe)
    }
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = @(& $shellPath @arguments 2>&1 | ForEach-Object { $_.ToString() })
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    return [PSCustomObject]@{
        ExitCode = $exitCode
        Output = $output
        Text = ($output -join "`n")
    }
}

function Assert-Leg {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][object]$Result,
        [Parameter(Mandatory = $true)][int]$ExpectedExit,
        [string[]]$RequiredText = @()
    )

    if ($Result.ExitCode -ne $ExpectedExit) {
        throw "$Name expected exit $ExpectedExit but got $($Result.ExitCode):`n$($Result.Text)"
    }
    foreach ($needle in $RequiredText) {
        if ($Result.Text.IndexOf($needle, [StringComparison]::Ordinal) -lt 0) {
            throw "$Name did not report '$needle':`n$($Result.Text)"
        }
    }
    Write-Host ("LEG {0}: {1}" -f $Name, $(if ($ExpectedExit -eq 0) { "PASS" } else { "EXPECTED FAIL" }))
}

try {
    New-Item -ItemType Directory -Path $fixtureRoot -Force | Out-Null
    Invoke-FixtureGit -Arguments @("init", "--quiet") | Out-Null
    Invoke-FixtureGit -Arguments @("config", "core.autocrlf", "false") | Out-Null
    Write-FixtureFile -RelativePath "godot/project.godot" -Content @'
[application]
config/name="committed-symbol-integrity-fixture"

[autoload]
FixtureState="*res://scripts/autoload_state.gd"

[rendering]
renderer/rendering_method="gl_compatibility"
'@
    $scannerText = [IO.File]::ReadAllText($scannerSource)
    Write-FixtureFile -RelativePath "godot/tools/gd_warning_scan.gd" -Content $scannerText
    Write-FixtureFile -RelativePath "godot/scripts/owner.gd" -Content @'
extends RefCounted

static func present() -> void:
	pass
'@
    Write-FixtureFile -RelativePath "godot/scripts/autoload_state.gd" -Content @'
extends Node
class_name FixtureStateOwner

static func present() -> void:
	pass
'@
    Write-FixtureFile -RelativePath "godot/tests/caller.gd" -Content @'
extends SceneTree
const Owner = preload("res://scripts/owner.gd")

func _initialize() -> void:
	Owner.present()
	quit()
'@
    Write-FixtureFile -RelativePath "godot/tests/autoload_consumer.gd" -Content @'
extends RefCounted

func verify() -> void:
	var _state := FixtureState
	FixtureStateOwner.present()
'@
    Commit-Fixture -Message "fixture: valid owner and caller"

    $normal = Invoke-GateLeg
    Assert-Leg -Name "normal-tree" -Result $normal -ExpectedExit 0 -RequiredText @(
        "Committed symbol integrity guard: live_project=",
        "autoloads=1",
        "Committed symbol integrity gate passed."
    )

    $emptyIncludeScanner = $scannerText.Replace(
        'include_paths.append_array(_read_include_list(include_list_path))',
        'pass # fixture deliberately leaves the requested include list empty'
    )
    if ($emptyIncludeScanner -eq $scannerText) {
        throw "empty-include fixture could not patch the warning scanner"
    }
    Write-FixtureFile -RelativePath "godot/tools/gd_warning_scan.gd" -Content $emptyIncludeScanner
    Commit-Fixture -Message "fixture: empty scanner include list"
    $emptyInclude = Invoke-GateLeg -Incremental
    Assert-Leg -Name "empty-include-red" -Result $emptyInclude -ExpectedExit 1 -RequiredText @(
        "script-count mismatch",
        "expected 1"
    )

    Write-FixtureFile -RelativePath "godot/tools/gd_warning_scan.gd" -Content $scannerText
    Commit-Fixture -Message "fixture: restore scanner include list"

    [IO.File]::Delete((Join-Path $fixtureRoot "godot/scripts/owner.gd"))
    Commit-Fixture -Message "fixture: delete owner file"
    $missingOwnerFile = Invoke-GateLeg -Incremental
    Assert-Leg -Name "missing-owner-file-red" -Result $missingOwnerFile -ExpectedExit 1 -RequiredText @(
        "NEW godot/tests/caller.gd:2 [missing_script] res://scripts/owner.gd",
        "BASELINE_ENTRY godot/tests/caller.gd|2|missing_script|res://scripts/owner.gd"
    )

    Write-FixtureFile -RelativePath "godot/scripts/owner.gd" -Content @'
extends RefCounted

static func present() -> void:
	pass
'@
    Commit-Fixture -Message "fixture: restore owner file"

    Write-FixtureFile -RelativePath "godot/scripts/autoload_state.gd" -Content @'
extends Node
class_name FixtureStateOwner
'@
    Commit-Fixture -Message "fixture: remove autoload member"
    $autoloadConsumer = Invoke-GateLeg -Incremental
    Assert-Leg -Name "autoload-consumer-red" -Result $autoloadConsumer -ExpectedExit 1 -RequiredText @(
        "autoloads=1",
        "NEW godot/tests/autoload_consumer.gd:5"
    )

    Write-FixtureFile -RelativePath "godot/scripts/autoload_state.gd" -Content @'
extends Node
class_name FixtureStateOwner

static func present() -> void:
	pass
'@
    Commit-Fixture -Message "fixture: restore autoload member"

    Write-FixtureFile -RelativePath "godot/tests/caller.gd" -Content @'
extends SceneTree
const Owner = preload("res://scripts/owner.gd")

func _initialize() -> void:
	Owner.missing_owner()
	quit()
'@
    Commit-Fixture -Message "fixture: introduce ownerless call"
    $ownerless = Invoke-GateLeg
    Assert-Leg -Name "ownerless-call-red" -Result $ownerless -ExpectedExit 1 -RequiredText @(
        "NEW godot/tests/caller.gd:5 [static_function] missing_owner",
        "BASELINE_ENTRY godot/tests/caller.gd|5|static_function|missing_owner"
    )

    Write-FixtureFile -RelativePath "godot/tools/committed_symbol_integrity_baseline.txt" -Content @'
# owner=fixture reason=expected legacy ownerless call
godot/tests/caller.gd|5|static_function|missing_owner
'@
    Commit-Fixture -Message "fixture: allow known violation"
    $allowlisted = Invoke-GateLeg
    Assert-Leg -Name "allowlisted-green" -Result $allowlisted -ExpectedExit 0 -RequiredText @(
        "ALLOWED godot/tests/caller.gd:5 [static_function] missing_owner",
        "new=0"
    )

    Write-FixtureFile -RelativePath "godot/tests/caller.gd" -Content @'
extends SceneTree
const Owner = preload("res://scripts/owner.gd")

func _initialize() -> void:

	Owner.missing_owner()
	quit()
'@
    Commit-Fixture -Message "fixture: move allowlisted debt by one line"
    $lineDrift = Invoke-GateLeg -Incremental
    Assert-Leg -Name "baseline-line-drift-green" -Result $lineDrift -ExpectedExit 0 -RequiredText @(
        "DRIFT godot/tests/caller.gd:6 [static_function] missing_owner",
        "drift=1 new=0"
    )

    Write-FixtureFile -RelativePath "godot/tests/caller.gd" -Content @'
extends SceneTree
const Owner = preload("res://scripts/owner.gd")

func _initialize() -> void:

	Owner.missing_owner()
	Owner.missing_owner()
	quit()
'@
    Commit-Fixture -Message "fixture: add a second call to the allowlisted symbol"
    $duplicateSymbol = Invoke-GateLeg -Incremental
    Assert-Leg -Name "duplicate-symbol-new-red" -Result $duplicateSymbol -ExpectedExit 1 -RequiredText @(
        "DRIFT godot/tests/caller.gd:6 [static_function] missing_owner",
        "NEW godot/tests/caller.gd:7 [static_function] missing_owner"
    )

    Write-FixtureFile -RelativePath "godot/tests/caller.gd" -Content @'
extends SceneTree
const Owner = preload("res://scripts/owner.gd")

func _initialize() -> void:

	Owner.missing_owner()
	Owner.another_missing()
	quit()
'@
    Commit-Fixture -Message "fixture: add violation outside baseline"
    $newViolation = Invoke-GateLeg
    Assert-Leg -Name "new-violation-red" -Result $newViolation -ExpectedExit 1 -RequiredText @(
        "DRIFT godot/tests/caller.gd:6 [static_function] missing_owner",
        "NEW godot/tests/caller.gd:7 [static_function] another_missing"
    )

    Write-FixtureFile -RelativePath "godot/tools/committed_symbol_integrity_baseline.txt" -Content @'
# owner=fixture reason=expected legacy ownerless calls
godot/tests/caller.gd|6|static_function|missing_owner
godot/tests/caller.gd|7|static_function|another_missing
'@
    for ($index = 1; $index -le 51; $index++) {
        Write-FixtureFile -RelativePath ("godot/scripts/bulk/fixture_{0:D2}.txt" -f $index) -Content "bulk fixture $index`n"
    }
    Commit-Fixture -Message "fixture: narrow title with broad landing"
    $bulkWarning = Invoke-GateLeg -Incremental
    Assert-Leg -Name "bulk-warning" -Result $bulkWarning -ExpectedExit 0 -RequiredText @("[bulk-landing] review required")

    for ($index = 1; $index -le 51; $index++) {
        Write-FixtureFile -RelativePath ("godot/scripts/bulk/fixture_{0:D2}.txt" -f $index) -Content "acknowledged bulk fixture $index`n"
    }
    Commit-Fixture -Message "fixture: acknowledged broad landing [bulk-landing]"
    $bulkAcknowledged = Invoke-GateLeg -Incremental
    Assert-Leg -Name "bulk-marker" -Result $bulkAcknowledged -ExpectedExit 0 -RequiredText @("bulk_warnings=0")
    if ($bulkAcknowledged.Text.IndexOf("[bulk-landing] review required", [StringComparison]::Ordinal) -ge 0) {
        throw "bulk-marker emitted a warning despite the explicit marker:`n$($bulkAcknowledged.Text)"
    }

    # Only the consumer changes, but its dependency closure exceeds Windows'
    # native command line limit. Every late archive part must remain available.
    $archiveConsumer = [Collections.Generic.List[string]]::new()
    $archiveConsumer.Add('extends RefCounted')
    for ($index = 0; $index -lt 400; $index++) {
        $name = 'dependency_{0:D3}_with_a_long_archive_path_for_windows_native_command_limits.gd' -f $index
        $path = "godot/scripts/archive_closure/$name"
        Write-FixtureFile -RelativePath $path -Content "extends RefCounted`nstatic func present() -> void:`n`tpass`n"
        $archiveConsumer.Add(('const Dependency{0:D3} = preload("res://scripts/archive_closure/{1}")' -f $index, $name))
    }
    $archiveConsumer.Add("`nfunc verify() -> void:`n`tDependency399.present()`n")
    $archiveConsumerText = $archiveConsumer -join "`n"
    Write-FixtureFile -RelativePath 'godot/tests/archive_consumer.gd' -Content $archiveConsumerText
    Commit-Fixture -Message 'fixture: prepare a large unchanged dependency closure [bulk-landing]'
    Write-FixtureFile -RelativePath 'godot/tests/archive_consumer.gd' -Content ($archiveConsumerText + "# select this consumer`n")
    Commit-Fixture -Message 'fixture: select a consumer with a long archive argument list'
    $longArchive = Invoke-GateLeg -Incremental
    Assert-Leg -Name 'long-archive-closure-green' -Result $longArchive -ExpectedExit 0 -RequiredText @(
        'mode=incremental scripts=1/', 'Committed symbol integrity gate passed.'
    )
    if ($longArchive.Text -notmatch 'Committed symbol archive: batches=([0-9]+)' -or [int]$Matches[1] -lt 2) {
        throw 'Long archive fixture did not exercise multiple archive parts.'
    }
    Write-FixtureFile -RelativePath 'godot/tests/archive_consumer.gd' -Content $archiveConsumerText.Replace('Dependency399.present()', 'Dependency399.missing_archive_member()')
    Commit-Fixture -Message 'fixture: reject a missing member in the last archive dependency'
    $longArchiveRed = Invoke-GateLeg -Incremental
    Assert-Leg -Name 'long-archive-last-dependency-red' -Result $longArchiveRed -ExpectedExit 1 -RequiredText @(
        'NEW godot/tests/archive_consumer.gd:', '[static_function] missing_archive_member'
    )

    Write-Host "Committed symbol integrity gate regression: ok"
}
finally {
    if (Test-Path -LiteralPath $fixtureRoot) {
        $fixtureFull = [IO.Path]::GetFullPath($fixtureRoot)
        $expectedPrefix = $tempBase + [IO.Path]::DirectorySeparatorChar + "bosspong-symbol-integrity-fixture-"
        if (-not $fixtureFull.StartsWith($expectedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to clean unexpected fixture path: $fixtureFull"
        }
        Remove-Item -LiteralPath $fixtureFull -Recurse -Force
    }
}
