<#
.SYNOPSIS
    Installer for win-clean - Windows system cleanup utility.
.DESCRIPTION
    Downloads and installs the latest version of win-clean.
    Can be run directly: irm https://raw.githubusercontent.com/julli047/win-clean/main/install.ps1 | iex
.PARAMETER InstallDir
    Directory to install win-clean. Default: $env:USERPROFILE\win-clean
.PARAMETER AddToPath
    Add installation directory to PATH. Default: $true
.PARAMETER RunAfterInstall
    Launch win-clean after installation. Default: $true
.PARAMETER Branch
    GitHub branch to download from. Default: main
.EXAMPLE
    irm julli047/win-clean/main/install.ps1 | iex
.EXAMPLE
    irm julli047/win-clean/main/install.ps1 | iex; iex "$env:USERPROFILE\win-clean\win-clean.ps1"
#>

param(
    [string]$InstallDir = "$env:USERPROFILE\win-clean",
    [bool]$AddToPath = $true,
    [bool]$RunAfterInstall = $true,
    [string]$Branch = "main"
)

$RepoUrl = "https://raw.githubusercontent.com/julli047/win-clean/$Branch"
$RequiredFiles = @(
    'win-clean.ps1',
    'Config/settings.json',
    'Modules/Core.psm1',
    'Modules/Logger.psm1',
    'Modules/UI.psm1',
    'Modules/Admin.psm1',
    'Modules/Utils.psm1',
    'Modules/Analysis.psm1',
    'Modules/SafeCleanup.psm1',
    'Modules/DevelopmentCleanup.psm1',
    'Modules/AdvancedCleanup.psm1',
    'Modules/ExpertCleanup.psm1',
    'Modules/HealthCheck.psm1',
    'Modules/Reporting.psm1'
)

$Host.UI.RawUI.WindowTitle = "win-clean Installer"

Write-Host "============================================" -ForegroundColor Cyan
Write-Host " win-clean - Windows System Cleanup Utility" -ForegroundColor Cyan
Write-Host " Installing from: julli047/win-clean ($Branch)" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Check PowerShell version
if ($PSVersionTable.PSVersion.Major -lt 5 -or ($PSVersionTable.PSVersion.Major -eq 5 -and $PSVersionTable.PSVersion.Minor -lt 1)) {
    Write-Host "ERROR: win-clean requires PowerShell 5.1 or later." -ForegroundColor Red
    Write-Host "Current version: $($PSVersionTable.PSVersion)"
    exit 1
}

# Create directories
Write-Host "[1/4] Creating directories..." -ForegroundColor Yellow
$null = New-Item -Path "$InstallDir\Modules" -ItemType Directory -Force
$null = New-Item -Path "$InstallDir\Config" -ItemType Directory -Force
$null = New-Item -Path "$InstallDir\Logs" -ItemType Directory -Force
Write-Host "  Installing to: $InstallDir" -ForegroundColor Gray

# Download files
Write-Host "[2/4] Downloading files..." -ForegroundColor Yellow
$totalFiles = $RequiredFiles.Count
$downloaded = 0
$errors = 0

foreach ($file in $RequiredFiles) {
    $url = "$RepoUrl/$file"
    $dest = Join-Path -Path $InstallDir -ChildPath $file

    try {
        Write-Host "  Downloading: $file..." -NoNewline -ForegroundColor Gray
        $null = New-Item -Path (Split-Path $dest -Parent) -ItemType Directory -Force
        Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -ErrorAction Stop
        Write-Host " OK" -ForegroundColor Green
        $downloaded++
    }
    catch {
        Write-Host " FAILED" -ForegroundColor Red
        Write-Host "    $_" -ForegroundColor DarkRed
        $errors++
    }
}

Write-Host ""
Write-Host "  Downloaded: $downloaded/$totalFiles files" -ForegroundColor $(if ($downloaded -eq $totalFiles) { 'Green' } else { 'Yellow' })

if ($errors -gt 0) {
    Write-Host ""
    Write-Host "WARNING: Some files failed to download. The tool may not work correctly." -ForegroundColor Yellow
}

# Add to PATH
if ($AddToPath) {
    Write-Host "[3/4] Adding to PATH..." -ForegroundColor Yellow
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ($userPath -notlike "*$InstallDir*") {
        $newPath = "$userPath;$InstallDir"
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        Write-Host "  Added to user PATH" -ForegroundColor Green
    }
    else {
        Write-Host "  Already in PATH" -ForegroundColor Gray
    }
}
else {
    Write-Host "[3/4] Skipping PATH update" -ForegroundColor Gray
}

Write-Host "[4/4] Setup complete!" -ForegroundColor Yellow
Write-Host ""

Write-Host "============================================" -ForegroundColor Cyan
Write-Host " win-clean installed successfully!" -ForegroundColor Green
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Location: $InstallDir" -ForegroundColor White
Write-Host "  Run:      .\$InstallDir\win-clean.ps1" -ForegroundColor White

if ($AddToPath) {
    Write-Host "  Or:       win-clean (if in PATH, restart shell)" -ForegroundColor White
}
Write-Host ""

if ($RunAfterInstall) {
    Write-Host "  Launching win-clean..." -ForegroundColor Gray
    & "$InstallDir\win-clean.ps1"
}
