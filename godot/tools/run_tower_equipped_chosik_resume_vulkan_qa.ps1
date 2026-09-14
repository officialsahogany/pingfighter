param(
    [string]$GodotExe='',
    [string]$ProjectPath='',
    [Parameter(Mandatory=$true)][string]$InputSlot,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [ValidateRange(0,1)][int]$Ember=0,
    [switch]$OmitEquipped
)
$ErrorActionPreference='Stop'
if (-not $ProjectPath) { $ProjectPath=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path }
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context=$null
$caller=[Diagnostics.Process]::GetCurrentProcess()
$oldPriority=$caller.PriorityClass
$oldEmber=$env:TOWER_ASCENT_EMBER_RULES
$oldSlot=$env:S12_INPUT_SLOT
$oldCapture=$env:S12_CAPTURE
$oldOmit=$env:S12_VISUAL_OMIT_EQUIPPED
try {
    $context=Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'S12 equipped Chosik Vulkan resume' -AllowDuringPlay
    $caller.PriorityClass='BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Caller demotion failed' }
    $slotPath=[IO.Path]::GetFullPath($InputSlot)
    $privateParent=Split-Path $slotPath -Parent
    if ((Split-Path $privateParent -Leaf) -notlike 'tower_s12_*' -or -not (Test-Path -LiteralPath $slotPath -PathType Leaf)) { throw 'Only an S12 private writer slot is accepted' }
    $resolved=Resolve-GodotConsolePath -GodotExe $GodotExe
    $engine=$resolved.Replace('_console.exe','.exe')
    $token='tower_s12_visual_{0}_{1}' -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $private=Join-Path $env:LOCALAPPDATA ($token+'/project')
    New-Item -ItemType Directory -Path $private | Out-Null
    foreach ($directory in @('assets','scripts','scenes','shaders','tests','tools','addons')) {
        $source=Join-Path $ProjectPath $directory
        if (Test-Path -LiteralPath $source) { New-Item -ItemType Junction -Path (Join-Path $private $directory) -Target $source | Out-Null }
    }
    New-Item -ItemType Directory -Path (Join-Path $private '.godot') | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $private '.godot/imported') -Target (Join-Path $ProjectPath '.godot/imported') | Out-Null
    $config=[IO.File]::ReadAllText((Join-Path $ProjectPath 'project.godot'))
    $config=[regex]::Replace($config,'(?m)^config/(?:use_custom_user_dir|custom_user_dir_name)=.*\r?\n','')
    $config=$config.Replace('[application]',"[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name="+ '"' +$token+ '"')
    [IO.File]::WriteAllText((Join-Path $private 'project.godot'),$config,[Text.UTF8Encoding]::new($false))
    New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
    $log=Join-Path $OutputDirectory ($token+'.log')
    $env:TOWER_ASCENT_EMBER_RULES=[string]$Ember
    $env:S12_INPUT_SLOT=$slotPath
    $env:S12_CAPTURE=Join-Path $OutputDirectory ($token+'.png')
    $env:S12_VISUAL_OMIT_EQUIPPED=if ($OmitEquipped) { '1' } else { '' }
    Assert-MeasurementLaneFree -OperationName 'S12 Vulkan child launch'
    $arguments=@('--path',('"'+$private+'"'),'--windowed','--resolution','2020x1246','--rendering-driver','vulkan','--log-file',('"'+$log+'"'),'--script','res://tools/tower_equipped_chosik_resume_vulkan_qa.gd')
    $child=Start-Process -FilePath $engine -ArgumentList $arguments -WindowStyle Hidden -PassThru
    $child.PriorityClass='BelowNormal'
    if ($child.PriorityClass -ne 'BelowNormal') { throw 'Owned child demotion failed' }
    Write-Output "S12_VULKAN_CHILD pid=$($child.Id) priority=$($child.PriorityClass) log=$log"
    if (-not $child.WaitForExit(300000)) {
        Stop-Process -Id $child.Id -Force
        throw 'Owned S12 Vulkan child timed out'
    }
    $code=$child.ExitCode
    $body=[IO.File]::ReadAllText($log)
    $errors=@($body -split '\r?\n' | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    $report=[pscustomobject]@{exit=$code;ember=$Ember;pid=$child.Id;input_slot=$slotPath;log=$log;capture=$env:S12_CAPTURE;serious_errors=$errors.Count}
    $report | ConvertTo-Json | Set-Content -LiteralPath ($log+'.json') -Encoding UTF8
    $report | ConvertTo-Json -Compress | Write-Output
    if ($code -ne 0 -or $errors.Count -gt 0 -or $body -notmatch 'S12_VULKAN_CHECKS assertions=\d+ failures=\[\]') { throw 'S12 Vulkan resume failed; inspect private log' }
    Write-Output 'S12 equipped Chosik Vulkan resume QA passed. exit=0'
} finally {
    $env:TOWER_ASCENT_EMBER_RULES=$oldEmber
    $env:S12_INPUT_SLOT=$oldSlot
    $env:S12_CAPTURE=$oldCapture
    $env:S12_VISUAL_OMIT_EQUIPPED=$oldOmit
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass=$oldPriority
    if ($caller.PriorityClass -ne $oldPriority) { throw 'Caller priority restoration failed' }
}
