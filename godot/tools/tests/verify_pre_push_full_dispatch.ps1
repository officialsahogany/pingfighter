param([string]$PrePushPath = (Join-Path $PSScriptRoot '..\run_pre_push_checks.ps1'))
$ErrorActionPreference = 'Stop'
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($PrePushPath, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw ($parseErrors | Out-String) }
$outerTry = @($ast.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.TryStatementAst] })
if ($outerTry.Count -ne 1) { throw 'Expected one pre-push orchestration try block.' }
$text = $outerTry[0].Body.Extent.Text
$dispatch = [scriptblock]::Create($text.Substring(1, $text.Length - 2))
$focusedSmoke = @('res://tests/fixture_smoke.gd')
foreach ($Mode in @('full', 'all', 'light', 'load')) {
    $names = [Collections.Generic.List[string]]::new()
    function Invoke-Step {
        param([string]$Name, [scriptblock]$Body)
        $names.Add($Name)
    }
    # Exercise the actual mode branches without executing any child gate.
    & $dispatch
    foreach ($required in @('project secret scanner regression', 'redacted project secret scan')) {
        if (@($names | Where-Object { $_ -eq $required }).Count -ne 1) {
            throw "Pre-push dispatch mode=$Mode must run '$required' exactly once; actual=$(@($names | Where-Object { $_ -eq $required }).Count)"
        }
    }
    if ($names.IndexOf('redacted project secret scan') -gt $names.IndexOf('headless load check')) {
        throw "Pre-push dispatch mode=$Mode must scan secrets before the headless load check."
    }
    $fullCount = @($names | Where-Object { $_ -eq 'full smoke suite (all *_smoke.gd)' }).Count
    $focusedCount = @($names | Where-Object { $_ -like 'focused smoke (*)' }).Count
    if ($fullCount -ne [int]($Mode -eq 'all') -or $focusedCount -ne [int]($Mode -in @('full','light'))) {
        throw "Pre-push dispatch changed smoke selection for mode=$Mode"
    }
    Write-Host "Pre-push dispatch mode=${Mode}: ok"
}
Write-Host 'Pre-push full dispatch regression: ok'
