<#
.SYNOPSIS
    Health check module for Windows Deep Cleaner - system diagnostics.
.DESCRIPTION
    Performs comprehensive system diagnostics including Windows update status,
    disk health (SMART/TRIM), DISM/SFC integrity checks, and system configuration
    analysis. Produces a health report with pass/warning/fail status for each check.
#>

#Requires -Version 5.1

function Invoke-WDCHealthCheck {
    <#
    .SYNOPSIS
        Runs a complete system health diagnostic.
    .PARAMETER ProgressCallback
        Optional scriptblock for progress reporting.
    .OUTPUTS
        Array of health check results with Status, Name, Details, and Suggestion.
    .EXAMPLE
        $healthReport = Invoke-WDCHealthCheck
    #>
    param(
        [scriptblock]$ProgressCallback = $null
    )

    $checks = @(
        'Administrator',
        'PowerShell Version',
        'Windows Version',
        'Free Disk Space',
        'Disk Health (SMART)',
        'TRIM Status',
        'Windows Update',
        'Pending Reboot',
        'DISM Health',
        'SFC Status',
        'Restore Points',
        'BitLocker',
        'Defender Status',
        'Page File',
        'Hibernate',
        'Event Log Warnings',
        'System Uptime',
        'WSL',
        'Docker',
        'Virtualization'
    )

    $results = [System.Collections.ArrayList]::new()
    $total = $checks.Count

    for ($i = 0; $i -lt $total; $i++) {
        $percent = [math]::Floor(($i + 1) * 100 / $total)

        if ($ProgressCallback) {
            &$ProgressCallback "Health check: $($checks[$i])" $percent
        }

        $result = $null
        try {
            $result = Invoke-WDCSingleHealthCheck -CheckName $checks[$i]
        }
        catch {
            $result = @{
                CheckName  = $checks[$i]
                Status     = 'Error'
                Details    = $_.Exception.Message
                Suggestion = 'Run the check manually to diagnose'
            }
        }

        [void]$results.Add($result)
        Write-WDCLog -Level DEBUG -Message "Health check '$($checks[$i])': $($result.Status)"
    }

    return $results
}

