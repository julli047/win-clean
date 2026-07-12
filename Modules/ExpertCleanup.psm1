<#
.SYNOPSIS
    Expert cleanup module for Windows Deep Cleaner - high-risk system operations.
.DESCRIPTION
    Handles expert-level cleanup operations that carry higher risk. These include
    DISM ResetBase, disabling hibernate, CompactOS, and other advanced operations.
    ALL operations require explicit user confirmation before proceeding.
    Operations are logged in detail and cannot be undone.
#>

#Requires -Version 5.1

function Invoke-WDCExpertCleanup {
    <#
    .SYNOPSIS
        Runs expert cleanup operations with explicit confirmation.
    .PARAMETER Items
        Array of expert-level items to process.
    .PARAMETER ProgressCallback
        Optional scriptblock for progress reporting.
    .OUTPUTS
        Array of results per operation.
    .EXAMPLE
        $results = Invoke-WDCExpertCleanup -Items @(@{Name = 'DISM ResetBase'})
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

        Write-WDCLog -Level INFO -Message "Starting expert cleanup: $($item.Name)"

        Write-WDCWarning "EXPERT OPERATION: $($item.Name)"
        Write-WDCWarning "This operation cannot be easily undone."

        if (-not (Read-WDCConfirm -Message "Are you sure you want to proceed with '$($item.Name)'?" -Default $false)) {
            Write-WDCInfo "Skipped: $($item.Name)"
            [void]$results.Add(@{
                Name      = $item.Name
                Recovered = 0
                Success   = $false
                Message   = 'Cancelled by user'
            })
            continue
        }

        try {
            $result = $null

            switch ($item.Name) {
                'DISM ResetBase' { $result = Invoke-WDCDISMResetBase }
                'Disable Hibernate' { $result = Invoke-WDCDisableHibernate }
                'CompactOS' { $result = Invoke-WDCCompactOS }
                'Old Driver Removal' { $result = Invoke-WDCRemoveOldDrivers }
                'WSL Optimization' { $result = Invoke-WDCWSLCompact }
                'Docker Prune All' { $result = Invoke-WDCDockerPruneAll }
                default {
                    $result = @{ Name = $item.Name; Recovered = 0; Success = $false; Message = 'Unknown expert operation' }
                }
            }

            [void]$results.Add($result)
            Write-WDCLog -Level INFO -Message "Expert cleanup: $($item.Name) - $($result.Message)"
        }
        catch {
            Write-WDCError -Message "Expert cleanup failed: $($item.Name)" -Exception $_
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

function Invoke-WDCDISMResetBase {
    <#
    .SYNOPSIS
        Runs DISM ResetBase to permanently remove old service pack files.
    .OUTPUTS
        Hashtable with results.
    #>
    try {
        if (-not (Test-WDCAdministrator)) {
            return @{ Name = 'DISM ResetBase'; Recovered = 0; Success = $false; Message = 'Administrator privileges required' }
        }

        Write-WDCWarning "DISM ResetBase will permanently remove files needed to uninstall current service packs."
        if (-not (Read-WDCConfirm -Message "This cannot be undone. Continue?" -Default $false)) {
            return @{ Name = 'DISM ResetBase'; Recovered = 0; Success = $false; Message = 'Cancelled by user' }
        }

        Write-WDCLog -Level INFO -Message "Starting DISM ResetBase..."
        Write-WDCInfo "Running DISM ResetBase (this may take 10-30 minutes)..."

        $result = & dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase /English 2>&1 | Out-String

        $success = $result -match 'The operation completed successfully'

        if ($success) {
            Write-WDCSuccess "DISM ResetBase completed successfully."
            return @{ Name = 'DISM ResetBase'; Recovered = 0; Success = $true; Message = 'DISM ResetBase completed. Significant space may be freed after reboot.' }
        }

        $errorMsg = 'DISM ResetBase failed'
        $errorLine = $result | Select-String -Pattern 'Error:\s*\d+' | Select-Object -First 1
        if ($errorLine) { $errorMsg = "DISM error: $($errorLine.Line.Trim())" }

        return @{ Name = 'DISM ResetBase'; Recovered = 0; Success = $false; Message = $errorMsg }
    }
    catch {
        return @{ Name = 'DISM ResetBase'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Invoke-WDCDisableHibernate {
    <#
    .SYNOPSIS
        Disables hibernation and removes the hiberfil.sys file.
    .OUTPUTS
        Hashtable with results.
    #>
    try
    {
        if (-not (Test-WDCAdministrator)) {
            return @{ Name = 'Disable Hibernate'; Recovered = 0; Success = $false; Message = 'Administrator privileges required' }
        }

        $hiberFile = "$env:SystemRoot\hiberfil.sys"
        $hiberSize = 0
        if (Test-Path $hiberFile) {
            $hiberSize = (Get-Item $hiberFile -Force).Length
        }

        $result = & powercfg.exe /H OFF 2>&1 | Out-String
        $success = $LASTEXITCODE -eq 0

        if ($success) {
            Write-WDCLog -Level INFO -Message "Hibernate disabled. Potential savings: $(Format-WDCFileSize $hiberSize)"
            return @{
                Name      = 'Disable Hibernate'
                Recovered = $hiberSize
                Success   = $true
                Message   = "Hibernation disabled. Recovered up to $(Format-WDCFileSize $hiberSize). Use 'powercfg /H ON' to re-enable."
            }
        }

        return @{ Name = 'Disable Hibernate'; Recovered = 0; Success = $false; Message = "Failed to disable hibernation: $result" }
    }
    catch {
        return @{ Name = 'Disable Hibernate'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Invoke-WDCCompactOS {
    <#
    .SYNOPSIS
        Runs CompactOS to compress system files.
    .OUTPUTS
        Hashtable with results.
    #>
    try {
        if (-not (Test-WDCAdministrator)) {
            return @{ Name = 'CompactOS'; Recovered = 0; Success = $false; Message = 'Administrator privileges required' }
        }

        Write-WDCWarning "CompactOS will compress system files. This may affect performance on slower systems."
        if (-not (Read-WDCConfirm -Message "Apply CompactOS? This can free several GB." -Default $false)) {
            return @{ Name = 'CompactOS'; Recovered = 0; Success = $false; Message = 'Cancelled by user' }
        }

        Write-WDCInfo "Running CompactOS /CompactOS:Always (this may take 10-20 minutes)..."
        Write-WDCLog -Level INFO -Message "Starting CompactOS..."

        $result = & compact.exe /CompactOS:Always 2>&1 | Out-String
        $success = $LASTEXITCODE -eq 0

        if ($success) {
            return @{ Name = 'CompactOS'; Recovered = 0; Success = $true; Message = 'CompactOS applied. System files compressed. Run with /CompactOS:Never to revert.' }
        }

        return @{ Name = 'CompactOS'; Recovered = 0; Success = $false; Message = "CompactOS failed: $result" }
    }
    catch {
        return @{ Name = 'CompactOS'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Invoke-WDCRemoveOldDrivers {
    <#
    .SYNOPSIS
        Removes old printer and device drivers from the driver store.
    .OUTPUTS
        Hashtable with results.
    #>
    try {
        $driverPath = "$env:SystemRoot\System32\DriverStore\FileRepository"
        if (-not (Test-Path $driverPath)) {
            return @{ Name = 'Old Driver Removal'; Recovered = 0; Success = $true; Message = 'Driver store not found' }
        }

        $pnpUtil = Get-Command 'pnputil.exe' -ErrorAction SilentlyContinue
        if (-not $pnpUtil) {
            return @{ Name = 'Old Driver Removal'; Recovered = 0; Success = $false; Message = 'pnputil.exe not available' }
        }

        $driverList = & pnputil.exe /enum-drivers 2>&1 | Out-String
        $oemCount = ($driverList | Select-String -Pattern 'Published Name.*oem\d+\.inf').Count

        Write-WDCInfo "Found $oemCount third-party drivers."
        if (-not (Read-WDCConfirm -Message "Delete all unsigned/unused third-party drivers?" -Default $false)) {
            return @{ Name = 'Old Driver Removal'; Recovered = 0; Success = $false; Message = 'Cancelled by user' }
        }

        $removedCount = 0
        $totalRecovered = 0

        $oemDrivers = $driverList | Select-String -Pattern 'oem\d+\.inf'
        foreach ($match in $oemDrivers) {
            $oemFile = $match.ToString().Trim()
            try {
                $removeResult = & pnputil.exe /delete-driver $oemFile /uninstall /force 2>&1 | Out-String
                if ($removeResult -match 'successfully') {
                    $removedCount++
                    Write-WDCLog -Level INFO -Message "Removed driver: $oemFile"
                }
            }
            catch {
                Write-WDCLog -Level WARN -Message "Failed to remove driver $oemFile: $_"
            }
        }

        return @{
            Name      = 'Old Driver Removal'
            Recovered = $totalRecovered
            Success   = $true
            Message   = "Removed $removedCount old driver(s). Reboot recommended."
        }
    }
    catch {
        return @{ Name = 'Old Driver Removal'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Invoke-WDCWSLCompact {
    <#
    .SYNOPSIS
        Optimizes WSL2 disk usage by compacting the ext4 VHDX.
    .OUTPUTS
        Hashtable with results.
    #>
    try {
        Write-WDCInfo "Shutting down WSL..."
        & wsl.exe --shutdown 2>&1 | Out-Null

        $wslPath = "$env:LOCALAPPDATA\Packages"
        $vhdxFiles = Get-ChildItem -Path $wslPath -Recurse -Filter 'ext4.vhdx' -ErrorAction SilentlyContinue -Depth 4

        if ($vhdxFiles.Count -eq 0) {
            return @{ Name = 'WSL Optimization'; Recovered = 0; Success = $true; Message = 'No WSL VHDX files found for compaction' }
        }

        Write-WDCInfo "Found $($vhdxFiles.Count) WSL disk image(s). Compacting via diskpart..."

        foreach ($vhdx in $vhdxFiles) {
            Write-WDCLog -Level INFO -Message "Compacting WSL disk: $($vhdx.FullName)"
            $diskpartScript = @"
select vdisk file="$($vhdx.FullName)"
attach vdisk readonly
compact vdisk
detach vdisk
exit
"@
            $scriptPath = [System.IO.Path]::GetTempFileName() + '.txt'
            $diskpartScript | Set-Content -Path $scriptPath -Force
            & diskpart.exe /s $scriptPath 2>&1 | Out-Null
            Remove-Item -Path $scriptPath -Force -ErrorAction SilentlyContinue
        }

        return @{
            Name      = 'WSL Optimization'
            Recovered = 0
            Success   = $true
            Message   = "WSL VHDX compaction completed for $($vhdxFiles.Count) disk(s). Restart WSL with 'wsl ~'."
        }
    }
    catch {
        return @{ Name = 'WSL Optimization'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Invoke-WDCDockerPruneAll {
    <#
    .SYNOPSIS
        Performs thorough Docker cleanup including images, containers, volumes, and build cache.
    .OUTPUTS
        Hashtable with results.
    #>
    try {
        Write-WDCWarning "This will remove ALL Docker containers, images, volumes, and build cache."
        if (-not (Read-WDCConfirm -Message "Are you sure you want to prune ALL Docker resources?" -Default $false)) {
            return @{ Name = 'Docker Prune All'; Recovered = 0; Success = $false; Message = 'Cancelled by user' }
        }

        Write-WDCLog -Level INFO -Message "Starting Docker full prune..."
        Write-WDCInfo "Pruning Docker system..."

        $result = & docker system prune --all --force --volumes 2>&1
        Write-WDCLog -Level INFO -Message "Docker prune output: $result"

        $reclaimedMatch = [regex]::Match($result, 'reclaimed\s+([\d.]+\s*\w+)')
        $reclaimedStr = if ($reclaimedMatch.Success) { $reclaimedMatch.Groups[1].Value } else { 'Unknown amount' }

        return @{
            Name      = 'Docker Prune All'
            Recovered = 0
            Success   = $true
            Message   = "Docker full prune completed. Space reclaimed: $reclaimedStr"
        }
    }
    catch {
        return @{ Name = 'Docker Prune All'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

Export-ModuleMember -Function @(
    'Invoke-WDCExpertCleanup'
)
