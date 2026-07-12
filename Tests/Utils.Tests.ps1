BeforeAll {
    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    Import-Module (Join-Path $moduleRoot 'Modules\Utils.psm1') -Force
}

Describe 'Format-WDCFileSize' {
    It 'Returns "0 B" for zero bytes' {
        Format-WDCFileSize -Bytes 0 | Should -Be '0 B'
    }

    It 'Returns bytes for values under 1 KB' {
        Format-WDCFileSize -Bytes 500 | Should -Be '500 B'
    }

    It 'Returns KB for values between 1 KB and 1 MB' {
        $result = Format-WDCFileSize -Bytes 2048
        $result | Should -Match '2\.00 KB'
    }

    It 'Returns MB for values between 1 MB and 1 GB' {
        $result = Format-WDCFileSize -Bytes 5242880
        $result | Should -Match '5\.00 MB'
    }

    It 'Returns GB for values over 1 GB' {
        $result = Format-WDCFileSize -Bytes 2147483648
        $result | Should -Match '2\.00 GB'
    }

    It 'Handles negative values gracefully' {
        Format-WDCFileSize -Bytes -1 | Should -Be '0 B'
    }
}

Describe 'Format-WDCDuration' {
    It 'Returns seconds for short durations' {
        $ts = New-TimeSpan -Seconds 45
        Format-WDCDuration -TimeSpan $ts | Should -Be '45s'
    }

    It 'Includes minutes when applicable' {
        $ts = New-TimeSpan -Minutes 2 -Seconds 34
        Format-WDCDuration -TimeSpan $ts | Should -Be '2m 34s'
    }

    It 'Includes hours when applicable' {
        $ts = New-TimeSpan -Hours 1 -Minutes 5
        Format-WDCDuration -TimeSpan $ts | Should -Be '1h 5m'
    }

    It 'Includes days when applicable' {
        $ts = New-TimeSpan -Days 3 -Hours 2
        Format-WDCDuration -TimeSpan $ts | Should -Be '3d 2h'
    }
}

Describe 'Get-WDCResolvedPath' {
    It 'Expands system environment variables' {
        $result = Get-WDCResolvedPath -Path '%TEMP%'
        $result | Should -Not -BeNullOrEmpty
        $result | Should -Not -Be '%TEMP%'
    }

    It 'Returns the path unchanged if no variables present' {
        $result = Get-WDCResolvedPath -Path 'C:\Test\Path'
        $result | Should -Be 'C:\Test\Path'
    }
}

Describe 'Get-WDCUserFolder' {
    It 'Resolves the Temp folder' {
        $result = Get-WDCUserFolder -Folder Temp
        $result | Should -Not -BeNullOrEmpty
    }

    It 'Resolves the Desktop folder' {
        $result = Get-WDCUserFolder -Folder Desktop
        $result | Should -Not -BeNullOrEmpty
    }
}

Describe 'Get-WDCTimestamp' {
    It 'Returns a non-empty string' {
        $result = Get-WDCTimestamp
        $result | Should -Not -BeNullOrEmpty
    }

    It 'Includes date and time' {
        $result = Get-WDCTimestamp
        $result | Should -Match '\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}'
    }
}

Describe 'Convert-WDCToBytes' {
    It 'Converts KB to bytes' { Convert-WDCToBytes '1 KB' | Should -Be 1024 }
    It 'Converts MB to bytes' { Convert-WDCToBytes '1 MB' | Should -Be 1048576 }
    It 'Converts GB to bytes' { Convert-WDCToBytes '1 GB' | Should -Be 1073741824 }
    It 'Throws on invalid format' {
        { Convert-WDCToBytes 'invalid' } | Should -Throw
    }
}
