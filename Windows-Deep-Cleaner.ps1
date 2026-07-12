<#
.SYNOPSIS
    Windows Deep Cleaner - Professional Windows system cleanup utility.
.DESCRIPTION
    A production-quality Windows system analysis and cleanup utility.
    Analyzes disk space, identifies cleanup opportunities, and performs
    safe system maintenance operations. Never deletes without analysis.
    All cleanup operations require user confirmation.
.NOTES
    Version  : 1.0.0
    Author   : Windows Deep Cleaner
    Requires : Windows 10/11, PowerShell 5.1+
.LINK
    https://github.com/WindowsDeepCleaner/Windows-Deep-Cleaner
.EXAMPLE
    .\Windows-Deep-Cleaner.ps1
    Runs the interactive menu-driven tool.
#>

#Requires -Version 5.1

# Stop on errors
$ErrorActionPreference = 'Stop'

# Import all modules
$script:ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:ModulePath = Join-Path -Path $script:ScriptRoot -ChildPath 'Modules'
$script:ConfigPath = Join-Path -Path $script:ScriptRoot -ChildPath 'Config\settings.json'
$script:LogPath = Join-Path -Path $script:ScriptRoot -ChildPath 'Logs'

# Dot-source modules for maximum compatibility
Get-ChildItem -Path $script:ModulePath -Filter '*.psm1' -File | ForEach-Object {
    try {
        Import-Module -Name $_.FullName -Force -ErrorAction Stop
        Write-Host "  Loaded module: $($_.Name)" -ForegroundColor Gray
    }
    catch {
        Write-Warning "Failed to load module $($_.Name): $_"
    }
}

# Script-level state
$script:LastAnalysisResults = $null
$script:LastCleanupResults = $null
$script:LastHealthResults = $null
$script:StartTime = $null

function Start-WDCApplication {
    <#
    .SYNOPSIS
        Main entry point. Initializes the tool and shows the main menu.
    #>

    # Clear the screen
    Clear-Host

    # Check prerequisites
    if (-not (Test-WDCPowerShellVersion)) {
        Write-Warning "Windows Deep Cleaner requires PowerShell 5.1 or later."
        Write-Warning "Current version: $($PSVersionTable.PSVersion)"
        Pause
        exit 1
    }

    if (-not (Test-SupportedPlatform)) {
        $os = Get-WindowsVersion
        Write-WDCWarning "This tool is designed for Windows 10/11. Detected: $($os.ProductName)"
        if (-not (Read-WDCConfirm -Message "Continue anyway?" -Default $false)) {
            exit 0
        }
    }

    # Initialize systems
    $config = Get-WDCConfiguration
    Initialize-WDCUI -EnableColor $config.UI.EnableColorOutput -EnableUnicode $config.UI.EnableUnicode -EnableProgress $config.UI.EnableProgressBars
    Initialize-WDCLogger -LogPath $script:LogPath -Level 'INFO'

    # Log startup
    Write-WDCLog -Level INFO -Message "Windows Deep Cleaner v$(Get-WDCVersion) started"
    Write-WDCLog -Level INFO -Message "OS: $((Get-WindowsVersion).ProductName) Build $((Get-WindowsVersion).Build)"
    Write-WDCLog -Level INFO -Message "PowerShell: $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)"

    # Run main loop
    Invoke-WDCMainLoop

    # Clean shutdown
    Close-WDCLogger
}

