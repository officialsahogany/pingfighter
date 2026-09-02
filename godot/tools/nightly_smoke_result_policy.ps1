function Get-NightlyStepExitCode {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [object[]]$StepOutput
    )

    if ($StepOutput.Count -eq 0) {
        throw "Nightly step produced no status code"
    }

    $code = 0
    $rawStatus = $StepOutput[$StepOutput.Count - 1]
    if (-not [int]::TryParse([string]$rawStatus, [ref]$code) -or
        $code -notin @(0, 1)) {
        throw "Nightly step ended with an invalid status code: $rawStatus"
    }
    return $code
}

function Get-NightlyCombinedExitCode {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [object[]]$LoadOutput,

        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [object[]]$SmokeOutput
    )

    $loadCode = Get-NightlyStepExitCode -StepOutput $LoadOutput
    $smokeCode = Get-NightlyStepExitCode -StepOutput $SmokeOutput
    if ($loadCode -eq 0 -and $smokeCode -eq 0) {
        return 0
    }
    return 1
}

function New-NightlySmokeSummary {
    param(
        [Parameter(Mandatory = $true)]
        [datetime]$Timestamp,

        [Parameter(Mandatory = $true)]
        [ValidateSet("INCOMPLETE", "ABORTED", "PASS", "FAIL")]
        [string]$Result,

        [Parameter(Mandatory = $true)]
        [string]$Stage,

        [Parameter(Mandatory = $true)]
        [string]$ExitCode,

        [Parameter(Mandatory = $true)]
        [ValidateRange(0, [int]::MaxValue)]
        [int]$ElapsedSec,

        [Parameter(Mandatory = $true)]
        [ValidateSet("live", "snapshot")]
        [string]$Source,

        [Parameter(Mandatory = $true)]
        [string]$Head,

        [Parameter(Mandatory = $true)]
        [string]$LogPath
    )

    return ("{0} | RESULT={1} STAGE={2} EXIT={3} ELAPSED={4}s | SOURCE={5} HEAD={6} LOG={7}" -f `
        $Timestamp.ToString("yyyyMMdd_HHmmss"),
        $Result,
        $Stage,
        $ExitCode,
        $ElapsedSec,
        $Source,
        $Head,
        $LogPath)
}

function ConvertTo-NightlyAbortedSummary {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Summary,

        [datetime]$DetectedAt = (Get-Date)
    )

    if ($Summary -notmatch '(?:^|\s)RESULT=INCOMPLETE(?:\s|$)') {
        return $null
    }

    $promoted = $Summary -replace 'RESULT=INCOMPLETE', 'RESULT=ABORTED'
    return ("{0} | DETECTED={1}" -f $promoted.Trim(), $DetectedAt.ToString("o"))
}

function Test-NightlyShouldWriteSuccess {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Summary
    )

    return $Summary -match '(?:^|\s)RESULT=PASS(?:\s|$)'
}
