param([Parameter(Mandatory=$true)][string]$EvidenceRoot)
$ErrorActionPreference='Stop'
$toolsRoot=Split-Path $PSScriptRoot -Parent
. (Join-Path $toolsRoot 'stutter_m4_pair_core.ps1')
. (Join-Path $toolsRoot 'assert_no_interactive_godot_game.ps1')
Assert-MeasurementLaneFree -OperationName 'M4 environment-switch IO audit'
$output=Join-Path $EvidenceRoot 'switch_audit.json'
if(Test-Path -LiteralPath $output){throw 'Never overwrite switch audit evidence'}
$policy=Join-Path $toolsRoot '..\scripts\lingpet\lingpet_cost_policy.gd'
$hashBefore=(Get-FileHash -LiteralPath $policy).Hash
$script:modeRows=@(); $script:events=@()
$caller=[Diagnostics.Process]::GetCurrentProcess(); $priority=$caller.PriorityClass
$saved=$env:STUTTER_M4_BASELINE
$savedProfile=$env:STUTTER_M4_PROFILE
try {
    $caller.PriorityClass='BelowNormal'
    if($caller.PriorityClass -ne 'BelowNormal'){throw 'Test driver priority not BelowNormal'}
    Initialize-StutterFNativeIo
    $env:STUTTER_M4_BASELINE='original'
    foreach($pair in @(1,2,3)){
        Invoke-M4PairCore -Pair $pair -RecordSwitch {
            param($index,$audit)
            $audit.pair=$pair; $audit.position=$index
            $script:modeRows+= $audit
        } -RunLeg {
            param($index,$mode)
            $expected=if($mode -eq 'BEFORE'){'1'}else{'0'}
            if($env:STUTTER_M4_BASELINE -ne $expected){throw 'Wrong mode reaches the leg callback'}
            $script:events+= "$pair/$index/$mode"
        }
        if($env:STUTTER_M4_BASELINE -ne 'original'){throw 'Environment not restored after pair'}
    }
    if(($script:events -join ',') -ne '1/1/BEFORE,1/2/AFTER,2/1/AFTER,2/2/BEFORE,3/1/BEFORE,3/2/AFTER'){
        throw 'Counterbalanced pair order regression'
    }
    $script:failedLegCalls=0; $caught=$false
    try {
        Invoke-M4PairCore -Pair 1 -RecordSwitch {param($index,$audit)} -RunLeg {
            param($index,$mode)
            $script:failedLegCalls++
            throw 'intentional first-leg failure'
        }
    } catch {
        if($_.Exception.Message -notmatch 'intentional first-leg failure'){throw}
        $caught=$true
    }
    if(-not $caught -or $script:failedLegCalls -ne 1 -or $env:STUTTER_M4_BASELINE -ne 'original'){
        throw 'Failed pair continued or failed to restore the environment'
    }
    # Invoke the actual production leg CLI with invalid plans. Both must stop
    # BEFORE looking at the real flag or launching Godot. No fake global flag.
    $fixture=Join-Path $EvidenceRoot 'invalid_plan_fixture'
    [void][IO.Directory]::CreateDirectory($fixture)
    @{tag='M4_TEST';token='offline_fixture_only'} | ConvertTo-Json |
        Set-Content -Encoding UTF8 -LiteralPath (Join-Path $fixture 'lane_owner.json')
    $receipt=Join-Path $fixture 'source.json'; $contract=Join-Path $fixture 'contract.json'
    '{}' | Set-Content -Encoding UTF8 -LiteralPath $receipt
    '{}' | Set-Content -Encoding UTF8 -LiteralPath $contract
    $planPath=Join-Path $fixture 'plan.json'
    @{purpose='m4_paired_acceptance';window_tag='M4_TEST';lane_token='offline_fixture_only';
        project_path=[IO.Path]::GetFullPath((Join-Path $toolsRoot '..'));source_receipt=$receipt;
        source_receipt_sha256='deliberately_wrong';contract_path=$contract;
        slots=@(@{tag='M4_TEST_BEFORE';leg=1;baseline='1';mode='BEFORE'})} |
        ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 -LiteralPath $planPath
    $env:STUTTER_M4_BASELINE='1'
    foreach($boundary in @('mode','source')){
        $env:STUTTER_M4_PROFILE=if($boundary -eq 'mode'){'0'}else{'1'}
        try {
            $ErrorActionPreference='Continue'
            $boundaryOutput=@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $toolsRoot 'run_stutter_m3_leg.ps1') -Arm GI -Leg 1 -EvidenceRoot $fixture -SourceReceipt $receipt -ContractPath $contract -Tag M4_TEST_BEFORE -M4PairPlanPath $planPath 2>&1)
            $boundaryExit=$LASTEXITCODE
        } finally { $ErrorActionPreference='Stop' }
        $boundaryOutput | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $EvidenceRoot ($boundary+'_boundary_red.log'))
        $expectedError=if($boundary -eq 'mode'){'Invalid M4 pair plan, mode, or window ownership'}else{'M4 frozen source, contract, or isolated tree differs from pair plan'}
        if($boundaryExit -ne 1 -or ($boundaryOutput -join "`n") -notmatch [regex]::Escape($expectedError)){
            throw ('Actual M3 leg CLI failed to reject '+$boundary+' before admission')
        }
    }
    $hashAfter=(Get-FileHash -LiteralPath $policy).Hash
    if($hashBefore -ne $hashAfter){throw 'Mode switch rewrote production source'}
    [ordered]@{purpose='offline_switch_and_driver_core_verification_not_measurement';source_sha256_before=$hashBefore;
        source_sha256_after=$hashAfter;switches=$script:modeRows;events=$script:events;
        failed_first_leg_stops_pair=$true;no_godot_launched=$true;
        actual_leg_cli_mode_and_source_boundary_red=$true;
        source_verifier_io='Recorded separately during future actual legs; not claimed zero by this test'} |
        ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -LiteralPath $output
    Write-Output ('M4_PAIR_CORE_OK switches='+$script:modeRows.Count+' source_unchanged=True failed_leg_counterproof=True actual_cli_boundary_red=2 output='+$output)
} finally {
    $env:STUTTER_M4_BASELINE=$saved
    $env:STUTTER_M4_PROFILE=$savedProfile
    $caller.PriorityClass=$priority
    if($caller.PriorityClass -ne $priority){throw 'Test driver priority restoration failed'}
}
