param([string]$EvidenceRoot='')
$ErrorActionPreference='Stop'
if (-not $EvidenceRoot) { $EvidenceRoot=Join-Path $env:TEMP ('cpu32_tests_'+[guid]::NewGuid().ToString('N')) }
if (Test-Path $EvidenceRoot) { throw 'Test evidence folder must be new' }
[void][IO.Directory]::CreateDirectory($EvidenceRoot)
$rows=@()
foreach ($spec in @(
    @{name='entry'; exe='powershell.exe'; args=@('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $PSScriptRoot 'verify_entry_loading_budget.ps1'))},
    @{name='cpu'; exe='powershell.exe'; args=@('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $PSScriptRoot 'verify_measurement_cpu.ps1'))},
    @{name='entry_runner'; exe='powershell.exe'; args=@('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $PSScriptRoot 'verify_entry_cpu_runner.ps1'))},
    @{name='experiment_plan'; exe='powershell.exe'; args=@('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $PSScriptRoot 'verify_cpu32_experiment.ps1'),'-PlanOnly')},
    @{name='live'; exe='py.exe'; args=@('-3','-B',(Join-Path $PSScriptRoot 'test_analyze_live_play.py'))}
)) {
    $psi=[Diagnostics.ProcessStartInfo]::new(); $psi.FileName=$spec.exe
    $psi.Arguments=($spec.args | ForEach-Object { if ($_ -match '"') { throw 'Unexpected quote' }; if ($_ -match '^-[A-Za-z0-9]+$') { $_ } else { '"'+$_+'"' } }) -join ' '
    $psi.UseShellExecute=$false; $psi.CreateNoWindow=$true; $psi.RedirectStandardOutput=$true; $psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::Start($psi)
    try {
        $p.PriorityClass='BelowNormal'
        $stdout=$p.StandardOutput.ReadToEndAsync(); $stderr=$p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit(120000)) { $p.Kill(); $p.WaitForExit(); throw 'Test wrapper timed out' }
        $out=$stdout.Result; $err=$stderr.Result; $code=$p.ExitCode
        [IO.File]::WriteAllText((Join-Path $EvidenceRoot ($spec.name+'.log')),$out+$err,[Text.UTF8Encoding]::new($false))
        $terminal=@($out.TrimEnd() -split '\r?\n')[-1]
        $rows+=@{name=$spec.name; exit=$code; terminal=$terminal}
        Write-Output ('CPU32_TEST name={0} exit={1} terminal={2}' -f $spec.name,$code,$terminal)
    } finally { $p.Dispose() }
}
$rows | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 (Join-Path $EvidenceRoot 'results.json')
$code=if(@($rows | Where-Object exit -ne 0).Count){1}else{0}
Write-Output ('MEASUREMENT_CPU32_TESTS exit={0} suites={1} evidence={2}' -f $code,$rows.Count,$EvidenceRoot)
exit $code