function Get-WDCConfiguration {
    <#
    .SYNOPSIS
        Loads configuration from settings.json with defaults.
    #>
    $defaultConfig = @{
        Logging = @{ Enabled = $true; RetentionDays = 30; LogDirectory = 'Logs' }
        UI = @{ EnableProgressBars = $true; EnableColorOutput = $true; EnableUnicode = $true }
        Cleanup = @{ ConfirmBeforeCleanup = $true; CreateRestorePoint = $true; MaxParallelScans = 4 }
        Analysis = @{ MaxDepth = 5; FolderScanDepth = 3; LargeFolderThresholdMB = 100 }
        Exclusions = @{ Folders = @(); Drives = @() }
    }

    try {
        if (Test-Path -Path $script:ConfigPath) {
            $config = Get-Content -Path $script:ConfigPath -Raw -ErrorAction Stop | ConvertFrom-Json
            foreach ($key in $defaultConfig.Keys) {
                if (-not $config.$key) { $config | Add-Member -NotePropertyName $key -NotePropertyValue $defaultConfig.$key }
            }
            return $config
        }
    }
    catch {
        Write-WDCWarning "Could not load configuration: $_"
    }

    return $defaultConfig
}

function Invoke-WDCMainLoop {
    <#
    .SYNOPSIS
        Main menu loop of the application.
    #>
    $exitRequested = $false

    while (-not $exitRequested) {
        Clear-Host
        $adminStatus = if (Test-WDCAdministrator) { "YES" } else { "NO" }
        $os = Get-WindowsVersion

        Write-WDCHeader -Title (Get-WDCAppName) -Version (Get-WDCVersion) -Subtitle "$($os.ProductName) | PowerShell $($PSVersionTable.PSVersion.Major).$($PSVersionTable.PSVersion.Minor)"

        $menuOptions = @(
            'Analyze Computer',
            'Safe Cleanup',
            'Development Cleanup',
            'Advanced Cleanup',
            'Expert Cleanup',
            'Custom Cleanup',
            'Largest Folders',
            'Health Check',
            'Settings',
            'Show Last Report'
        )

        Write-Host ""
        Write-WDCLine -Message "  MAIN MENU" -ForegroundColor Cyan
        Write-Host ""

        $selection = Show-WDCMenu -Options $menuOptions -Footer "0: Exit"

        if ($selection -eq -1) {
            $exitRequested = $true
            Write-WDCInfo "Thank you for using Windows Deep Cleaner."
            continue
        }

        switch ($selection) {
            0 { Invoke-WDCAnalysisFlow }
            1 { Invoke-WDCSafeCleanupFlow }
            2 { Invoke-WDCDevelopmentCleanupFlow }
            3 { Invoke-WDCAdvancedCleanupFlow }
            4 { Invoke-WDCExpertCleanupFlow }
            5 { Invoke-WDCCustomCleanupFlow }
            6 { Invoke-WDCLargestFoldersFlow }
            7 { Invoke-WDCHealthCheckFlow }
            8 { Invoke-WDCSettingsFlow }
            9 { Invoke-WDCShowReportFlow }
        }

        if (-not $exitRequested) {
            Write-Host ""
            Write-WDCInfo "Press any key to return to main menu..."
            $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        }
    }
}

function Invoke-WDCAnalysisFlow {
    <#
    .SYNOPSIS
        Runs the full system analysis flow.
    #>
    Write-WDCLog -Level INFO -Message "Starting full system analysis..."
    $script:StartTime = Get-Date

    Write-WDCInfo "Analyzing system - this may take several minutes..."
    Write-Host ""

    Write-WDCWarning "Analysis is READ-ONLY. No files will be modified."
    Write-Host ""

    if (-not (Read-WDCConfirm -Message "Start analysis?" -Default $true)) {
        return
    }

    $script:LastAnalysisResults = Invoke-WDCSystemAnalysis -ProgressCallback {
        param($status, $percent)
        Show-WDCProgress -Activity $status -PercentComplete $percent
    }

    Write-Host ""
    Write-WDCSuccess "Analysis complete!"

    $duration = (Get-Date) - $script:StartTime
    Write-WDCLog -Level INFO -Message "Analysis completed in $(Format-WDCDuration $duration)"

    # Show summary
    $summary = Get-WDCAnalysisSummary -Results $script:LastAnalysisResults
    Write-Host ""
    Write-WDCHorizontalRule -Title " Analysis Summary "
    Write-Host ""
    Write-WDCLine -Message "  Targets Scanned: $($summary.TotalScanned)" -ForegroundColor White
    Write-WDCLine -Message "  Total Size: $(Format-WDCFileSize $summary.TotalCurrentSize)" -ForegroundColor Yellow
    Write-WDCLine -Message "  Estimated Recovery: $(Format-WDCFileSize $summary.TotalRecoverable)" -ForegroundColor Green
    Write-WDCLine -Message "  Errors: $($summary.Errors)" -ForegroundColor $('Red', 'Green')[[bool]($summary.Errors -eq 0)]
    Write-Host ""

    # Generate report
    $report = New-WDCReport -AnalysisResults $script:LastAnalysisResults -Duration $duration -ReportPath $script:LogPath
}

