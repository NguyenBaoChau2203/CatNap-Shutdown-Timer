$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName UIAutomationClient
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class NativeUiSmoke {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);
}
'@

function Assert-True {
    param(
        [Parameter(Mandatory = $true)] [bool] $Condition,
        [Parameter(Mandatory = $true)] [string] $Name
    )

    if (-not $Condition) {
        throw "FAIL: $Name"
    }
    Write-Host "PASS: $Name"
}

function Find-ElementByName {
    param(
        [Parameter(Mandatory = $true)] [System.Windows.Automation.AutomationElement] $Parent,
        [Parameter(Mandatory = $true)] [string] $Name
    )

    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty,
        $Name
    )
    return $Parent.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
}

$projectRoot = Split-Path -Parent $PSScriptRoot
$scriptPath = Join-Path $projectRoot 'CatNapShutdownTimer.ps1'
$process = Start-Process -FilePath 'powershell.exe' -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', $scriptPath
) -PassThru

try {
    $window = $null
    $deadline = [DateTime]::UtcNow.AddSeconds(10)
    $windowCondition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ProcessIdProperty,
        $process.Id
    )

    while (-not $window -and [DateTime]::UtcNow -lt $deadline) {
        $window = [System.Windows.Automation.AutomationElement]::RootElement.FindFirst(
            [System.Windows.Automation.TreeScope]::Children,
            $windowCondition
        )
        if (-not $window) {
            Start-Sleep -Milliseconds 100
        }
    }

    Assert-True ($null -ne $window) 'The application window opens'
    Assert-True ($window.Current.Name -eq 'Hẹn Giờ Tắt Máy - Cat Sleep Timer') 'The application title is correct'

    $numberInput = Find-ElementByName -Parent $window -Name '60'
    $quick15 = Find-ElementByName -Parent $window -Name '15 phút'
    $modeDuration = Find-ElementByName -Parent $window -Name 'Sau khoảng thời gian'
    $modeClock = Find-ElementByName -Parent $window -Name 'Vào giờ cụ thể'
    $startButton = Find-ElementByName -Parent $window -Name 'BẮT ĐẦU HẸN GIỜ'
    $cancelButton = Find-ElementByName -Parent $window -Name 'HỦY LỊCH'
    $statusLabel = Find-ElementByName -Parent $window -Name 'Chưa có lịch tắt máy. Mèo con đang chờ lệnh.'

    Assert-True ($null -ne $numberInput) 'The default time input is visible'
    Assert-True ($null -ne $quick15) 'The quick 15-minute button is visible'
    Assert-True ($null -ne $modeDuration) 'The duration mode button is visible'
    Assert-True ($null -ne $modeClock) 'The clock mode button is visible'
    Assert-True ($null -ne $startButton) 'The schedule button is visible'
    Assert-True ($null -ne $cancelButton) 'The cancel button is visible'
    Assert-True ($null -ne $statusLabel) 'The status label is visible'

    $clockButtonHandle = [IntPtr]$modeClock.Current.NativeWindowHandle
    Assert-True ($clockButtonHandle -ne [IntPtr]::Zero) 'The clock mode button has a valid window handle'
    [void][NativeUiSmoke]::PostMessage($clockButtonHandle, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 300

    $clockQuick22 = Find-ElementByName -Parent $window -Name '22:00'
    $clockQuick23 = Find-ElementByName -Parent $window -Name '23:00'
    $hiddenQuick15 = Find-ElementByName -Parent $window -Name '15 phút'
    Assert-True ($null -ne $clockQuick22) 'The clock mode quick button 22:00 is visible after switching modes'
    Assert-True ($null -ne $clockQuick23) 'The clock mode quick button 23:00 is visible after switching modes'
    Assert-True ($null -eq $hiddenQuick15) 'The duration quick button 15 phút is hidden in clock mode'

    $initialDarkButton = Find-ElementByName -Parent $window -Name '🌙 Tối'
    $initialLightButton = Find-ElementByName -Parent $window -Name '☀ Sáng'
    $initialThemeLabel = if ($null -ne $initialDarkButton) { '🌙 Tối' } else { '☀ Sáng' }
    $toggledThemeLabel = if ($initialThemeLabel -eq '🌙 Tối') { '☀ Sáng' } else { '🌙 Tối' }
    $themeButton = if ($null -ne $initialDarkButton) { $initialDarkButton } else { $initialLightButton }
    Assert-True ($null -ne $themeButton) 'The theme toggle button is visible'

    $themeButtonHandle = [IntPtr]$themeButton.Current.NativeWindowHandle
    Assert-True ($themeButtonHandle -ne [IntPtr]::Zero) 'The theme toggle button has a valid window handle'
    [void][NativeUiSmoke]::PostMessage($themeButtonHandle, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 300

    $toggledButton = Find-ElementByName -Parent $window -Name $toggledThemeLabel
    Assert-True ($null -ne $toggledButton) "The theme toggle label switches to $toggledThemeLabel"

    [void][NativeUiSmoke]::PostMessage([IntPtr]$toggledButton.Current.NativeWindowHandle, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 300

    $restoredButton = Find-ElementByName -Parent $window -Name $initialThemeLabel
    Assert-True ($null -ne $restoredButton) "The theme toggle label restores to $initialThemeLabel"

    $windowPattern = $window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern)
    $windowPattern.Close()
    Assert-True ($process.WaitForExit(5000)) 'The application closes cleanly while idle'
}
finally {
    if (-not $process.HasExited) {
        [void]$process.CloseMainWindow()
        if (-not $process.WaitForExit(2000)) {
            $process.Kill()
        }
    }
    $process.Dispose()
}