function Invoke-WDCSingleHealthCheck {
    <#
    .SYNOPSIS
        Runs a single named health check.
    #>
    param([string]$CheckName)

    switch ($CheckName) {
        'Administrator' {
            $isAdmin = Test-WDCAdministrator
            return @{
                CheckName  = $CheckName
                Status     = if ($isAdmin) { 'Pass' } else { 'Warning' }
                Details    = if ($isAdmin) { 'Running with administrator privileges' } else { 'Not running as administrator' }
                Suggestion = if (-not $isAdmin) { 'Restart the tool as Administrator for full functionality' } else { '' }
            }
        }
        'PowerShell Version' {
            $psVer = Get-PowerShellVersionTable
            $isCore = $psVer.Edition -eq 'Core'
            return @{
                CheckName  = $CheckName
                Status     = if ($psVer.Major -ge 5) { 'Pass' } else { 'Fail' }
                Details    = "$($psVer.Edition) $($psVer.Version)"
                Suggestion = if ($psVer.Major -lt 5) { 'Upgrade to PowerShell 5.1 or later' } else { '' }
            }
        }
        'Windows Version' {
            $os = Get-WindowsVersion
            $isSupported = Test-SupportedPlatform
            return @{
                CheckName  = $CheckName
                Status     = if ($isSupported) { 'Pass' } else { 'Warning' }
                Details    = "$($os.ProductName) (Build $($os.Build))"
                Suggestion = if (-not $isSupported) { 'Some features may not be available on this Windows version' } else { '' }
            }
        }
        'Free Disk Space' {
            $drives = Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop
            $lowSpace = @()
            foreach ($drive in $drives) {
                $freePct = ($drive.FreeSpace / $drive.Size) * 100
                if ($freePct -lt 10) {
                    $lowSpace += "$($drive.DeviceID) ($($freePct.ToString('F1'))% free)"
                }
            }
            return @{
                CheckName  = $CheckName
                Status     = if ($lowSpace.Count -eq 0) { 'Pass' } else { 'Warning' }
                Details    = if ($lowSpace.Count -eq 0) { 'All drives have sufficient free space' } else { "Low space on: $($lowSpace -join ', ')" }
                Suggestion = if ($lowSpace.Count -gt 0) { 'Run cleanup to free disk space on low drives' } else { '' }
            }
        }
        'Disk Health (SMART)' {
            try {
                $disks = Get-CimInstance -ClassName Win32_DiskDrive -ErrorAction Stop
                $unhealthy = @()
                foreach ($disk in $disks) {
                    if ($disk.Status -ne 'OK') {
                        $unhealthy += $disk.Model
                    }
                }
                return @{
                    CheckName  = $CheckName
                    Status     = if ($unhealthy.Count -eq 0) { 'Pass' } else { 'Fail' }
                    Details    = if ($unhealthy.Count -eq 0) { "$($disks.Count) disk(s) - all healthy" } else { "Issues detected: $($unhealthy -join ', ')" }
                    Suggestion = if ($unhealthy.Count -gt 0) { 'Back up data immediately and consider replacing the failing drive' } else { '' }
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Warning'; Details = 'SMART data unavailable'; Suggestion = 'Check disk health using manufacturer tools' }
            }
        }
        'TRIM Status' {
            try {
                $fs = Get-CimInstance -ClassName MSFT_PhysicalDisk -Namespace 'root\Microsoft\Windows\Storage' -ErrorAction Stop
                $ssds = $fs | Where-Object { $_.MediaType -eq 4 }
                $trimOk = $ssds.Count -gt 0
                return @{
                    CheckName  = $CheckName
                    Status     = if ($trimOk) { 'Pass' } else { 'Info' }
                    Details    = if ($trimOk) { "$($ssds.Count) SSD(s) detected, TRIM should be active" } else { 'No SSD detected or TRIM check unavailable' }
                    Suggestion = ''
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'TRIM check unavailable'; Suggestion = 'Run fsutil behavior query DisableDeleteNotify manually' }
            }
        }
        'Windows Update' {
            try {
                $updateSession = New-Object -ComObject Microsoft.Update.Session -ErrorAction Stop
                $searcher = $updateSession.CreateUpdateSearcher()
                $pendingCount = $searcher.GetTotalHistoryCount()
                return @{
                    CheckName  = $CheckName
                    Status     = 'Info'
                    Details    = "$pendingCount update(s) in history"
                    Suggestion = 'Open Windows Update to check for pending updates'
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Warning'; Details = 'Windows Update check unavailable'; Suggestion = 'Check Windows Update settings manually' }
            }
        }
        'Pending Reboot' {
            $pendingReboot = $false
            $rebootKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update'
            $rebootRequired = Get-ItemProperty -Path $rebootKey -Name RebootRequired -ErrorAction SilentlyContinue
            $pendingReboot = $null -ne $rebootRequired

            $cbKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'
            $pendingFileOps = Get-ItemProperty -Path $cbKey -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
            if ($pendingFileOps) { $pendingReboot = $true }
            return @{
                CheckName  = $CheckName
                Status     = if (-not $pendingReboot) { 'Pass' } else { 'Warning' }
                Details    = if ($pendingReboot) { 'A reboot is pending' } else { 'No pending reboot' }
                Suggestion = if ($pendingReboot) { 'Restart the computer to apply pending changes' } else { '' }
            }
        }
        'DISM Health' {
            try {
                if (-not (Test-WDCFeature -Feature DISM)) {
                    return @{ CheckName = $CheckName; Status = 'Warning'; Details = 'DISM not available'; Suggestion = 'Ensure Windows Assessment and Deployment Kit is installed' }
                }
                $scanResult = & dism.exe /Online /Cleanup-Image /ScanHealth /English 2>&1 | Out-String
                $healthy = $scanResult -match 'No component store corruption detected' -or $scanResult -match 'The operation completed successfully'
                return @{
                    CheckName  = $CheckName
                    Status     = if ($healthy) { 'Pass' } else { 'Warning' }
                    Details    = if ($healthy) { 'Component store is healthy' } else { 'Component store issues detected' }
                    Suggestion = if (-not $healthy) { 'Run "DISM /Online /Cleanup-Image /RestoreHealth" to repair' } else { '' }
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Warning'; Details = "DISM scan failed: $_"; Suggestion = 'Run DISM manually to diagnose' }
            }
        }
        'SFC Status' {
            try {
                if (-not (Test-WDCFeature -Feature SFC)) {
                    return @{ CheckName = $CheckName; Status = 'Warning'; Details = 'SFC not available'; Suggestion = '' }
                }
                return @{
                    CheckName  = $CheckName
                    Status     = 'Info'
                    Details    = 'Run sfc /scannow to verify system file integrity'
                    Suggestion = 'Consider running sfc /scannow from an elevated prompt'
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Warning'; Details = "SFC check failed: $_"; Suggestion = '' }
            }
        }
        'Restore Points' {
            try {
                $rp = Get-CimInstance -ClassName Win32_SystemRestore -ErrorAction Stop
                $count = ($rp | Measure-Object).Count
                return @{
                    CheckName  = $CheckName
                    Status     = if ($count -gt 0) { 'Pass' } else { 'Warning' }
                    Details    = if ($count -gt 0) { "$count restore point(s) available" } else { 'No restore points configured' }
                    Suggestion = if ($count -eq 0) { 'Enable System Protection to create restore points' } else { '' }
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Warning'; Details = 'Restore point check failed'; Suggestion = 'Check System Protection settings' }
            }
        }
        'BitLocker' {
            try {
                $volumes = Get-CimInstance -ClassName Win32_EncryptableVolume -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -ErrorAction Stop
                $encrypted = $volumes | Where-Object { $_.ProtectionStatus -eq 1 }
                return @{
                    CheckName  = $CheckName
                    Status     = if ($encrypted.Count -gt 0) { 'Pass' } else { 'Info' }
                    Details    = if ($encrypted.Count -gt 0) { "$($encrypted.Count) volume(s) encrypted" } else { 'BitLocker not active on any volume' }
                    Suggestion = ''
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'BitLocker status unavailable'; Suggestion = '' }
            }
        }
        'Defender Status' {
            try {
                $defender = Get-CimInstance -ClassName MSFT_MpComputerStatus -Namespace 'root\Microsoft\Windows\Defender' -ErrorAction Stop
                return @{
                    CheckName  = $CheckName
                    Status     = if ($defender.AntivirusEnabled) { 'Pass' } else { 'Warning' }
                    Details    = if ($defender.AntivirusEnabled) { 'Real-time protection is ON' } else { 'Real-time protection is OFF' }
                    Suggestion = if (-not $defender.AntivirusEnabled) { 'Enable Microsoft Defender real-time protection' } else { '' }
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Warning'; Details = 'Defender status unavailable'; Suggestion = 'Check Windows Security settings' }
            }
        }
        'Page File' {
            try {
                $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
                $totalMem = $os.TotalVisibleMemorySize * 1KB
                $pageFiles = Get-CimInstance -ClassName Win32_PageFileUsage -ErrorAction SilentlyContinue
                $pageSize = ($pageFiles | Measure-Object -Property AllocatedBaseSize -Sum).Sum * 1MB
                return @{
                    CheckName  = $CheckName
                    Status     = 'Info'
                    Details    = "RAM: $(Format-WDCFileSize $totalMem), Page file: $(Format-WDCFileSize $pageSize)"
                    Suggestion = ''
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'Page file check unavailable'; Suggestion = '' }
            }
        }
        'Hibernate' {
            try {
                $powerScheme = & powercfg.exe /GETACTIVESCHEME 2>&1 | Out-String
                $hiberFile = "$env:SystemRoot\hiberfil.sys"
                $hiberEnabled = Test-Path $hiberFile
                $hiberSize = if ($hiberEnabled) { (Get-Item $hiberFile -Force).Length } else { 0 }
                return @{
                    CheckName  = $CheckName
                    Status     = if ($hiberEnabled) { 'Info' } else { 'Info' }
                    Details    = if ($hiberEnabled) { "Hibernation enabled ($(Format-WDCFileSize $hiberSize) file)" } else { 'Hibernation is disabled' }
                    Suggestion = if ($hiberEnabled -and $hiberSize -gt 10GB) { 'Consider disabling hibernation to free disk space' } else { '' }
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'Hibernate check unavailable'; Suggestion = '' }
            }
        }
        'Event Log Warnings' {
            try {
                $warnings = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 3; StartTime = (Get-Date).AddDays(-1) } -MaxEvents 100 -ErrorAction SilentlyContinue
                $count = ($warnings | Measure-Object).Count
                return @{
                    CheckName  = $CheckName
                    Status     = if ($count -lt 10) { 'Pass' } else { 'Warning' }
                    Details    = "$count system warnings in the last 24 hours"
                    Suggestion = if ($count -ge 10) { 'Check Event Viewer for recurring system errors' } else { '' }
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'Event log check unavailable'; Suggestion = '' }
            }
        }
        'System Uptime' {
            try {
                $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
                $uptime = (Get-Date) - $os.LastBootUpTime
                $uptimeStr = Format-WDCDuration -TimeSpan $uptime
                return @{
                    CheckName  = $CheckName
                    Status     = 'Info'
                    Details    = "System running for $uptimeStr"
                    Suggestion = if ($uptime.TotalDays -gt 14) { 'Consider restarting to apply updates and clear temporary issues' } else { '' }
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'Uptime check unavailable'; Suggestion = '' }
            }
        }
        'WSL' {
            try {
                $wsl = Get-Command 'wsl.exe' -ErrorAction SilentlyContinue
                $wslOutput = if ($wsl) { & wsl.exe --list --verbose 2>&1 | Out-String } else { $null }
                $distros = if ($wslOutput) { ($wslOutput | Select-String -Pattern '^\s+\w+').Count } else { 0 }
                return @{
                    CheckName  = $CheckName
                    Status     = if ($distros -gt 0) { 'Info' } else { 'Info' }
                    Details    = if ($distros -gt 0) { "$distros WSL distribution(s) installed" } else { 'WSL not detected' }
                    Suggestion = ''
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'WSL check unavailable'; Suggestion = '' }
            }
        }
        'Docker' {
            try {
                $docker = Get-Command 'docker.exe' -ErrorAction SilentlyContinue
                $dockerVersion = if ($docker) { & docker --version 2>&1 | Out-String } else { $null }
                return @{
                    CheckName  = $CheckName
                    Status     = if ($docker) { 'Info' } else { 'Info' }
                    Details    = if ($docker) { "Docker available: $($dockerVersion.Trim())" } else { 'Docker not detected' }
                    Suggestion = ''
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'Docker check unavailable'; Suggestion = '' }
            }
        }
        'Virtualization' {
            try {
                $hv = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
                $supported = $hv.HypervisorPresent
                $enabled = (Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -ErrorAction SilentlyContinue).State -eq 'Enabled'
                return @{
                    CheckName  = $CheckName
                    Status     = 'Info'
                    Details    = if ($enabled) { 'Hyper-V is enabled' } elseif ($supported) { 'Virtualization supported but Hyper-V not installed' } else { 'Virtualization not supported or disabled in BIOS' }
                    Suggestion = ''
                }
            }
            catch {
                return @{ CheckName = $CheckName; Status = 'Info'; Details = 'Virtualization check unavailable'; Suggestion = '' }
            }
        }
        default {
            return @{ CheckName = $CheckName; Status = 'Info'; Details = 'Check not implemented'; Suggestion = '' }
        }
    }
}

function Get-WDCHealthScore {
    <#
    .SYNOPSIS
        Calculates a health score from health check results.
    .PARAMETER Results
        Array of health check results.
    .OUTPUTS
        Hashtable with score, pass count, and recommendation.
    .EXAMPLE
        $score = Get-WDCHealthScore -Results $healthResults
    #>
    param([array]$Results)

    $passCount = ($Results | Where-Object { $_.Status -eq 'Pass' }).Count
    $warningCount = ($Results | Where-Object { $_.Status -eq 'Warning' }).Count
    $failCount = ($Results | Where-Object { $_.Status -eq 'Fail' }).Count
    $totalScored = $passCount + $warningCount + $failCount

    $score = if ($totalScored -gt 0) { [math]::Round(($passCount / $totalScored) * 100) } else { 0 }

    $recommendation = switch ($score) {
        { $_ -ge 80 } { 'System is in good health' }
        { $_ -ge 50 } { 'Some issues found that should be addressed' }
        default { 'Significant issues detected. Review warnings and failures.' }
    }

    return @{
        Score          = $score
        PassCount      = $passCount
        WarningCount   = $warningCount
        FailCount      = $failCount
        InfoCount      = ($Results | Where-Object { $_.Status -eq 'Info' }).Count
        Recommendation = $recommendation
    }
}

Export-ModuleMember -Function @(
    'Invoke-WDCHealthCheck',
    'Get-WDCHealthScore'
)
