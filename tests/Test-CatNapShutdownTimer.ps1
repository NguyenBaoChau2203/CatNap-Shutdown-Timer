$ErrorActionPreference = 'Stop'

$script:TestCount = 0

function Assert-Equal {
    param(
        [Parameter(Mandatory = $true)] $Expected,
        [Parameter(Mandatory = $true)] $Actual,
        [Parameter(Mandatory = $true)] [string] $Name
    )

    $script:TestCount++
    if ($Expected -ne $Actual) {
        throw "FAIL: $Name. Expected [$Expected], got [$Actual]."
    }
    Write-Host "PASS: $Name"
}

function Assert-Throws {
    param(
        [Parameter(Mandatory = $true)] [scriptblock] $Action,
        [Parameter(Mandatory = $true)] [string] $Name
    )

    $script:TestCount++
    try {
        & $Action
    }
    catch {
        Write-Host "PASS: $Name"
        return
    }
    throw "FAIL: $Name. Expected an exception."
}

$projectRoot = Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $projectRoot 'CatNapShutdownTimer.Core.psm1') -Force

Assert-Equal 900 (ConvertTo-ShutdownSeconds -Amount 15 -Unit Minutes) '15 minutes becomes 900 seconds'
Assert-Equal 7200 (ConvertTo-ShutdownSeconds -Amount 2 -Unit Hours) '2 hours becomes 7200 seconds'
Assert-Equal 604800 (ConvertTo-ShutdownSeconds -Amount 168 -Unit Hours) 'Seven days is accepted'
Assert-Throws { ConvertTo-ShutdownSeconds -Amount 0 -Unit Minutes } 'Zero is rejected'
Assert-Throws { ConvertTo-ShutdownSeconds -Amount 1.5 -Unit Hours } 'Fractional input is rejected'
Assert-Throws { ConvertTo-ShutdownSeconds -Amount 169 -Unit Hours } 'More than seven days is rejected'

$now = New-Object System.DateTime(2026, 11, 30, 13, 20, 0)
$sameDay = ConvertTo-ShutdownSecondsFromTime -Hour 14 -Minute 0 -Now $now
Assert-Equal 2400 $sameDay.Seconds 'Future time today resolves to exact seconds'
Assert-Equal $false $sameDay.IsNextDay 'Future time today is not marked as next day'
Assert-Equal '2026-11-30 14:00:00' ($sameDay.TargetTime.ToString('yyyy-MM-dd HH:mm:ss')) 'Future time today keeps today date'

$nextDay = ConvertTo-ShutdownSecondsFromTime -Hour 1 -Minute 30 -Now (New-Object System.DateTime(2026, 11, 30, 23, 0, 0))
Assert-Equal 9000 $nextDay.Seconds 'Past time today rolls over to tomorrow'
Assert-Equal $true $nextDay.IsNextDay 'Past time today is marked as next day'
Assert-Equal '2026-12-01 01:30:00' ($nextDay.TargetTime.ToString('yyyy-MM-dd HH:mm:ss')) 'Past time today advances the date by one day'

$exactNow = ConvertTo-ShutdownSecondsFromTime -Hour 13 -Minute 20 -Now $now
Assert-Equal 86400 $exactNow.Seconds 'Exact current time rolls over to 24 hours later'
Assert-Equal $true $exactNow.IsNextDay 'Exact current time is marked as next day'

$subSecond = ConvertTo-ShutdownSecondsFromTime -Hour 13 -Minute 21 -Now (New-Object System.DateTime(2026, 11, 30, 13, 20, 59, 700))
Assert-Equal 1 $subSecond.Seconds 'Sub-second remaining time rounds up to 1 second'
Assert-Equal $false $subSecond.IsNextDay 'Sub-second remaining time stays on the same day'

Assert-Throws { ConvertTo-ShutdownSecondsFromTime -Hour 24 -Minute 0 -Now $now } 'Hour 24 is rejected'
Assert-Throws { ConvertTo-ShutdownSecondsFromTime -Hour 12 -Minute 60 -Now $now } 'Minute 60 is rejected'

Assert-Equal '/s /f /t 900 /d p:0:0 /c "Hen gio tat may"' (New-ShutdownArguments -Seconds 900) 'Arguments only contain the validated delay'
Assert-Throws { New-ShutdownArguments -Seconds 0 } 'Zero seconds is rejected for a schedule'

$abortOk = Get-ShutdownFlowTransition -CompletedAction Abort -ExitCode 0 -IsReplacement $true -RequestedSeconds 900
Assert-Equal 'Schedule' $abortOk.Decision 'Abort exit 0 in a replacement chains to Schedule'
Assert-Equal 900 $abortOk.Seconds 'The requested seconds are carried into the next schedule'
Assert-Equal $true $abortOk.IsBusy 'The UI stays busy after a successful abort'
Assert-Equal 'InProgress' $abortOk.Outcome 'No success is reported before the schedule completes'

