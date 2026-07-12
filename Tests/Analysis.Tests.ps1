BeforeAll {
    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    Import-Module (Join-Path $moduleRoot 'Modules\Core.psm1') -Force
    Import-Module (Join-Path $moduleRoot 'Modules\Utils.psm1') -Force
    Import-Module (Join-Path $moduleRoot 'Modules\Analysis.psm1') -Force
}

function New-TestResult {
    param($Name = 'Test', $Category = 'System', $CurrentSize = 0, $RecoverableSize = 0, $Risk = 'Low', $ScanError = $false)
    return @{ Name = $Name; Category = $Category; CurrentSize = $CurrentSize; RecoverableSize = $RecoverableSize; Risk = $Risk; ScanError = $ScanError }
}

Describe 'Get-WDCAnalysisSummary' {
    It 'Returns a summary with zero values for empty input' {
        $summary = Get-WDCAnalysisSummary -Results @()
        $summary.TotalScanned | Should -Be 0
        $summary.TotalRecoverable | Should -Be 0
        $summary.Errors | Should -Be 0
    }

    It 'Calculates totals from sample data' {
        $items = @(
            New-TestResult -Name Test1 -CurrentSize 104857600 -RecoverableSize 52428800 -Risk Low -ScanError $false
            New-TestResult -Name Test2 -CurrentSize 209715200 -RecoverableSize 104857600 -Risk Medium -ScanError $false
        )
        $summary = Get-WDCAnalysisSummary -Results $items
        $summary.TotalScanned | Should -Be 2
        $summary.TotalCurrentSize | Should -Be 314572800
        $summary.TotalRecoverable | Should -Be 157286400
        $summary.Errors | Should -Be 0
    }

    It 'Counts scan errors' {
        $items = @(
            New-TestResult -Name Error1 -CurrentSize 100 -RecoverableSize 50 -Risk Low -ScanError $true
            New-TestResult -Name Good1 -CurrentSize 200 -RecoverableSize 100 -Risk Low -ScanError $false
        )
        $summary = Get-WDCAnalysisSummary -Results $items
        $summary.Errors | Should -Be 1
    }
}

Describe 'Invoke-WDCSystemAnalysis' {
    It 'Does not crash with empty targets' {
        { Invoke-WDCSystemAnalysis -ScanTargets @() } | Should -Not -Throw
    }
}
