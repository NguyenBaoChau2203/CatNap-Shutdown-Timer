#requires -Version 5.1
param(
    [string] $OutputPath = (Join-Path $PSScriptRoot 'dist\CatNapShutdownTimer.exe'),
    [string] $Version = '1.0.0'
)

$ErrorActionPreference = 'Stop'

if ($Version -notmatch '^\d+\.\d+\.\d+$') {
    throw "Phiên bản không hợp lệ '$Version'. Định dạng đúng: Major.Minor.Patch (ví dụ: 1.0.0)."
}

$assemblyVersion = "$Version.0"
$projectRoot = $PSScriptRoot

$mainScriptPath = Join-Path $projectRoot 'CatNapShutdownTimer.ps1'
$coreModulePath = Join-Path $projectRoot 'CatNapShutdownTimer.Core.psm1'
$iconPath = Join-Path $projectRoot 'assets\CatNapShutdownTimer-Cat.ico'
$avatarPath = Join-Path $projectRoot 'assets\CatNapShutdownTimer-Cat.png'
$launcherPath = Join-Path $projectRoot 'packaging\CatNapLauncher.cs'
$manifestPath = Join-Path $projectRoot 'packaging\app.manifest'

foreach ($requiredPath in @($mainScriptPath, $coreModulePath, $iconPath, $avatarPath, $launcherPath, $manifestPath)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Thiếu file nguồn để đóng gói: $requiredPath"
    }
}

$cscPath = Join-Path ([System.Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
if (-not (Test-Path -LiteralPath $cscPath -PathType Leaf)) {
    $fallbackCsc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    if (Test-Path -LiteralPath $fallbackCsc -PathType Leaf) {
        $cscPath = $fallbackCsc
    }
    else {
        throw 'Không tìm thấy trình biên dịch csc.exe của .NET Framework 4.x.'
    }
}

$smaAssemblyPath = [System.Management.Automation.PowerShell].Assembly.Location
if ([string]::IsNullOrWhiteSpace($smaAssemblyPath) -or -not (Test-Path -LiteralPath $smaAssemblyPath -PathType Leaf)) {
    throw 'Không tìm thấy System.Management.Automation.dll.'
}

$mainScriptRaw = [System.IO.File]::ReadAllText($mainScriptPath, [System.Text.Encoding]::UTF8)
$clayMatch = [regex]::Match(
    $mainScriptRaw,
    "(?ms)Add-Type\s+-ReferencedAssemblies\s+@\('System\.Windows\.Forms',\s*'System\.Drawing'\)\s+-TypeDefinition\s+@'\r?\n(.*?)\r?\n'@"
)
if (-not $clayMatch.Success) {
    throw 'Không thể trích xuất khối mã C# CatNapClay từ CatNapShutdownTimer.ps1.'
}

$claySource = $clayMatch.Groups[1].Value
if ($claySource -notmatch 'namespace\s+CatNapClay' -or $claySource -notmatch 'public\s+static\s+class\s+NativeTheme') {
    throw 'Nội dung trích xuất CatNapClay không đầy đủ.'
}

$resolvedOutputPath = [System.IO.Path]::GetFullPath($OutputPath)
$outputDir = Split-Path -Parent $resolvedOutputPath
if (-not [string]::IsNullOrWhiteSpace($outputDir) -and -not (Test-Path -LiteralPath $outputDir -PathType Container)) {
    [void](New-Item -ItemType Directory -Path $outputDir -Force)
}

$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("CatNapBuild-{0}" -f [Guid]::NewGuid())
[void](New-Item -ItemType Directory -Path $tempDir -Force)

try {
    $utf8Bom = New-Object System.Text.UTF8Encoding($true)
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)

    $clayCsPath = Join-Path $tempDir 'CatNapClay.cs'
    $asmInfoPath = Join-Path $tempDir 'AssemblyInfo.cs'
    $rspPath = Join-Path $tempDir 'build.rsp'

    $assemblyInfoSource = @"
using System.Reflection;

[assembly: AssemblyTitle("CatNap Shutdown Timer")]
[assembly: AssemblyDescription("Standalone Windows Shutdown Timer with Sakura Claymorphism UI")]
[assembly: AssemblyProduct("CatNap Shutdown Timer")]
[assembly: AssemblyVersion("$assemblyVersion")]
[assembly: AssemblyFileVersion("$assemblyVersion")]
[assembly: AssemblyInformationalVersion("$Version")]
"@

    [System.IO.File]::WriteAllText($clayCsPath, $claySource, $utf8Bom)
    [System.IO.File]::WriteAllText($asmInfoPath, $assemblyInfoSource, $utf8Bom)

    $rspLines = @(
        '/nologo'
        '/target:winexe'
        '/optimize+'
        '/platform:anycpu'
        '/utf8output'
        "/win32icon:`"$iconPath`""
        "/win32manifest:`"$manifestPath`""
        "/out:`"$resolvedOutputPath`""
        "/reference:`"$smaAssemblyPath`""
        '/reference:System.Windows.Forms.dll'
        '/reference:System.Drawing.dll'
        '/reference:System.Core.dll'
        "/resource:`"$coreModulePath`",CatNapShutdownTimer.Core.psm1"
        "/resource:`"$mainScriptPath`",CatNapShutdownTimer.ps1"
        "/resource:`"$iconPath`",CatNapShutdownTimer.Cat.ico"
        "/resource:`"$avatarPath`",CatNapShutdownTimer.Cat.png"
        "`"$launcherPath`""
        "`"$clayCsPath`""
        "`"$asmInfoPath`""
    )
    [System.IO.File]::WriteAllLines($rspPath, $rspLines, $utf8NoBom)

    $compileOutput = & $cscPath "@$rspPath" 2>&1
    if ($LASTEXITCODE -ne 0) {
        $details = ($compileOutput | Out-String).Trim()
        throw "Biên dịch thất bại (exit code $LASTEXITCODE):`n$details"
    }

    if (-not (Test-Path -LiteralPath $resolvedOutputPath -PathType Leaf)) {
        throw "Không tìm thấy file đầu ra sau khi biên dịch: $resolvedOutputPath"
    }

    $exeItem = Get-Item -LiteralPath $resolvedOutputPath
    if ($exeItem.Length -le 0) {
        throw "File đầu ra bị rỗng: $resolvedOutputPath"
    }

    $hashHex = (Get-FileHash -LiteralPath $resolvedOutputPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $checksumPath = Join-Path $outputDir 'SHA256SUMS.txt'
    $checksumLine = "$hashHex  $($exeItem.Name)`r`n"
    [System.IO.File]::WriteAllText($checksumPath, $checksumLine, $utf8NoBom)

    $sizeMb = [Math]::Round($exeItem.Length / 1MB, 2)
    Write-Host "Built standalone EXE: $resolvedOutputPath ($sizeMb MB)"
    Write-Host "SHA256: $hashHex"
    Write-Host "Checksums file: $checksumPath"

    return [PSCustomObject]@{
        OutputPath   = $resolvedOutputPath
        ChecksumPath = $checksumPath
        SizeBytes    = $exeItem.Length
        SizeMB       = $sizeMb
        Sha256       = $hashHex
        Version      = $Version
    }
}
finally {
    if (Test-Path -LiteralPath $tempDir) {
        Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
