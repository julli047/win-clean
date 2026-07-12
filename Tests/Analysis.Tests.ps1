BeforeAll {
    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    Import-Module (Join-Path $moduleRoot 'Modules\Core.psm1') -Force
    Import-Module (Join-Path $moduleRoot 'Modules\Utils.psm1') -Force
    Import-Module (Join-Path $moduleRoot 'Modules\Analysis.psm1') -Force
}

Describe 'Get-WDCAnalysisSummary' {
    It 'Returns zeros for empty input' {
        $s = Get-WDCAnalysisSummary -Results @()
        $s.TotalScanned | Should -Be 0
        $s.TotalRecoverable | Should -Be 0
        $s.Errors | Should -Be 0
    }

    It 'Counts scan errors' {
        $data = @()
        $data += @{ Name = 'Err1'; Category = 'System'; CurrentSize = 100; RecoverableSize = 50; Risk = 'Low'; ScanError = $true }
        $data += @{ Name = 'Ok1'; Category = 'System'; CurrentSize = 200; RecoverableSize = 100; Risk = 'Low'; ScanError = $false }

        $s = Get-WDCAnalysisSummary -Results $data
        $s.Errors | Should -Be 1
    }
}

Describe 'Invoke-WDCSystemAnalysis' {
    It 'Does not crash with empty targets' {
        { Invoke-WDCSystemAnalysis -ScanTargets @() } | Should -Not -Throw
    }
}
