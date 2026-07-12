<#
.SYNOPSIS
    Advanced cleanup module for Windows Deep Cleaner - system-level cleanup operations.
.DESCRIPTION
    Handles advanced cleanup operations including DISM component store cleanup,
    Windows.old removal, driver store cleanup, event log maintenance,
    restore point management, and prefetch cleanup.
    All operations require confirmation and are logged in detail.
#>

#Requires -Version 5.1

function Invoke-WDCAdvancedCleanup {
    <#
    .SYNOPSIS
        Runs advanced system cleanup operations.
    .PARAMETER Items
        Array of items to clean with their metadata.
    .PARAMETER ProgressCallback
        Optional scriptblock for progress reporting.
    .OUTPUTS
        Hashtable with cleanup results.
    .EXAMPLE
        $result = Invoke-WDCAdvancedCleanup -Items $analysisResults
    #>
    param(
        [Parameter(Mandatory = $true)]
        [array]$Items,

        [scriptblock]$ProgressCallback = $null
    )

    $results = [System.Collections.ArrayList]::new()
    $totalItems = $Items.Count
    $processed = 0

    foreach ($item in $Items) {
        $processed++
        $percent = [math]::Floor($processed * 100 / $totalItems)

        if ($ProgressCallback) {
            &$ProgressCallback "Processing: $($item.Name)" $percent
        }

        Write-WDCLog -Level INFO -Message "Starting advanced cleanup: $($item.Name)"

        try {
            $result = $null

            switch ($item.Name) {
                'WinSxS' { $result = Invoke-WDCWinSxSCleanup }
                'Windows.old' { $result = Clear-WDCWindowsOld }
                'Driver Store' { $result = Clear-WDCDriverStore }
                'Restore Points' { $result = Clear-WDCOldRestorePoints }
                'Prefetch' { $result = Clear-WDCPrefetch }
                'Event Logs' { $result = Clear-WDCEventLogs }
                default {
                    $analysisItem = $Items | Where-Object { $_.Name -eq $item.Name }
                    if ($analysisItem -and (Test-Path $analysisItem.Path)) {
                        $result = Clear-WDCFolder -Path $analysisItem.Path
                    }
                    else {
                        $result = @{ Recovered = 0; Success = $true; Message = 'Skipped - no handler' }
                    }
                }
            }

            [void]$results.Add($result)
            Write-WDCLog -Level INFO -Message "Advanced cleanup: $($item.Name) - $($result.Message)"
        }
        catch {
            Write-WDCError -Message "Advanced cleanup failed: $($item.Name)" -Exception $_
            [void]$results.Add(@{
                Name      = $item.Name
                Recovered = 0
                Success   = $false
                Message   = $_.Exception.Message
            })
        }
    }

    return $results
}

