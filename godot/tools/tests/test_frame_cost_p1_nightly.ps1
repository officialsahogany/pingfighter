param([string]$EvidenceRoot=(Join-Path $env:TEMP ('p1_rev1_'+[guid]::NewGuid().ToString('N'))))
$ErrorActionPreference='Stop'
$toolRoot=Split-Path $PSScriptRoot -Parent
$repoRoot=Split-Path (Split-Path $toolRoot -Parent) -Parent
[void][IO.Directory]::CreateDirectory($EvidenceRoot)
Start-Transcript -Path (Join-Path $EvidenceRoot 'seal.log') | Out-Null
function Assert-P1($Condition, [string]$Message) { if(-not $Condition){throw $Message} }
function Read-P1Ast([string]$Path) {
    $tokens=$null; $errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile($Path,[ref]$tokens,[ref]$errors)
    Assert-P1 ($errors.Count -eq 0) "Parse failed: $Path $errors"
    return $ast
}
try {
    . (Join-Path $toolRoot 'nightly_smoke_result_policy.ps1')
    . (Join-Path $toolRoot 'nightly_frame_cost_p1.ps1')
    $nightly=Read-P1Ast (Join-Path $toolRoot 'run_nightly_smoke.ps1')
    $checkpoint=$nightly.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Set-NightlyIncompleteCheckpoint'},$true)
    . ([scriptblock]::Create($checkpoint.Extent.Text))
    $main=$nightly.EndBlock.Statements | Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]} | Select-Object -Last 1
    $statements=@($main.Body.Statements)
    $first=0
    while($statements[$first].Extent.Text -ne '$stage = "frame-cost-p1"'){$first++}
    $nightlyTail=[scriptblock]::Create(($statements[$first..($statements.Count-1)].Extent.Text -join "`n"))
    # Execute the actual nightly P1 + load + smoke tail. Only external commands
    # and unrelated sub-suites are fixtures; no real manager or GPU is invoked.
    function Write-NightlyLog([string]$Message){Write-Host $Message}
    function Invoke-Sub([string]$Name,[scriptblock]$Body){
        if($Name -eq 'headless load check' -or $Name -like 'full smoke suite*'){$script:remaining++}
        return 0
    }
    function Get-CimInstance {
        param($ClassName,$Filter)
        if($script:processFixture){return $script:processFixture}
        [pscustomobject]@{ProcessId=$PID; ParentProcessId=0; CreationDate=[datetime]'2026-09-11T00:00:00Z';Name='powershell.exe';CommandLine='-File run_nightly_smoke.ps1'}
    }
    # Command dispatcher replacement remains in the caller scope even when
    # nightly dot-sources the production helper again.
    $mockCommand={
        param([string]$Operation,[hashtable]$Context)
        $flag=Join-Path $Context.Root 'fixture_lane.flag'
        $owner=Join-Path $Context.Root 'lane_owner.json'
        switch($Operation){
            acquire {
                $script:acquires++
                Assert-P1 ((Split-Path $Context.Gate -Leaf) -eq 'nightly_frame_cost_p1.ps1') 'Wrong nightly admission adapter'
                if($script:scenario -eq 'busy') {Set-Content -LiteralPath $flag foreign;return 3}
                $token=[guid]::NewGuid().ToString('N')
                Set-Content -LiteralPath $flag $token
                @{tag=$Context.Tag;token=$token} | ConvertTo-Json | Set-Content -LiteralPath $owner
                return 0
            }
            freeze {
                if($script:scenario -eq 'config_failure'){return 1}
                @{repository=(Split-Path $Context.Project -Parent)} | ConvertTo-Json | Set-Content -LiteralPath $Context.Receipt
                return 0
            }
            leg {
                $script:legs++
                $config=Get-Content -Raw -LiteralPath $env:PINGFIGHTER_P1_RUN_CONFIG | ConvertFrom-Json
                foreach($field in @('source_receipt','evidence_root','contract_path','tag','project_path')){
                    Assert-P1 ([bool]$config.$field) "Missing config: $field"
                }
                Assert-P1 ($config.project_path -eq $Context.Project) 'Wrong project'
                Assert-P1 (Test-Path -LiteralPath $config.source_receipt) 'No frozen source'
                if($script:scenario -eq 'leg_throw'){throw 'fixture leg exception'}
                if($script:scenario -eq 'leg_blocked'){return 2}
                if($script:scenario -eq 'red'){
                    & py -3 (Join-Path $toolRoot 'tests/test_frame_cost_p1.py') --reverse-fixture | Out-Host
                    return $LASTEXITCODE
                }
                return 0
            }
            release {
                $script:releases++
                if($script:scenario -eq 'release_failure'){return 1}
                $receipt=Get-Content -Raw -LiteralPath $owner | ConvertFrom-Json
                Assert-P1 ((Get-Content -Raw -LiteralPath $flag).Trim() -eq $receipt.token) 'Foreign fixture token'
                Remove-Item -LiteralPath $flag
                return 0
            }
        }
    }
    # AST tail contains the production dot-source. A task-local helper copy
    # appends our command override; its lane paths exist only below EvidenceRoot.
    $fixtureProject=Join-Path $EvidenceRoot 'project'
    $fixtureTools=Join-Path $fixtureProject 'tools'
    [void][IO.Directory]::CreateDirectory($fixtureTools)
    $helper=Get-Content -Raw -LiteralPath (Join-Path $toolRoot 'nightly_frame_cost_p1.ps1')
    $fixtureContract=Join-Path $EvidenceRoot 'contract.json'
    Set-Content -LiteralPath $fixtureContract '{}'
    $helper=$helper.Replace("D:\tmp\stutter_audit_0902\m3_loadout_20260910\m3_preregistered_before_measurement.json",$fixtureContract)
    $helper+="`nfunction Invoke-P1NightlyCommand {`n"+$mockCommand.ToString()+"`n}`n"
    Set-Content -LiteralPath (Join-Path $fixtureTools 'nightly_frame_cost_p1.ps1') $helper -Encoding UTF8
    $started=Get-Date; $Source='live'; $headForSummary='fixture'; $SmokeSubset=@()
    $runProjectPath=$fixtureProject; $runTools=$fixtureTools; $godot='never-launched'
    foreach($case in @(
        @('busy',2,0,0),@('free',0,1,1),@('red',1,1,1),@('config_failure',2,0,1),
        @('leg_blocked',2,1,1),@('leg_throw',1,1,1),@('release_failure',1,1,1))) {
        $script:scenario=$case[0]; $script:legs=0;$script:releases=0;$script:acquires=0;$script:remaining=0
        $LogDir=Join-Path $EvidenceRoot $scenario
        [void][IO.Directory]::CreateDirectory($LogDir)
        $logPath=Join-Path $LogDir 'nightly.log';$lastResultPath=Join-Path $LogDir 'LAST_RESULT.txt'
        $code=0;$result='INCOMPLETE';$stage='fixture'
        . $nightlyTail
        Assert-P1 ($code -eq $case[1]) "Wrong nightly exit for $scenario : $code"
        Assert-P1 ($legs -eq $case[2] -and $releases -eq $case[3]) "Wrong leg/release counts: $scenario"
        Assert-P1 ($remaining -eq 2) "Remaining nightly steps did not run: $scenario"
        if($code -eq 2){
            Assert-P1 ($result -eq 'INCOMPLETE') 'BLOCKED became PASS/FAIL'
            Assert-P1 ((Get-Content -Raw -LiteralPath $lastResultPath) -match 'RESULT=INCOMPLETE STAGE=frame-cost-p1-blocked') 'Checkpoint lost'
        }
        $owners=@(Get-ChildItem -LiteralPath $LogDir -Recurse -Filter lane_owner.json)
        $flags=@(Get-ChildItem -LiteralPath $LogDir -Recurse -Filter fixture_lane.flag)
        $expectedOwners=if($scenario -eq 'release_failure'){1}else{0}
        $expectedFlags=if($scenario -in @('busy','release_failure')){1}else{0}
        Assert-P1 ($owners.Count -eq $expectedOwners -and $flags.Count -eq $expectedFlags) "Cleanup counts wrong: $scenario"
        Write-Host "P1_NIGHTLY_FIXTURE case=$scenario exit=$code legs=$legs releases=$releases remaining=$remaining flags=$($flags.Count) owners=$($owners.Count) result=$result"
    }
    # Verify self-host admission and its negative legs without any OS lane I/O.
    $savedPid=$env:PINGFIGHTER_P1_NIGHTLY_PID;$savedStart=$env:PINGFIGHTER_P1_NIGHTLY_STARTED
    try {
        $script:processFixture=@([pscustomobject]@{ProcessId=$PID;ParentProcessId=0;CreationDate=[datetime]'2026-09-11T00:00:00Z';Name='powershell.exe';CommandLine='-File C:\repo\run_nightly_smoke.ps1'})
        $env:PINGFIGHTER_P1_NIGHTLY_PID="$PID"
        $env:PINGFIGHTER_P1_NIGHTLY_STARTED=$processFixture[0].CreationDate.ToUniversalTime().Ticks.ToString()
        Assert-P1 (Get-F4NightlyMeasurementGate).allowed 'Self host blocked'
        $script:processFixture+=[pscustomobject]@{ProcessId=999999;ParentProcessId=0;CreationDate=Get-Date;Name='powershell.exe';CommandLine='-File C:\other\run_nightly_smoke.ps1'}
        Assert-P1 (-not (Get-F4NightlyMeasurementGate).allowed) 'Foreign nightly admitted'
        $script:processFixture=@($script:processFixture[0]);$env:PINGFIGHTER_P1_NIGHTLY_STARTED='0'
        Assert-P1 (-not (Get-F4NightlyMeasurementGate).allowed) 'PID reuse admitted'
        Write-Host 'P1_NIGHTLY_OWNER_FIXTURE self_allowed=1 foreign_allowed=0 reused_pid_allowed=0'
    } finally {$script:processFixture=$null;$env:PINGFIGHTER_P1_NIGHTLY_PID=$savedPid;$env:PINGFIGHTER_P1_NIGHTLY_STARTED=$savedStart}

    $runner=Read-P1Ast (Join-Path $toolRoot 'run_stutter_m3_leg.ps1')
    $runnerTry=$runner.EndBlock.Statements | Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]} | Select-Object -Last 1
    $probeAdmission=$runnerTry.Body.Statements | Where-Object {$_.Extent.Text -like 'if($P1CheckpointContext -and $fWrapperExit*'}
    $P1CheckpointContext=$true;$fWrapperExit=3
    foreach($launched in @($false,$true)){
        $output=@('STUTTER_F_BLOCKED exit=3 reason=exclusive_or_io_environment_required output=fixture')
        if($launched){$output+='STUTTER_F_PROBE_START output=fixture'}
        $row=@{measurement_launch_kst='fixture'};$p1AdmissionPending=$false
        try {. ([scriptblock]::Create($probeAdmission.Extent.Text))}catch{
            Assert-P1 ($_.Exception.Message -eq 'P1 probe admission refused before launch') 'Unexpected probe classification error'
        }
        Assert-P1 ($p1AdmissionPending -eq (-not $launched)) 'Admission masked a launched INVALID leg'
        Write-Host "P1_PROBE_ADMISSION_FIXTURE launched=$launched blocked=$([int]$p1AdmissionPending)"
    }
    $releaseBody=[scriptblock]::Create(($runnerTry.Finally.Statements[0].Body.Statements.Extent.Text -join "`n").Replace('$PSScriptRoot','$toolRoot'))
    function Save-M3Manifest {}
    function powershell.exe {$script:childReleases++;$global:LASTEXITCODE=0}
    $manifest=@{exit_code=0};$m4PairPlan=$null;$root=$EvidenceRoot;$owner=@{tag='fixture'}
    foreach($CallerOwnsLane in @($true,$false)){
        $script:childReleases=0
        & $releaseBody
        $expected=[int](-not $CallerOwnsLane)
        Assert-P1 ($childReleases -eq $expected) 'M3 child released caller-owned window'
        Write-Host "P1_RELEASE_OWNER_FIXTURE caller_owned=$CallerOwnsLane child_releases=$childReleases"
    }
    Remove-Item Function:\powershell.exe
    $prepush=Read-P1Ast (Join-Path $toolRoot 'run_pre_push_checks.ps1')
    $pushMain=$prepush.EndBlock.Statements | Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]} | Select-Object -Last 1
    $inventory=$prepush.EndBlock.Statements | Where-Object {$_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -eq '$focusedSmoke'}
    foreach($reverse in @($false,$true)){
        $driver=Join-Path $EvidenceRoot "prepush_$reverse.ps1"
        $pushBody=$pushMain.Extent.Text
        if($reverse){$pushBody=[regex]::new('try \{').Replace($pushBody,"try {`n Invoke-Step 'frame cost P1 one measured leg' { }",1)}
        $prefix=@'
$ErrorActionPreference='Stop';$started=Get-Date
$Mode='light';$tools=$PSScriptRoot;$godot='never-launched';$env:PINGFIGHTER_P1_RUN_CONFIG=$null
$script:measured=0;$script:numeric=0;$script:context=0
function Invoke-Step([string]$Name,[scriptblock]$Body){
    if($Name -eq 'frame cost P1 numeric counterproofs'){$script:numeric++;return}
    if($Name -like 'focused smoke (*'){$script:context=@($focusedSmoke | Where-Object {$_ -eq 'res://tests/frame_cost_p1_context_smoke.gd'}).Count;return}
    if($Name -eq 'frame cost P1 one measured leg'){$script:measured++;Write-Host "P1_PREPUSH_FIXTURE measured=$measured blocked_exit=2";throw 'Missing run config'}
}
'@
        $tail='Write-Host "P1_PREPUSH_FIXTURE numeric=$numeric context=$context measured=$measured exit=0"; if($numeric -ne 1 -or $context -ne 1 -or $measured -ne 0){exit 1}; exit 0'
        Set-Content -LiteralPath $driver ($prefix+"`n"+$inventory.Extent.Text+"`n"+$pushBody+"`n"+$tail) -Encoding UTF8
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $driver
        $expected=if($reverse){1}else{0}
        Assert-P1 ($LASTEXITCODE -eq $expected) "Pre-push reverse=$reverse exit=$LASTEXITCODE"
    }
    Write-Host "P1_REV1_SEAL PASS exit=0 evidence=$EvidenceRoot"
} finally {Stop-Transcript | Out-Null}
