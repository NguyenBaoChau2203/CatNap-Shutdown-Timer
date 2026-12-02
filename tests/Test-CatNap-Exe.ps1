$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName UIAutomationClient
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class NativeExeSmoke {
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
$buildScriptPath = Join-Path $projectRoot 'Build-CatNapExe.ps1'
$testDir = Join-Path ([System.IO.Path]::GetTempPath()) ("CatNapExeTest-{0}" -f [Guid]::NewGuid())
$exePath = Join-Path $testDir 'CatNapShutdownTimer.exe'
$checksumPath = Join-Path $testDir 'SHA256SUMS.txt'

New-Item -ItemType Directory -Path $testDir | Out-Null

$process = $null
try {
    $buildResult = & $buildScriptPath -OutputPath $exePath -Version '1.0.0'
    Assert-True (Test-Path -LiteralPath $exePath -PathType Leaf) 'The standalone executable is produced'
    Assert-True (Test-Path -LiteralPath $checksumPath -PathType Leaf) 'The SHA256SUMS.txt file is produced'
    Assert-True ($null -ne $buildResult -and $buildResult.SizeBytes -gt 0) 'The build output metadata is populated'

    # Remove SHA256SUMS.txt so the directory holds strictly the single standalone .exe file.
    Remove-Item -LiteralPath $checksumPath -Force
    $dirEntries = @(Get-ChildItem -LiteralPath $testDir)
    Assert-True ($dirEntries.Count -eq 1 -and $dirEntries[0].Name -eq 'CatNapShutdownTimer.exe') 'The isolated test folder contains only the standalone .exe'

    $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($exePath)
    Assert-True ($versionInfo.ProductName -eq 'CatNap Shutdown Timer') 'The executable ProductName metadata is correct'
    Assert-True ($versionInfo.FileVersion -eq '1.0.0.0') 'The executable FileVersion metadata is 1.0.0.0'

    $process = Start-Process -FilePath $exePath -WorkingDirectory $testDir -PassThru

    $window = $null
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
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

    Assert-True ($null -ne $window) 'The standalone executable window opens'
    Assert-True ($window.Current.Name -eq 'Hẹn Giờ Tắt Máy - Cat Sleep Timer') 'The standalone executable window title is correct'

    $numberInput = Find-ElementByName -Parent $window -Name '60'
    $quick15 = Find-ElementByName -Parent $window -Name '15 phút'
    $modeDuration = Find-ElementByName -Parent $window -Name 'Sau khoảng thời gian'
    $modeClock = Find-ElementByName -Parent $window -Name 'Vào giờ cụ thể'
    $startButton = Find-ElementByName -Parent $window -Name 'BẮT ĐẦU HẸN GIỜ'
    $cancelButton = Find-ElementByName -Parent $window -Name 'HỦY LỊCH'
    $statusLabel = Find-ElementByName -Parent $window -Name 'Chưa có lịch tắt máy. Mèo con đang chờ lệnh.'
    $avatarFallback = Find-ElementByName -Parent $window -Name '🐾'

    Assert-True ($null -ne $numberInput) 'The default time input is visible in the standalone exe'
    Assert-True ($null -ne $quick15) 'The quick 15-minute button is visible in the standalone exe'
    Assert-True ($null -ne $modeDuration) 'The duration mode button is visible in the standalone exe'
    Assert-True ($null -ne $modeClock) 'The clock mode button is visible in the standalone exe'
    Assert-True ($null -ne $startButton) 'The schedule button is visible in the standalone exe'
    Assert-True ($null -ne $cancelButton) 'The cancel button is visible in the standalone exe'
    Assert-True ($null -ne $statusLabel) 'The status label is visible in the standalone exe'
    Assert-True ($null -eq $avatarFallback) 'The embedded PNG cat avatar loads without falling back to emoji'

    $clockButtonHandle = [IntPtr]$modeClock.Current.NativeWindowHandle
    Assert-True ($clockButtonHandle -ne [IntPtr]::Zero) 'The clock mode button has a valid window handle'
    [void][NativeExeSmoke]::PostMessage($clockButtonHandle, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 300

    $clockQuick22 = Find-ElementByName -Parent $window -Name '22:00'
    $clockQuick23 = Find-ElementByName -Parent $window -Name '23:00'
    $hiddenQuick15 = Find-ElementByName -Parent $window -Name '15 phút'
    Assert-True ($null -ne $clockQuick22) 'Clock mode quick button 22:00 is visible in the standalone exe'
    Assert-True ($null -ne $clockQuick23) 'Clock mode quick button 23:00 is visible in the standalone exe'
    Assert-True ($null -eq $hiddenQuick15) 'Duration quick button 15 phút hides when switching modes'

    $initialDarkButton = Find-ElementByName -Parent $window -Name '🌙 Tối'
    $initialLightButton = Find-ElementByName -Parent $window -Name '☀ Sáng'
    $initialThemeLabel = if ($null -ne $initialDarkButton) { '🌙 Tối' } else { '☀ Sáng' }
    $toggledThemeLabel = if ($initialThemeLabel -eq '🌙 Tối') { '☀ Sáng' } else { '🌙 Tối' }
    $themeButton = if ($null -ne $initialDarkButton) { $initialDarkButton } else { $initialLightButton }
    Assert-True ($null -ne $themeButton) 'The theme toggle button is visible in the standalone exe'

    $themeButtonHandle = [IntPtr]$themeButton.Current.NativeWindowHandle
    Assert-True ($themeButtonHandle -ne [IntPtr]::Zero) 'The theme toggle button has a valid window handle'
    [void][NativeExeSmoke]::PostMessage($themeButtonHandle, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 300

    $toggledButton = Find-ElementByName -Parent $window -Name $toggledThemeLabel
    Assert-True ($null -ne $toggledButton) "The theme toggle label switches to $toggledThemeLabel in the standalone exe"

    [void][NativeExeSmoke]::PostMessage([IntPtr]$toggledButton.Current.NativeWindowHandle, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 300

    $restoredButton = Find-ElementByName -Parent $window -Name $initialThemeLabel
    Assert-True ($null -ne $restoredButton) "The theme toggle label restores to $initialThemeLabel in the standalone exe"

    $windowPattern = $window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern)
    $windowPattern.Close()
    Assert-True ($process.WaitForExit(5000)) 'The standalone executable closes cleanly while idle'
    Assert-True ($process.ExitCode -eq 0) 'The standalone executable exits with code 0'
}
finally {
    if ($process) {
        if (-not $process.HasExited) {
            [void]$process.CloseMainWindow()
            if (-not $process.WaitForExit(2000)) {
                $process.Kill()
            }
        }
        $process.Dispose()
    }

    if (Test-Path -LiteralPath $testDir) {
        Remove-Item -LiteralPath $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