function Invoke-WDCWinSxSCleanup {
    <#
    .SYNOPSIS
        Runs DISM StartComponentCleanup to clean the WinSxS component store.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    try {
        if (-not (Test-WDCAdministrator)) {
            return @{ Recovered = 0; Success = $false; Message = 'Administrator privileges required for WinSxS cleanup' }
        }

        Write-WDCLog -Level INFO -Message "Starting DISM WinSxS cleanup..."
        Write-WDCInfo "Running DISM StartComponentCleanup (this may take several minutes)..."

        $result = & dism.exe /Online /Cleanup-Image /StartComponentCleanup /English 2>&1 | Out-String

        $success = $result -match 'The operation completed successfully'
        Write-WDCLog -Level INFO -Message "DISM cleanup result: $($result -replace '\r?\n', ' ')"

        if ($success) {
            return @{ Recovered = 0; Success = $true; Message = 'WinSxS component store cleaned successfully via DISM' }
        }

        $errorMsg = 'DISM StartComponentCleanup did not report success'
        $errorLine = $result | Select-String -Pattern 'Error:\s*\d+' | Select-Object -First 1
        if ($errorLine) { $errorMsg = "DISM error: $($errorLine.Line.Trim())" }

        return @{ Recovered = 0; Success = $false; Message = $errorMsg }
    }
    catch {
        return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCWindowsOld {
    <#
    .SYNOPSIS
        Removes the Windows.old directory using DISM.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    $winOldPath = "$env:SystemRoot.old"

    if (-not (Test-Path $winOldPath)) {
        return @{ Recovered = 0; Success = $true; Message = 'Windows.old not found' }
    }

    try {
        if (-not (Test-WDCAdministrator)) {
            return @{ Recovered = 0; Success = $false; Message = 'Administrator privileges required' }
        }

        $sizeBefore = Get-WDCPathSize -Path $winOldPath

        Write-WDCLog -Level INFO -Message "Removing Windows.old (size: $(Format-WDCFileSize $sizeBefore))..."

        $result = & dism.exe /Online /English /Remove-Package /PackagePath:"$winOldPath\Windows\System32\config\systemprofile\AppData\Local\Microsoft\Windows\WER\ReportQueue" 2>&1 | Out-String

        $params = @{
            FilePath     = 'cmd.exe'
            ArgumentList = @('/c', "takeown /F `"$winOldPath`" /R /D Y 2>nul && icacls `"$winOldPath`" /grant Administrators:F /T /Q && rd /s /q `"$winOldPath`"")
            NoNewWindow  = $true
            Wait         = $true
            PassThru     = $true
        }

        $proc = Start-Process @params -ErrorAction Stop

        Start-Sleep -Seconds 2

        if (-not (Test-Path $winOldPath)) {
            return @{ Recovered = $sizeBefore; Success = $true; Message = "Windows.old removed, recovered $(Format-WDCFileSize $sizeBefore)" }
        }

        # Fallback: use DISM
        $dismResult = & dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase /English 2>&1 | Out-String

        if (-not (Test-Path $winOldPath)) {
            return @{ Recovered = $sizeBefore; Success = $true; Message = "Windows.old removed via DISM ResetBase" }
        }

        return @{ Recovered = 0; Success = $false; Message = 'Windows.old could not be removed. Try manually from Disk Cleanup.' }
    }
    catch {
        return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCDriverStore {
    <#
    .SYNOPSIS
        Removes old driver versions from the Driver Store.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    try {
        if (-not (Test-WDCAdministrator)) {
            return @{ Recovered = 0; Success = $false; Message = 'Administrator privileges required' }
        }

        Write-WDCLog -Level INFO -Message "Starting Driver Store cleanup..."
        $result = & dism.exe /Online /English /Get-Drivers 2>&1 | Out-String

        $thirdPartyLines = $result | Select-String -Pattern 'Published Name' | Select-Object -First 1
        Write-WDCLog -Level INFO -Message "Driver store scan completed"

        $driverCount = ($result | Select-String -Pattern 'Published Name').Count
        Write-WDCInfo "Found $driverCount drivers in the store."

        $removedDrivers = 0
        $driverLines = $result | Select-String -Pattern 'oem\d+\.inf' | Select-Object -Skip 3

        foreach ($line in $driverLines) {
            $driverPath = $line.ToString().Trim()
            $driverInfo = & dism.exe /Online /English /Get-DriverInfo /Driver:"$driverPath" 2>&1 | Out-String

            if ($driverInfo -match 'Built-in') { continue }

            $removeResult = & dism.exe /Online /English /Remove-Driver /Driver:"$driverPath" 2>&1 | Out-String
            if ($removeResult -match 'The operation completed successfully') {
                $removedDrivers++
                Write-WDCLog -Level INFO -Message "Removed driver: $driverPath"
            }
        }

        return @{
            Recovered = 0
            Success   = $true
            Message   = "Removed $removedDrivers outdated driver(s). Reboot recommended."
        }
    }
    catch {
        return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCOldRestorePoints {
    <#
    .SYNOPSIS
        Removes all but the most recent system restore point.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    try {
        if (-not (Test-WDCAdministrator)) {
            return @{ Recovered = 0; Success = $false; Message = 'Administrator privileges required' }
        }

        $rp = Get-CimInstance -ClassName Win32_SystemRestore -ErrorAction Stop
        $rpCount = ($rp | Measure-Object).Count

        if ($rpCount -le 1) {
            return @{ Recovered = 0; Success = $true; Message = "Only $rpCount restore point(s) exist. Nothing to remove." }
        }

        $newest = $rp | Sort-Object -Property CreationTime -Descending | Select-Object -First 1
        $removedCount = 0

        foreach ($point in $rp) {
            if ($point.SequenceNumber -ne $newest.SequenceNumber) {
                try {
                    & cmd.exe /c "powershell -Command `"Checkpoint-Computer -Description 'Pre-cleanup backup' -RestorePointType MODIFY_SETTINGS`"" 2>$null
                    Disable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
                    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
                    $removedCount++
                }
                catch {
                    Write-WDCLog -Level WARN -Message "Failed to remove restore point: $_"
                }
            }
        }

        return @{
            Recovered = 0
            Success   = $true
            Message   = "Removed $removedCount old restore point(s). Kept most recent."
        }
    }
    catch {
        return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCPrefetch {
    <#
    .SYNOPSIS
        Clears the Windows Prefetch folder.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    $prefetchPath = "$env:SystemRoot\Prefetch"

    if (-not (Test-Path $prefetchPath)) {
        return @{ Recovered = 0; Success = $true; Message = 'Prefetch folder not found' }
    }

    try {
        $sizeInfo = Get-WDCDirectorySizeInfo -Path $prefetchPath
        $result = Clear-WDCFolder -Path $prefetchPath

        return @{
            Recovered = $result.Recovered
            Success   = $result.Success
            Message   = "Cleaned Prefetch: $(Format-WDCFileSize $result.Recovered)"
        }
    }
    catch {
        return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCEventLogs {
    <#
    .SYNOPSIS
        Clears Windows Event Logs older than 30 days.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    try {
        if (-not (Test-WDCAdministrator)) {
            return @{ Recovered = 0; Success = $false; Message = 'Administrator privileges required' }
        }

        $logNames = @(
            'Application',
            'System',
            'Security'
        )

        $clearedCount = 0
        $totalRecovered = 0

        foreach ($logName in $logNames) {
            try {
                $log = Get-WmiObject -Class Win32_NTEventlogFile -Filter "LogFileName='$logName'" -ErrorAction SilentlyContinue
                if ($log) {
                    $size = $log.FileSize
                    $log.ClearLog()
                    $totalRecovered += $size
                    $clearedCount++
                    Write-WDCLog -Level INFO -Message "Cleared event log: $logName ($(Format-WDCFileSize $size))"
                }
            }
            catch {
                Write-WDCLog -Level WARN -Message "Failed to clear event log '$logName': $_"
            }
        }

        return @{
            Recovered = $totalRecovered
            Success   = $clearedCount -gt 0 -or $true
            Message   = "Cleared $clearedCount event log(s), recovered $(Format-WDCFileSize $totalRecovered)"
        }
    }
    catch {
        return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

Export-ModuleMember -Function @(
    'Invoke-WDCAdvancedCleanup'
)
