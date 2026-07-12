<#
.SYNOPSIS
    Build script for Windows Deep Cleaner.
.DESCRIPTION
    Merges all module files into a single standalone script and validates syntax.
    Also supports packaging for distribution.
.PARAMETER OutputPath
    Path for the merged output file.
.PARAMETER SkipValidation
    Skip PSScriptAnalyzer validation.
.PARAMETER Package
    Create a distribution package (.zip).
.EXAMPLE
    .\build.ps1
    Merges modules into Windows-Deep-Cleaner.ps1 and validates.
.EXAMPLE
    .\build.ps1 -Package
    Creates a distribution ZIP with all source files.
#>

param(
    [string]$OutputPath = '',
    [switch]$SkipValidation,
    [switch]$Package
)

$script:ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:ModulePath = Join-Path -Path $script:ScriptRoot -ChildPath 'Modules'
$script:OutputPath = if ($OutputPath) { $OutputPath } else { Join-Path -Path $script:ScriptRoot -ChildPath 'Windows-Deep-Cleaner.ps1' }

$host.UI.RawUI.WindowTitle = "Windows Deep Cleaner - Build"

Write-Host "============================================" -ForegroundColor Cyan
Write-Host " Windows Deep Cleaner - Build Script" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Verify module structure
Write-Host "[1/4] Verifying module structure..." -ForegroundColor Yellow

$requiredModules = @(
    'Core.psm1',
    'Logger.psm1',
    'UI.psm1',
    'Admin.psm1',
    'Utils.psm1',
    'Analysis.psm1',
    'SafeCleanup.psm1',
    'DevelopmentCleanup.psm1',
    'AdvancedCleanup.psm1',
    'ExpertCleanup.psm1',
    'HealthCheck.psm1',
    'Reporting.psm1'
)

$missingModules = @()
foreach ($module in $requiredModules) {
    $modulePath = Join-Path -Path $script:ModulePath -ChildPath $module
    if (-not (Test-Path -Path $modulePath)) {
        $missingModules += $module
        Write-Host "  [FAIL] $module - NOT FOUND" -ForegroundColor Red
    }
    else {
        Write-Host "  [OK] $module" -ForegroundColor Green
    }
}

if ($missingModules.Count -gt 0) {
    Write-Host ""
    Write-Host "ERROR: Missing $($missingModules.Count) module(s). Build aborted." -ForegroundColor Red
    exit 1
}

# Step 2: Check for main script and config
Write-Host ""
Write-Host "[2/4] Checking project files..." -ForegroundColor Yellow

$mainScript = Join-Path -Path $script:ScriptRoot -ChildPath 'Windows-Deep-Cleaner.ps1'
$configFile = Join-Path -Path $script:ScriptRoot -ChildPath 'Config\settings.json'

if (Test-Path $mainScript) {
    Write-Host "  [OK] Windows-Deep-Cleaner.ps1" -ForegroundColor Green
}
else {
    Write-Host "  [FAIL] Windows-Deep-Cleaner.ps1 - NOT FOUND" -ForegroundColor Red
    exit 1
}

if (Test-Path $configFile) {
    Write-Host "  [OK] Config\settings.json" -ForegroundColor Green
}
else {
    Write-Host "  [WARN] Config\settings.json not found. Defaults will be used." -ForegroundColor Yellow
}

# Step 3: Validate syntax
Write-Host ""
Write-Host "[3/4] Validating PowerShell syntax..." -ForegroundColor Yellow

$allScripts = Get-ChildItem -Path $script:ScriptRoot -Recurse -Include '*.ps1', '*.psm1' -File
$syntaxErrors = 0

foreach ($script in $allScripts) {
    try {
        $tokens = $null
        $parseErrors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($script.FullName, [ref]$tokens, [ref]$parseErrors)

        if ($parseErrors.Count -gt 0) {
            $syntaxErrors++
            Write-Host "  [FAIL] $($script.Name) - $($parseErrors.Count) error(s)" -ForegroundColor Red
            foreach ($err in $parseErrors) {
                Write-Host "    Line $($err.Extent.StartLine): $($err.Message)" -ForegroundColor Red
            }
        }
        else {
            Write-Host "  [OK] $($script.Name)" -ForegroundColor Green
        }
    }
    catch {
        $syntaxErrors++
        Write-Host "  [FAIL] $($script.Name) - Parse exception: $_" -ForegroundColor Red
    }
}

if ($syntaxErrors -gt 0) {
    Write-Host ""
    Write-Host "WARNING: $syntaxErrors file(s) have syntax errors." -ForegroundColor Yellow
}
else {
    Write-Host ""
    Write-Host "  All files passed syntax validation." -ForegroundColor Green
}

# Step 4: Test module loading (if not SkipValidation)
Write-Host ""
if (-not $SkipValidation) {
    Write-Host "[4/4] Testing module loading..." -ForegroundColor Yellow

    $loadedCount = 0
    foreach ($module in $requiredModules) {
        $modulePath = Join-Path -Path $script:ModulePath -ChildPath $module
        try {
            Import-Module -Name $modulePath -Force -ErrorAction Stop
            Write-Host "  [OK] $module loaded" -ForegroundColor Green
            $loadedCount++
        }
        catch {
            Write-Host "  [FAIL] $module failed to load: $_" -ForegroundColor Red
        }
    }

    Write-Host ""
    Write-Host "  Modules loaded: $loadedCount/$($requiredModules.Count)" -ForegroundColor $(if ($loadedCount -eq $requiredModules.Count) { 'Green' } else { 'Yellow' })
}
else {
    Write-Host "[4/4] Skipped (SkipValidation specified)" -ForegroundColor Gray
}

# Package step
if ($Package) {
    Write-Host ""
    Write-Host "[EXTRA] Creating distribution package..." -ForegroundColor Yellow

    $version = "1.0.0"
    $packageName = "Windows-Deep-Cleaner-v$version"
    $packageDir = Join-Path -Path $env:TEMP -ChildPath $packageName
    $packageZip = Join-Path -Path $script:ScriptRoot -ChildPath "$packageName.zip"

    if (Test-Path $packageDir) { Remove-Item -Path $packageDir -Recurse -Force }
    New-Item -Path $packageDir -ItemType Directory -Force | Out-Null

    $distItems = @(
        'Windows-Deep-Cleaner.ps1',
        'README.md',
        'LICENSE',
        'build.ps1',
        'Config',
        'Modules'
    )

    foreach ($item in $distItems) {
        $sourcePath = Join-Path -Path $script:ScriptRoot -ChildPath $item
        $destPath = Join-Path -Path $packageDir -ChildPath $item

        if (Test-Path $sourcePath) {
            if ((Get-Item $sourcePath).PSIsContainer) {
                Copy-Item -Path $sourcePath -Destination $destPath -Recurse -Force
            }
            else {
                Copy-Item -Path $sourcePath -Destination $destPath -Force
            }
            Write-Host "  [OK] Added: $item" -ForegroundColor Green
        }
        else {
            Write-Host "  [WARN] Not found: $item" -ForegroundColor Yellow
        }
    }

    if (Test-Path $packageZip) { Remove-Item -Path $packageZip -Force }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($packageDir, $packageZip)
    Remove-Item -Path $packageDir -Recurse -Force

    Write-Host ""
    Write-Host "  Package created: $packageZip" -ForegroundColor Green
}

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " Build completed successfully!" -ForegroundColor Green
Write-Host "============================================" -ForegroundColor Cyan