function Invoke-WDCSafeCleanupFlow {
    <#
    .SYNOPSIS
        Runs the safe cleanup flow.
    #>
    if ($null -eq $script:LastAnalysisResults) {
        Write-WDCWarning "No analysis data found. Run analysis first."
        if (Read-WDCConfirm -Message "Run analysis now?" -Default $true) {
            Invoke-WDCAnalysisFlow
        }
        if ($null -eq $script:LastAnalysisResults) { return }
    }

    $safeItems = $script:LastAnalysisResults | Where-Object { $_.Risk -eq 'Low' -and $_.RecoverableSize -gt 0 }

    if ($safeItems.Count -eq 0) {
        Write-WDCInfo "No low-risk cleanup items found."
        return
    }

    Write-WDCHorizontalRule -Title " Safe Cleanup Items "
    Write-Host ""

    $displayItems = $safeItems | Sort-Object -Property RecoverableSize -Descending
    foreach ($item in $displayItems) {
        $sizeStr = Format-WDCFileSize -Bytes $item.RecoverableSize
        Write-WDCLine -Message "  [$(Get-WDCChar 'CHECK')] $($item.Name) - $sizeStr" -ForegroundColor White
    }
    Write-Host ""

    Write-WDCWarning "The following safe items will be cleaned. This operation is reversible via Recycle Bin for some items."
    if (-not (Read-WDCConfirm -Message "Proceed with safe cleanup?" -Default $true)) {
        return
    }

    if ((Test-WDCAdministrator) -and (Test-WDCFeature -Feature RestorePoint)) {
        Write-WDCInfo "Creating system restore point..."
        try {
            Checkpoint-Computer -Description 'Windows Deep Cleaner - Safe Cleanup' -RestorePointType MODIFY_SETTINGS -ErrorAction SilentlyContinue
        }
        catch {
            Write-WDCWarning "Failed to create restore point. Continuing anyway."
        }
    }

    $script:StartTime = Get-Date
    $cleanupResults = Invoke-WDCSafeCleanup -Items $safeItems -ProgressCallback {
        param($status, $percent)
        Show-WDCProgress -Activity $status -PercentComplete $percent
    }

    $duration = (Get-Date) - $script:StartTime
    Write-Host ""
    Write-WDCSuccess "Safe cleanup completed!"
    Write-WDCLine -Message "  Space recovered: $($cleanupResults.RecoveredFormatted)" -ForegroundColor Green
    Write-WDCLine -Message "  Operations: $($cleanupResults.SuccessCount) succeeded, $($cleanupResults.FailCount) failed" -ForegroundColor White

    $script:LastCleanupResults = $cleanupResults
    $report = New-WDCReport -CleanupResults $cleanupResults -Duration $duration -ReportPath $script:LogPath
}