$abortEmpty = Get-ShutdownFlowTransition -CompletedAction Abort -ExitCode 1116 -IsReplacement $true -RequestedSeconds 900
Assert-Equal 'Schedule' $abortEmpty.Decision 'Abort exit 1116 (no pending schedule) still chains to Schedule'
Assert-Equal $true $abortEmpty.IsBusy 'The UI stays busy after abort exit 1116'
Assert-Equal 900 $abortEmpty.Seconds 'Abort exit 1116 also carries the requested seconds'

$abortFail = Get-ShutdownFlowTransition -CompletedAction Abort -ExitCode 5 -IsReplacement $true -RequestedSeconds 900
Assert-Equal 'Fail' $abortFail.Decision 'A failing abort does not chain to Schedule'
Assert-Equal $false $abortFail.IsBusy 'A failing abort ends the busy state'
Assert-Equal 'Failed' $abortFail.Outcome 'A failing abort ends with an error outcome'

$scheduleOk = Get-ShutdownFlowTransition -CompletedAction Schedule -ExitCode 0 -IsReplacement $false -RequestedSeconds 900
Assert-Equal 'Complete' $scheduleOk.Decision 'A successful schedule completes the flow'
Assert-Equal $false $scheduleOk.IsBusy 'A successful schedule unlocks the UI'
Assert-Equal 'Succeeded' $scheduleOk.Outcome 'Success is only reported after the schedule exits 0'

$scheduleFail = Get-ShutdownFlowTransition -CompletedAction Schedule -ExitCode 5 -IsReplacement $false -RequestedSeconds 900
Assert-Equal 'Fail' $scheduleFail.Decision 'A failing schedule ends the flow with failure'
Assert-Equal $false $scheduleFail.IsBusy 'A failing schedule unlocks the UI'
Assert-Equal 'Failed' $scheduleFail.Outcome 'A failing schedule is never reported as success'

foreach ($code in 0, 1116, 87) {
    $standalone = Get-ShutdownFlowTransition -CompletedAction Abort -ExitCode $code -IsReplacement $false -RequestedSeconds 900
    Assert-Equal 'Complete' $standalone.Decision "A standalone cancel (exit $code) completes the flow without chaining to Schedule"
    Assert-Equal $false $standalone.IsBusy 'A standalone cancel ends the busy state'
}

function Invoke-TestFlowAdapter {
    param(
        [Parameter(Mandatory = $true)] [string] $CompletedAction,
        [Parameter(Mandatory = $true)] [int] $ExitCode,
        [Parameter(Mandatory = $true)] [bool] $IsReplacement
    )

    $events = New-Object System.Collections.Generic.List[string]
    $setBusy = { param([bool] $Busy); $events.Add("Busy:$Busy") }.GetNewClosure()
    $startSchedule = { param([Int64] $Seconds); $events.Add("Schedule:$Seconds") }.GetNewClosure()
    $complete = { param($Transition); $events.Add("Terminal:$($Transition.Outcome)") }.GetNewClosure()

    [void](Invoke-ShutdownFlowTransition `
        -CompletedAction $CompletedAction `
        -ExitCode $ExitCode `
        -IsReplacement $IsReplacement `
        -RequestedSeconds 900 `
        -SetBusy $setBusy `
        -StartSchedule $startSchedule `
        -Complete $complete)

    return ($events -join ',')
}

Assert-Equal 'Busy:True,Schedule:900' (Invoke-TestFlowAdapter -CompletedAction Abort -ExitCode 0 -IsReplacement $true) 'The adapter keeps the UI busy before chaining Abort 0 to Schedule'
Assert-Equal 'Busy:True,Schedule:900' (Invoke-TestFlowAdapter -CompletedAction Abort -ExitCode 1116 -IsReplacement $true) 'The adapter keeps the UI busy before chaining Abort 1116 to Schedule'
Assert-Equal 'Busy:False,Terminal:Failed' (Invoke-TestFlowAdapter -CompletedAction Abort -ExitCode 5 -IsReplacement $true) 'The adapter unlocks and reports a failed replacement abort'
Assert-Equal 'Busy:False,Terminal:Succeeded' (Invoke-TestFlowAdapter -CompletedAction Schedule -ExitCode 0 -IsReplacement $false) 'The adapter reports success only after Schedule exits 0'
Assert-Equal 'Busy:False,Terminal:Failed' (Invoke-TestFlowAdapter -CompletedAction Schedule -ExitCode 5 -IsReplacement $false) 'The adapter unlocks and reports a failed schedule'

Write-Host "PASS: $script:TestCount assertions completed."
