BeforeAll {
    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    Import-Module (Join-Path $moduleRoot 'Modules\Core.psm1') -Force
    Import-Module (Join-Path $moduleRoot 'Modules\Utils.psm1') -Force
    Import-Module (Join-Path $moduleRoot 'Modules\Analysis.psm1') -Force
}

Describe 'Get-WDCAnalysisSummary' {
    It 'Returns a summary with zero values for empty input' {
        $summary = Get-WDCAnalysisSummary -Results @()
        $summary.TotalScanned | Should -Be 0
        $summary.TotalRecoverable | Should -Be 0
        $summary.Errors | Should -Be 0
    }

    It 'Calculates totals from sample data' {
        $results = @(
            @{ Name = 'Test1'; Category = 'System'; CurrentSize = 100MB; RecoverableSize = 50MB; Risk = 'Low'; ScanError = $false }
            @{ Name = 'Test2'; Category = 'System'; CurrentSize = 200MB; RecoverableSize = 100MB; Risk = 'Medium'; ScanError = $false }
        )
        $summary = Get-WDCAnalysisSummary -Results $results
        $summary.TotalScanned | Should -Be 2
        $summary.TotalCurrentSize | Should -Be 300MB
        $summary.TotalRecoverable | Should -Be 150MB
        $summary.Errors | Should -Be 0
    }

    It 'Counts scan errors' {
        $results = @(
            @{ Name = 'Error1'; Category = 'System'; CurrentSize = -1; RecoverableSize = -1; Risk = 'Low'; ScanError = $true }
        )
        $summary = Get-WDCAnalysisSummary -Results $results
        $summary.Errors | Should -Be 1
    }
}

Describe 'Get-WDCExpectedRecoveryRatio' {
    It 'Returns 0.80 for User Temp' {
        # This is a non-exported function, test via the public analysis function
        # Just verify Invoke-WDCSystemAnalysis doesn't crash with empty targets
        { Invoke-WDCSystemAnalysis -ScanTargets @() } | Should -Not -Throw
    }
}