function Invoke-WDCDevelopmentCleanupFlow {
    <#
    .SYNOPSIS
        Runs the development cleanup flow.
    #>
    Write-WDCInfo "Scanning for development tools..."

    $devTools = Invoke-WDCDevCacheDetection

    if ($devTools.Count -eq 0) {
        Write-WDCInfo "No development tools detected."
        return
    }

    Write-WDCHorizontalRule -Title " Detected Development Tools "
    Write-Host ""
    foreach ($tool in $devTools) {
        Write-WDCLine -Message "  [$(Get-WDCChar 'CHECK')] $($tool.Name)" -ForegroundColor White
    }
    Write-Host ""

    if (-not (Read-WDCConfirm -Message "Clean development tool caches?" -Default $true)) {
        return
    }

    $script:StartTime = Get-Date
    $results = Invoke-WDCDevelopmentCleanup -Items $devTools -ProgressCallback {
        param($status, $percent)
        Show-WDCProgress -Activity $status -PercentComplete $percent
    }

    $duration = (Get-Date) - $script:StartTime
    Write-Host ""
    Write-WDCSuccess "Development cleanup completed!"

    $totalRecovered = ($results | Measure-Object -Property Recovered -Sum).Sum
    Write-WDCLine -Message "  Total recovered: $(Format-WDCFileSize $totalRecovered)" -ForegroundColor Green

    $script:LastCleanupResults = @{ TotalRecovered = $totalRecovered; Details = $results }
    $report = New-WDCReport -CleanupResults $results -Duration $duration -ReportPath $script:LogPath
}

function Invoke-WDCAdvancedCleanupFlow {
    <#
    .SYNOPSIS
        Runs the advanced cleanup flow.
    #>
    if ($null -eq $script:LastAnalysisResults) {
        Write-WDCWarning "No analysis data found. Run analysis first."
        if (Read-WDCConfirm -Message "Run analysis now?" -Default $true) {
            Invoke-WDCAnalysisFlow
        }
        if ($null -eq $script:LastAnalysisResults) { return }
    }

    if (-not (Test-WDCAdministrator)) {
        Write-WDCWarning "Advanced cleanup requires administrator privileges."
        if (-not (Read-WDCConfirm -Message "Continue anyway (some operations may fail)?" -Default $false)) {
            return
        }
    }

    $advancedItems = $script:LastAnalysisResults | Where-Object { $_.Risk -in 'Medium', 'High' -and $_.RecoverableSize -gt 0 }

    $additionalItems = @(
        @{ Name = 'Event Logs'; Risk = 'Medium' }
    )

    $allItems = $advancedItems + $additionalItems

    if ($allItems.Count -eq 0) {
        Write-WDCInfo "No advanced cleanup items found."
        return
    }

    Write-WDCHorizontalRule -Title " Advanced Cleanup Items "
    Write-Host ""
    foreach ($item in $allItems) {
        $sizeStr = if ($item.RecoverableSize) { Format-WDCFileSize -Bytes $item.RecoverableSize } else { 'Unknown' }
        Write-WDCLine -Message "  [$(Get-WDCChar 'GEAR')] $($item.Name) - $sizeStr ($($item.Risk) risk)" -ForegroundColor Yellow
    }
    Write-Host ""

    Write-WDCWarning "Advanced operations require careful consideration."
    if (-not (Read-WDCConfirm -Message "Proceed with advanced cleanup?" -Default $false)) {
        return
    }

    $script:StartTime = Get-Date
    $results = Invoke-WDCAdvancedCleanup -Items $allItems -ProgressCallback {
        param($status, $percent)
        Show-WDCProgress -Activity $status -PercentComplete $percent
    }

    $duration = (Get-Date) - $script:StartTime
    Write-Host ""
    Write-WDCSuccess "Advanced cleanup completed!"
    Write-WDCLog -Level INFO -Message "Advanced cleanup completed in $(Format-WDCDuration $duration)"
}

