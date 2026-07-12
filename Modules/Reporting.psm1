<#
.SYNOPSIS
    Reporting module for Windows Deep Cleaner - generates clean-up reports.
.DESCRIPTION
    Creates detailed reports from analysis and cleanup operations including
    space recovery summaries, execution times, and recommendations.
    Produces both console output and log reports.
#>

#Requires -Version 5.1

function New-WDCReport {
    param(
        [array]$AnalysisResults = @(),
        [array]$CleanupResults = @(),
        [array]$HealthResults = @(),
        [TimeSpan]$Duration = [TimeSpan]::Zero,
        [string]$ReportPath = ''
    )

    $report = @{
        Timestamp        = Get-WDCTimestamp
        Duration         = Format-WDCDuration -TimeSpan $Duration
        DurationRaw      = $Duration
        Analysis         = $null
        Cleanup          = $null
        Health           = $null
        Recommendations  = @()
    }

    if ($AnalysisResults.Count -gt 0) {
        $report.Analysis = Get-WDCAnalysisReport -Results $AnalysisResults
        $report.Recommendations += Get-WDCRecommendations -Results $AnalysisResults
    }

    if ($CleanupResults.Count -gt 0) {
        $report.Cleanup = Get-WDCCleanupReport -Results $CleanupResults
    }

    if ($HealthResults.Count -gt 0) {
        $report.Health = Get-WDCHealthReport -Results $HealthResults
    }

    if ($ReportPath) {
        Save-WDCReport -Report $report -Path $ReportPath
    }

    return $report
}

function Get-WDCAnalysisReport {
    param([array]$Results)
    $summary = Get-WDCAnalysisSummary -Results $Results
    return @{
        Summary           = $summary
        Items             = $Results
        TotalScanned      = $summary.TotalScanned
        TotalCurrentSize  = $summary.TotalCurrentSize
        TotalRecoverable  = $summary.TotalRecoverable
        CurrentFormatted  = Format-WDCFileSize -Bytes $summary.TotalCurrentSize
        RecoverFormatted  = Format-WDCFileSize -Bytes $summary.TotalRecoverable
        ScanDate          = $summary.ScanTimestamp
        Categories        = $summary.Categories
    }
}

function Get-WDCCleanupReport {
    param([array]$Results)
    $totalRecovered = ($Results | Where-Object { $_.Recovered -gt 0 } | Measure-Object -Property Recovered -Sum).Sum
    $successCount = ($Results | Where-Object { $_.Success }).Count
    $failCount = ($Results | Where-Object { -not $_.Success }).Count
    return @{
        TotalRecovered      = [long]$totalRecovered
        RecoveredFormatted  = Format-WDCFileSize -Bytes $totalRecovered
        SuccessfulOps       = $successCount
        FailedOps           = $failCount
        TotalOps            = $Results.Count
        Details             = $Results
    }
}

function Get-WDCHealthReport {
    param([array]$Results)
    $score = Get-WDCHealthScore -Results $Results
    $failures = $Results | Where-Object { $_.Status -in 'Warning', 'Fail' }
    return @{
        Score           = $score.Score
        PassCount       = $score.PassCount
        WarningCount    = $score.WarningCount
        FailCount       = $score.FailCount
        Recommendation  = $score.Recommendation
        Failures        = $failures
        AllChecks       = $Results
    }
}

function Get-WDCRecommendations {
    param([array]$Results)
    $recommendations = [System.Collections.ArrayList]::new()
    $sorted = $Results | Where-Object { $_.RecoverableSize -gt 0 } | Sort-Object -Property RecoverableSize -Descending
    foreach ($item in $sorted) {
        [void]$recommendations.Add("[$(Format-WDCFileSize $item.RecoverableSize)] $($item.Name) - $($item.Risk) risk")
    }
    return $recommendations
}

