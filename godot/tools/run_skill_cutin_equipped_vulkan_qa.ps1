param(
    [string]$GodotExe = '',
    [string]$ProjectPath = '',
    [Parameter(Mandatory = $true)][string]$OutputDirectory
)
$ErrorActionPreference = 'Stop'
if (-not $ProjectPath) { $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path }
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$oldCapture = $env:CUTIN_EQUIPPED_CAPTURE
$oldAppData = $env:APPDATA
$child = $null
$junctions = New-Object 'System.Collections.Generic.List[string]'
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Equipped skill cutin Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    $caller.Refresh()
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Caller demotion failed' }
    $resolved = Resolve-GodotConsolePath -GodotExe $GodotExe
    $engine = $resolved.Replace('_console.exe', '.exe')
    $token = 'cutin_equipped_visual_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputRoot = [IO.Path]::GetFullPath($OutputDirectory)
    $private = Join-Path $outputRoot ($token + '/project')
    New-Item -ItemType Directory -Path $private | Out-Null
    foreach ($directory in @('assets', 'scripts', 'scenes', 'shaders', 'tests', 'tools', 'addons')) {
        $source = Join-Path $ProjectPath $directory
        if (Test-Path -LiteralPath $source) {
            $link = Join-Path $private $directory
            New-Item -ItemType Junction -Path $link -Target $source | Out-Null
            $junctions.Add($link)
        }
    }
    New-Item -ItemType Directory -Path (Join-Path $private '.godot') | Out-Null
    $classCache = Join-Path $ProjectPath '.godot/global_script_class_cache.cfg'
    if (Test-Path -LiteralPath $classCache) { Copy-Item -LiteralPath $classCache -Destination (Join-Path $private '.godot/global_script_class_cache.cfg') }
    # This QA reads the isolated worktree's validated imported artifacts only.
    # It never starts an editor/import pass or links another worktree's cache.
    $importedLink = Join-Path $private '.godot/imported'
    New-Item -ItemType Junction -Path $importedLink -Target (Join-Path $ProjectPath '.godot/imported') | Out-Null
    $junctions.Add($importedLink)
    $config = [IO.File]::ReadAllText((Join-Path $ProjectPath 'project.godot'))
    $config = [regex]::Replace($config, '(?m)^config/(?:use_custom_user_dir|custom_user_dir_name)=.*\r?\n', '')
    $config = $config.Replace('[application]', "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=" + '"' + $token + '"')
    [IO.File]::WriteAllText((Join-Path $private 'project.godot'), $config, [Text.UTF8Encoding]::new($false))
    $log = Join-Path $outputRoot ($token + '.log')
    $env:CUTIN_EQUIPPED_CAPTURE = Join-Path $outputRoot ($token + '.png')
    $env:APPDATA = Join-Path $outputRoot ($token + '/userdata')
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    Assert-MeasurementLaneFree -OperationName 'Equipped cutin Vulkan child launch'
    $arguments = @('--path', ('"' + $private + '"'), '--windowed', '--resolution', '1334x750', '--rendering-driver', 'vulkan', '--log-file', ('"' + $log + '"'), '--script', 'res://tools/skill_cutin_equipped_vulkan_qa.gd')
    $child = Start-Process -FilePath $engine -ArgumentList $arguments -WindowStyle Hidden -PassThru
    $child.PriorityClass = 'BelowNormal'
    $child.Refresh()
    if ($child.PriorityClass -ne 'BelowNormal') { throw 'Owned child demotion failed' }
    Write-Output "CUTIN_VULKAN_CHILD pid=$($child.Id) priority=$($child.PriorityClass) log=$log"
    if (-not $child.WaitForExit(300000)) {
        Stop-Process -Id $child.Id -Force
        throw 'Owned cutin Vulkan child timed out'
    }
    $child.Refresh()
    $code = $child.ExitCode
    $body = [IO.File]::ReadAllText($log)
    $errors = @($body -split '\r?\n' | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    $report = [pscustomobject]@{exit=$code; pid=$child.Id; log=$log; capture=$env:CUTIN_EQUIPPED_CAPTURE; serious_errors=$errors.Count}
    $report | ConvertTo-Json | Set-Content -LiteralPath ($log + '.json') -Encoding UTF8
    $report | ConvertTo-Json -Compress | Write-Output
    if ($code -ne 0 -or $errors.Count -gt 0 -or $body -notmatch 'CUTIN_VULKAN_CHECKS assertions=\d+ failures=\[\]') { throw 'Equipped cutin Vulkan QA failed; inspect private log' }
    Write-Output 'Equipped cutin Vulkan QA passed. exit=0'
} finally {
    # Detach the links only. Left in place, a later recursive delete of the
    # output folder would delete the linked project's own assets and scripts.
    if ($null -eq $child -or $child.HasExited) {
        foreach ($link in $junctions) {
            try {
                $item = Get-Item -LiteralPath $link -Force -ErrorAction Stop
                if ($item.LinkType -eq 'Junction') { [IO.Directory]::Delete($link, $false) }
            } catch {
                Write-Warning ('Junction detach failed: ' + $link + ' ' + $_.Exception.Message)
            }
        }
    } elseif ($junctions.Count -gt 0) {
        Write-Warning ('Owned child still running; junctions left under ' + (Split-Path -Parent $junctions[0]))
    }
    $env:CUTIN_EQUIPPED_CAPTURE = $oldCapture
    $env:APPDATA = $oldAppData
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $originalPriority
    $caller.Refresh()
    if ($caller.PriorityClass -ne $originalPriority) { throw 'Caller priority restoration failed' }
}