function Invoke-WDCExpertCleanupFlow {
    <#
    .SYNOPSIS
        Runs the expert cleanup flow. All operations require explicit confirmation.
    #>
    Write-WDCError "EXPERT CLEANUP MODE"
    Write-WDCWarning "These operations carry significant risk and cannot be easily undone."
    Write-Host ""

    $expertOptions = @(
        'DISM ResetBase',
        'Disable Hibernate',
        'CompactOS',
        'Old Driver Removal',
        'WSL Optimization',
        'Docker Prune All'
    )

    Write-WDCHorizontalRule -Title " Expert Operations "
    Write-Host ""
    for ($i = 0; $i -lt $expertOptions.Count; $i++) {
        Write-WDCLine -Message "  $($i + 1). $($expertOptions[$i])" -ForegroundColor Red
    }
    Write-Host ""
    Write-WDCLine -Message "  0. Return to Main Menu" -ForegroundColor Gray

    $selectedItems = @()
    $continueSelection = $true

    while ($continueSelection) {
        try {
            $input = Read-Host "  Select item to run (comma-separated, or 0 to return)"
            if ([string]::IsNullOrWhiteSpace($input) -or $input -eq '0') {
                $continueSelection = $false
            }
            else {
                $indices = $input -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ - 1 }
                foreach ($idx in $indices) {
                    if ($idx -ge 0 -and $idx -lt $expertOptions.Count) {
                        $selectedItems += @{ Name = $expertOptions[$idx] }
                    }
                }
                $continueSelection = $false
            }
        }
        catch {
            Write-WDCError "Invalid input. Try again."
        }
    }

    if ($selectedItems.Count -eq 0) { return }

    Write-WDCWarning "You have selected $($selectedItems.Count) expert operation(s)."
    Write-WDCWarning "Each will ask for confirmation individually."

    if (-not (Read-WDCConfirm -Message "Do you understand the risks and wish to proceed?" -Default $false)) {
        return
    }

    $script:StartTime = Get-Date
    $results = Invoke-WDCExpertCleanup -Items $selectedItems -ProgressCallback {
        param($status, $percent)
        Show-WDCProgress -Activity $status -PercentComplete $percent
    }

    $duration = (Get-Date) - $script:StartTime
    Write-Host ""
    Write-WDCInfo "Expert cleanup operations completed."
    Write-WDCLog -Level INFO -Message "Expert cleanup completed in $(Format-WDCDuration $duration)"
}

function Invoke-WDCCustomCleanupFlow {
    <#
    .SYNOPSIS
        Allows user to select individual cleanup items from analysis results.
    #>
    if ($null -eq $script:LastAnalysisResults) {
        Write-WDCWarning "No analysis data found. Run analysis first."
        if (Read-WDCConfirm -Message "Run analysis now?" -Default $true) {
            Invoke-WDCAnalysisFlow
        }
        if ($null -eq $script:LastAnalysisResults) { return }
    }

    $sorted = $script:LastAnalysisResults | Where-Object { $_.CurrentSize -ge 0 } | Sort-Object -Property CurrentSize -Descending

    Write-WDCHorizontalRule -Title " Custom Cleanup - Select Items "
    Write-Host ""
    Write-WDCInfo "Select items to clean by number (comma-separated):"
    Write-Host ""

    for ($i = 0; $i -lt $sorted.Count; $i++) {
        $item = $sorted[$i]
        $sizeStr = if ($item.RecoverableSize -gt 0) { Format-WDCFileSize -Bytes $item.RecoverableSize } else { '0 B' }
        $riskColor = switch ($item.Risk) { 'Low' { 'Green' } 'Medium' { 'Yellow' } 'High' { 'Red' } default { 'White' } }
        Write-Host "  $($i + 1). " -NoNewline
        Write-WDCLine -Message "$($item.Name) " -ForegroundColor White -NoNewline
        Write-Host "[$sizeStr] " -NoNewline
        Write-WDCLine -Message "[$($item.Risk)]" -ForegroundColor $riskColor
    }

    Write-Host ""
    Write-WDCLine -Message "  0. Cancel" -ForegroundColor Gray
    Write-Host ""

    try {
        $input = Read-Host "  Select items"
        if ([string]::IsNullOrWhiteSpace($input) -or $input -eq '0') { return }

        $indices = $input -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ - 1 }
        $selectedItems = $indices | Where-Object { $_ -ge 0 -and $_ -lt $sorted.Count } | ForEach-Object { $sorted[$_] }

        if ($selectedItems.Count -eq 0) {
            Write-WDCWarning "No valid items selected."
            return
        }

        $totalRecoverable = ($selectedItems | Measure-Object -Property RecoverableSize -Sum).Sum
        Write-Host ""
        Write-WDCInfo "Selected $($selectedItems.Count) item(s). Potential recovery: $(Format-WDCFileSize $totalRecoverable)."

        if (-not (Read-WDCConfirm -Message "Proceed with cleanup of selected items?" -Default $true)) {
            return
        }

        $script:StartTime = Get-Date

        $lowItems = $selectedItems | Where-Object { $_.Risk -eq 'Low' }
        $medHighItems = $selectedItems | Where-Object { $_.Risk -in 'Medium', 'High' }

        $allResults = @()
        if ($lowItems.Count -gt 0) {
            $r = Invoke-WDCSafeCleanup -Items $lowItems
            $allResults += $r
        }

        if ($medHighItems.Count -gt 0) {
            $r = Invoke-WDCAdvancedCleanup -Items $medHighItems
            $allResults += $r
        }

        $duration = (Get-Date) - $script:StartTime
        Write-WDCSuccess "Custom cleanup completed!"
    }
    catch {
        Write-WDCError "Custom cleanup error: $_"
    }
}