function Show-WDCReport {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Report
    )

    Write-WDCHeader -Title "Windows Deep Cleaner - Report"
    Write-WDCLine -Message "  Date: $($Report.Timestamp)" -ForegroundColor White
    Write-WDCLine -Message "  Duration: $($Report.Duration)" -ForegroundColor White
    Write-Host ""

    if ($Report.Analysis) {
        Write-WDCHorizontalRule -Title " Analysis Summary "
        $analysis = $Report.Analysis
        $rowObjects = @()
        foreach ($item in $analysis.Items) {
            $currentStr = if ($item.CurrentSize -ge 0) { Format-WDCFileSize -Bytes $item.CurrentSize } else { 'Error' }
            $recoverStr = if ($item.RecoverableSize -gt 0) { Format-WDCFileSize -Bytes $item.RecoverableSize } else { '0 B' }
            $rowObjects += @($item.Name, $currentStr, $recoverStr, $item.Risk)
        }
        if ($rowObjects.Count -gt 0) {
            $rows = for ($i = 0; $i -lt $rowObjects.Count; $i += 4) {
                @($rowObjects[$i], $rowObjects[$i+1], $rowObjects[$i+2], $rowObjects[$i+3])
            }
            Show-WDCTable -Headers @("Target", "Current", "Recoverable", "Risk") -Rows $rows
        }
        Write-Host ""
        Write-WDCLine -Message "  Total Scanned: $($analysis.TotalScanned)" -ForegroundColor Cyan
        Write-WDCLine -Message "  Total Current: $($analysis.CurrentFormatted)" -ForegroundColor Yellow
        Write-WDCLine -Message "  Potential Recovery: $($analysis.RecoverFormatted)" -ForegroundColor Green
        Write-Host ""
    }

    if ($Report.Cleanup) {
        Write-WDCHorizontalRule -Title " Cleanup Results "
        $cleanup = $Report.Cleanup
        Write-WDCLine -Message "  Operations: $($cleanup.SuccessfulOps) succeeded, $($cleanup.FailedOps) failed" -ForegroundColor White
        Write-WDCLine -Message "  Total Space Recovered: $($cleanup.RecoveredFormatted)" -ForegroundColor Green
        Write-Host ""
    }

    if ($Report.Health) {
        Write-WDCHorizontalRule -Title " Health Check "
        $health = $Report.Health
        Write-WDCLine -Message "  Health Score: $($health.Score)/100" -ForegroundColor Cyan
        Write-WDCLine -Message "  Passed: $($health.PassCount) | Warnings: $($health.WarningCount) | Failed: $($health.FailCount)" -ForegroundColor White
        if ($health.Failures.Count -gt 0) {
            Write-Host ""
            Write-WDCWarning "Items requiring attention:"
            foreach ($failure in $health.Failures) {
                $icon = if ($failure.Status -eq 'Fail') { Get-WDCChar 'CROSS' } else { Get-WDCChar 'WARN' }
                $color = if ($failure.Status -eq 'Fail') { 'Red' } else { 'Yellow' }
                Write-WDCLine -Message "    $icon $($failure.CheckName): $($failure.Details)" -ForegroundColor $color
                if ($failure.Suggestion) {
                    Write-WDCLine -Message "       -> $($failure.Suggestion)" -ForegroundColor Gray
                }
            }
        }
        Write-Host ""
    }

    if ($Report.Recommendations.Count -gt 0) {
        Write-WDCHorizontalRule -Title " Recommendations "
        Write-Host ""
        $sorted = $Report.Recommendations | Sort-Object -Descending
        $count = [math]::Min(10, $sorted.Count)
        for ($i = 0; $i -lt $count; $i++) {
            Write-WDCLine -Message "  $($i + 1). $($sorted[$i])" -ForegroundColor White
        }
        Write-Host ""
    }

    Write-WDCHorizontalRule
    Write-WDCSuccess "Report generated at $($Report.Timestamp)"
}

function Save-WDCReport {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Report,
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    try {
        if (-not (Test-Path -Path $Path)) {
            New-Item -Path $Path -ItemType Directory -Force | Out-Null
        }

        $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $txtPath = Join-Path -Path $Path -ChildPath "WDC_Report_$timestamp.txt"
        $jsonPath = Join-Path -Path $Path -ChildPath "WDC_Report_$timestamp.json"

        $reportContent = "===========================================`r`n"
        $reportContent += " Windows Deep Cleaner - Report`r`n"
        $reportContent += " Generated: $($Report.Timestamp)`r`n"
        $reportContent += " Duration: $($Report.Duration)`r`n"
        $reportContent += "===========================================`r`n`r`n"

        if ($Report.Analysis) {
            $a = $Report.Analysis
            $reportContent += "=== ANALYSIS ===`r`n"
            $reportContent += "Scanned: $($a.TotalScanned) targets`r`n"
            $reportContent += "Current: $($a.CurrentFormatted)`r`n"
            $reportContent += "Recoverable: $($a.RecoverFormatted)`r`n`r`n"
            foreach ($item in $a.Items) {
                $cStr = if ($item.CurrentSize -ge 0) { Format-WDCFileSize -Bytes $item.CurrentSize } else { 'Error' }
                $rStr = if ($item.RecoverableSize -gt 0) { Format-WDCFileSize -Bytes $item.RecoverableSize } else { '0 B' }
                $reportContent += "  [$($item.Risk)] $($item.Name): $cStr -> $rStr recoverable`r`n"
            }
            $reportContent += "`r`n"
        }

        if ($Report.Cleanup) {
            $c = $Report.Cleanup
            $reportContent += "=== CLEANUP ===`r`n"
            $reportContent += "Operations: $($c.SuccessfulOps) success, $($c.FailedOps) failed`r`n"
            $reportContent += "Space Recovered: $($c.RecoveredFormatted)`r`n`r`n"
        }

        if ($Report.Health) {
            $h = $Report.Health
            $reportContent += "=== HEALTH CHECK ===`r`n"
            $reportContent += "Score: $($h.Score)/100`r`n"
            $reportContent += "$($h.PassCount) passed, $($h.WarningCount) warnings, $($h.FailCount) failed`r`n"
            $reportContent += "Recommendation: $($h.Recommendation)`r`n`r`n"
        }

        $reportContent += "=== RECOMMENDATIONS ===`r`n"
        foreach ($rec in $Report.Recommendations) {
            $reportContent += "  - $rec`r`n"
        }

        $reportContent | Out-File -FilePath $txtPath -Encoding utf8
        $Report | ConvertTo-Json -Depth 5 | Out-File -FilePath $jsonPath -Encoding utf8
        Write-WDCLog -Level INFO -Message "Report saved: $txtPath"
        return @{ TxtPath = $txtPath; JsonPath = $jsonPath }
    }
    catch {
        Write-WDCError -Message "Failed to save report" -Exception $_
        return $null
    }
}

Export-ModuleMember -Function @(
    'New-WDCReport',
    'Show-WDCReport',
    'Save-WDCReport'
)
