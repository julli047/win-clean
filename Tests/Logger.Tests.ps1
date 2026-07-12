BeforeAll {
    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    $testLogPath = Join-Path $env:TEMP 'win-clean-test-logs'
    Import-Module (Join-Path $moduleRoot 'Modules\Logger.psm1') -Force
}

Describe 'Initialize-WDCLogger' {
    AfterAll {
        if (Test-Path $testLogPath) { Remove-Item $testLogPath -Recurse -Force }
    }

    It 'Creates the log directory' {
        Initialize-WDCLogger -LogPath $testLogPath
        Test-Path $testLogPath | Should -Be $true
    }

    It 'Creates a log file' {
        $files = Get-ChildItem $testLogPath -Filter 'WDC_*.log'
        $files.Count | Should -BeGreaterThan 0
    }
}

Describe 'Write-WDCLog' {
    It 'Writes log entries without throwing' {
        { Write-WDCLog -Level INFO -Message 'Test message' } | Should -Not -Throw
        { Write-WDCLog -Level WARN -Message 'Test warning' } | Should -Not -Throw
        { Write-WDCLog -Level ERROR -Message 'Test error' } | Should -Not -Throw
    }
}

Describe 'Invoke-WDCLogCleanup' {
    It 'Handles missing directory gracefully' {
        { Invoke-WDCLogCleanup -RetentionDays 1 -LogPath 'C:\NonExistentPath' } | Should -Not -Throw
    }
}

Describe 'Close-WDCLogger' {
    It 'Closes without throwing' {
        { Close-WDCLogger } | Should -Not -Throw
    }
}

AfterAll {
    if (Test-Path $testLogPath) { Remove-Item $testLogPath -Recurse -Force -ErrorAction SilentlyContinue }
}
