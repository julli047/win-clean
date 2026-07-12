BeforeAll {
    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    Import-Module (Join-Path $moduleRoot 'Modules\Core.psm1') -Force
}

Describe 'Get-WDCVersion' {
    It 'Returns a version string' {
        $ver = Get-WDCVersion
        $ver | Should -Not -BeNullOrEmpty
        $ver | Should -Match '\d+\.\d+\.\d+'
    }
}

Describe 'Get-WDCAppName' {
    It 'Returns the application name' {
        $name = Get-WDCAppName
        $name | Should -Not -BeNullOrEmpty
    }
}

Describe 'Get-WDCModuleRoot' {
    It 'Returns a valid directory path' {
        $path = Get-WDCModuleRoot
        $path | Should -Not -BeNullOrEmpty
        Test-Path $path | Should -Be $true
    }
}

Describe 'Get-WDCConfigPath' {
    It 'Returns a path to settings.json' {
        $path = Get-WDCConfigPath
        $path | Should -Not -BeNullOrEmpty
        $path | Should -Match 'settings\.json$'
    }
}

Describe 'Get-PowerShellVersionTable' {
    It 'Returns version information' {
        $ps = Get-PowerShellVersionTable
        $ps.Edition | Should -Not -BeNullOrEmpty
        $ps.Major | Should -BeGreaterThan 0
        $ps.PSVersion | Should -Not -BeNullOrEmpty
    }
}