function Invoke-WDCLargestFoldersFlow {
    <#
    .SYNOPSIS
        Scans and displays the largest folders on the system.
    #>
    $scanPaths = Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty DeviceID

    if ($scanPaths.Count -eq 0) {
        Write-WDCError "No fixed drives found."
        return
    }

    Write-WDCInfo "Scanning for largest folders (this may take a while)..."
    Write-Host ""

    $allFolders = [System.Collections.ArrayList]::new()

    foreach ($drive in $scanPaths) {
        Write-WDCLine -Message "  Scanning $drive..." -ForegroundColor Gray
        $folders = Get-WDCLargestFolders -RootPath "$drive\" -Top 10 -MinSizeMB 100 -MaxDepth 2
        foreach ($f in $folders) { [void]$allFolders.Add($f) }
    }

    $sorted = $allFolders | Sort-Object -Property SizeBytes -Descending | Select-Object -First 20

    if ($sorted.Count -eq 0) {
        Write-WDCInfo "No large folders found (threshold: 100 MB)."
        return
    }

    Write-WDCHorizontalRule -Title " Largest Folders "
    Write-Host ""

    $rows = $sorted | ForEach-Object {
        @( (Split-Path -Path $_.Path -Parent | Split-Path -Leaf) + "\" + (Split-Path -Path $_.Path -Leaf), Format-WDCFileSize -Bytes $_.SizeBytes )
    }

    Show-WDCTable -Headers @("Folder", "Size") -Rows $rows
}

function Invoke-WDCHealthCheckFlow {
    <#
    .SYNOPSIS
        Runs the system health check flow.
    #>
    if (-not (Test-WDCAdministrator)) {
        Write-WDCWarning "Some health checks require administrator privileges."
        if (Read-WDCConfirm -Message "Continue with limited checks?" -Default $true) {
            Write-WDCInfo "Proceeding with available checks..."
        }
    }

    $script:StartTime = Get-Date

    Write-WDCInfo "Running system health diagnostics..."
    $script:LastHealthResults = Invoke-WDCHealthCheck -ProgressCallback {
        param($status, $percent)
        Show-WDCProgress -Activity $status -PercentComplete $percent
    }

    $duration = (Get-Date) - $script:StartTime
    Write-Host ""
    Write-WDCSuccess "Health check completed in $(Format-WDCDuration $duration)"

    $score = Get-WDCHealthScore -Results $script:LastHealthResults
    Write-Host ""

    Write-WDCHorizontalRule -Title " Health Check Results "
    Write-Host ""
    Write-WDCLine -Message "  Overall Score: $($score.Score)/100" -ForegroundColor $('Red', 'Yellow', 'Green')[[math]::Min(2, [math]::Floor($score.Score / 40))]
    Write-WDCLine -Message "  Passed: $($score.PassCount) | Warnings: $($score.WarningCount) | Failed: $($score.FailCount)" -ForegroundColor White
    Write-Host ""

    $issues = $script:LastHealthResults | Where-Object { $_.Status -in 'Warning', 'Fail' }
    if ($issues.Count -gt 0) {
        Write-WDCWarning "Issues found:"
        foreach ($issue in $issues) {
            $color = if ($issue.Status -eq 'Fail') { 'Red' } else { 'Yellow' }
            Write-WDCLine -Message "  [$(Get-WDCChar 'WARN')] $($issue.CheckName): $($issue.Details)" -ForegroundColor $color
            if ($issue.Suggestion) {
                Write-WDCLine -Message "       Suggestion: $($issue.Suggestion)" -ForegroundColor Gray
            }
        }
    }
    else {
        Write-WDCSuccess "No issues found. System is healthy."
    }

    $report = New-WDCReport -HealthResults $script:LastHealthResults -Duration $duration -ReportPath $script:LogPath
    Write-Host ""
    Write-WDCInfo "Report saved to $script:LogPath"
}

function Invoke-WDCSettingsFlow {
    <#
    .SYNOPSIS
        Displays and manages application settings.
    #>
    $config = Get-WDCConfiguration

    Write-WDCHorizontalRule -Title " Settings "
    Write-Host ""
    Write-WDCLine -Message "  Logging Enabled: $($config.Logging.Enabled)" -ForegroundColor White
    Write-WDCLine -Message "  Log Retention: $($config.Logging.RetentionDays) days" -ForegroundColor White
    Write-WDCLine -Message "  Color Output: $($config.UI.EnableColorOutput)" -ForegroundColor White
    Write-WDCLine -Message "  Unicode UI: $($config.UI.EnableUnicode)" -ForegroundColor White
    Write-WDCLine -Message "  Progress Bars: $($config.UI.EnableProgressBars)" -ForegroundColor White
    Write-WDCLine -Message "  Confirm Before Cleanup: $($config.Cleanup.ConfirmBeforeCleanup)" -ForegroundColor White
    Write-WDCLine -Message "  Analysis Depth: $($config.Analysis.MaxDepth) levels" -ForegroundColor White
    Write-Host ""

    $settingsOptions = @(
        'Toggle Color Output',
        'Toggle Unicode UI',
        'Toggle Progress Bars',
        'Toggle Confirm Prompts',
        'View All Settings (JSON)',
        'Return to Main Menu'
    )

    $sel = Show-WDCMenu -Options $settingsOptions -Footer ""

    switch ($sel) {
        0 { Write-WDCInfo "Toggle color output - edit Config\settings.json" }
        1 { Write-WDCInfo "Toggle Unicode - edit Config\settings.json" }
        2 { Write-WDCInfo "Toggle progress bars - edit Config\settings.json" }
        3 { Write-WDCInfo "Toggle confirm prompts - edit Config\settings.json" }
        4 {
            Write-Host ""
            Get-Content -Path $script:ConfigPath -Raw | Write-Host
        }
        default { return }
    }
}

function Invoke-WDCShowReportFlow {
    <#
    .SYNOPSIS
        Shows the last generated report.
    #>
    $reportFiles = Get-ChildItem -Path $script:LogPath -Filter 'WDC_Report_*.txt' -ErrorAction SilentlyContinue |
        Sort-Object -Property LastWriteTime -Descending

    if ($reportFiles.Count -eq 0) {
        Write-WDCInfo "No reports found. Run analysis or cleanup first."
        return
    }

    Write-WDCInfo "Displaying most recent report: $($reportFiles[0].Name)"
    Write-Host ""
    Get-Content -Path $reportFiles[0].FullName -Raw | Write-Host
}

# Entry point
Start-WDCApplication
