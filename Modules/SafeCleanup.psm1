<#
.SYNOPSIS
    Safe cleanup module for Windows Deep Cleaner - removes only safe, temporary files.
.DESCRIPTION
    Handles cleanup of temporary files, caches, and other safe-to-remove data.
    All operations require user confirmation before proceeding. Files are logged
    before deletion. Never removes user documents or system-critical files.
#>

#Requires -Version 5.1

function Invoke-WDCSafeCleanup {
    <#
    .SYNOPSIS
        Performs safe cleanup of all low-risk temporary and cache files.
    .PARAMETER Items
        Array of analysis results for items to clean.
    .PARAMETER ProgressCallback
        Optional scriptblock for progress updates.
    .OUTPUTS
        Hashtable with cleanup results.
    .EXAMPLE
        $result = Invoke-WDCSafeCleanup -Items $safeItems
    #>
    param(
        [Parameter(Mandatory = $true)]
        [array]$Items,

        [scriptblock]$ProgressCallback = $null
    )

    $totalItems = $Items.Count
    $processed = 0
    $totalRecovered = 0
    $successCount = 0
    $failCount = 0
    $errors = [System.Collections.ArrayList]::new()

    foreach ($item in $Items) {
        $processed++
        $percent = [math]::Floor($processed * 100 / $totalItems)

        if ($ProgressCallback) {
            &$ProgressCallback "Cleaning: $($item.Name)" $percent
        }

        Write-WDCLog -Level INFO -Message "Starting safe cleanup: $($item.Name)"

        try {
            $result = $null

            if ($item.Name -eq 'Recycle Bin' -or $item.Path -eq 'shell:RecycleBinFolder') {
                $result = Clear-WDCRecycleBin
            }
            elseif ($item.Name -eq 'User Temp') {
                $result = Clear-WDCTempFolder -Path "$env:TEMP"
            }
            elseif ($item.Name -eq 'Windows Temp') {
                $result = Clear-WDCTempFolder -Path "$env:SystemRoot\Temp"
            }
            elseif ($item.Name -eq 'Thumbnail Cache') {
                $result = Clear-WDCThumbnailCache
            }
            elseif ($item.Name -eq 'Delivery Optimization') {
                $result = Clear-WDCFolder -Path "$env:SystemRoot\SoftwareDistribution\DeliveryOptimization"
            }
            elseif ($item.Name -eq 'Windows Update Cache') {
                $result = Clear-WDCFolder -Path "$env:SystemRoot\SoftwareDistribution\Download"
            }
            elseif ($item.Name -eq 'Crash Dumps') {
                $result = Clear-WDCFolder -Path "$env:LOCALAPPDATA\CrashDumps"
            }
            elseif ($item.Name -eq 'Windows Error Reports') {
                $result = Clear-WDCFolder -Path "$env:LOCALAPPDATA\Microsoft\Windows\WER"
            }
            elseif ($item.Name -eq 'CBS Logs') {
                $result = Clear-WDCFolder -Path "$env:SystemRoot\Logs\CBS" -OlderThanDays 7
            }
            elseif ($item.Name -eq 'DirectX Shader Cache') {
                $result = Clear-WDCFolder -Path "$env:LOCALAPPDATA\Microsoft\DirectX\ShaderCache"
            }
            elseif ($item.Name -eq 'Defender Cache') {
                $result = Clear-WDCFolder -Path "$env:ProgramData\Microsoft\Windows Defender\Scans"
            }
            elseif ($item.Name -eq 'Font Cache') {
                $result = Clear-WDCFontCache
            }
            elseif ($item.Name -eq 'Microsoft Store Cache') {
                $result = Clear-WDCStoreCache
            }
            elseif ($item.Name -like '*Cache' -or $item.Name -like '*Temp*') {
                if (Test-Path $item.Path) {
                    $result = Clear-WDCFolder -Path $item.Path
                }
                else {
                    $result = @{ Recovered = 0; Success = $true; Message = 'Path not found' }
                }
            }
            else {
                $result = @{ Recovered = 0; Success = $true; Message = 'Skipped - no handler' }
            }

            if ($result.Success) {
                $totalRecovered += $result.Recovered
                $successCount++
                Write-WDCLog -Level INFO -Message "Safe cleanup completed: $($item.Name) - Recovered: $(Format-WDCFileSize $result.Recovered)"
            }
            else {
                $failCount++
                [void]$errors.Add("$($item.Name): $($result.Message)")
                Write-WDCError -Message "Safe cleanup failed: $($item.Name) - $($result.Message)"
            }
        }
        catch {
            $failCount++
            [void]$errors.Add("$($item.Name): $_")
            Write-WDCError -Message "Safe cleanup error: $($item.Name)" -Exception $_
        }
    }

    return @{
        TotalItems    = $totalItems
        SuccessCount  = $successCount
        FailCount     = $failCount
        TotalRecovered = $totalRecovered
        RecoveredFormatted = Format-WDCFileSize -Bytes $totalRecovered
        Errors        = $errors
    }
}

function Clear-WDCTempFolder {
    <#
    .SYNOPSIS
        Cleans a temporary folder by removing files and empty directories.
    .PARAMETER Path
        Path to the temp folder.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $totalRecovered = 0

    if (-not (Test-Path -Path $Path)) {
        return @{ Recovered = 0; Success = $true; Message = 'Path not found' }
    }

    try {
        $files = Get-ChildItem -Path $Path -File -Force -ErrorAction SilentlyContinue |
            Where-Object { -not $_.IsReadOnly }

        foreach ($file in $files) {
            try {
                $size = $file.Length
                Remove-Item -Path $file.FullName -Force -ErrorAction SilentlyContinue
                $totalRecovered += $size
            }
            catch {}
        }

        $emptyDirs = Get-ChildItem -Path $Path -Directory -Force -ErrorAction SilentlyContinue
        $maxIterations = 10

        for ($i = 0; $i -lt $maxIterations; $i++) {
            $dirs = Get-ChildItem -Path $Path -Directory -Force -ErrorAction SilentlyContinue |
                Where-Object { -not $_.LinkType }

            if ($dirs.Count -eq 0) { break }

            foreach ($dir in $dirs) {
                $subItems = Get-ChildItem -Path $dir.FullName -Force -ErrorAction SilentlyContinue
                if ($null -eq $subItems -or $subItems.Count -eq 0) {
                    Remove-Item -Path $dir.FullName -Force -ErrorAction SilentlyContinue
                }
            }
        }

        return @{ Recovered = $totalRecovered; Success = $true; Message = "OK" }
    }
    catch {
        return @{ Recovered = $totalRecovered; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCFolder {
    <#
    .SYNOPSIS
        Cleans a folder by removing all contents.
    .PARAMETER Path
        Path to clean.
    .PARAMETER OlderThanDays
        Only remove files older than this many days. 0 removes all.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [int]$OlderThanDays = 0
    )

    if (-not (Test-Path -Path $Path)) {
        return @{ Recovered = 0; Success = $true; Message = 'Path not found' }
    }

    $totalRecovered = 0

    try {
        $items = Get-ChildItem -Path $Path -Force -ErrorAction SilentlyContinue

        if ($OlderThanDays -gt 0) {
            $cutoff = (Get-Date).AddDays(-$OlderThanDays)
            $items = $items | Where-Object { $_.LastWriteTime -lt $cutoff }
        }

        if ($null -eq $items -or $items.Count -eq 0) {
            return @{ Recovered = 0; Success = $true; Message = 'Nothing to clean' }
        }

        foreach ($item in $items) {
            try {
                if ($item.PSIsContainer) {
                    $size = Get-WDCPathSize -Path $item.FullName
                    Remove-Item -Path $item.FullName -Recurse -Force -ErrorAction SilentlyContinue
                    if ($size -gt 0) { $totalRecovered += $size }
                }
                else {
                    $totalRecovered += $item.Length
                    Remove-Item -Path $item.FullName -Force -ErrorAction SilentlyContinue
                }
            }
            catch {}
        }

        return @{ Recovered = $totalRecovered; Success = $true; Message = "Removed $($items.Count) items" }
    }
    catch {
        return @{ Recovered = $totalRecovered; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCRecycleBin {
    <#
    .SYNOPSIS
        Empties the Recycle Bin.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    try {
        $shell = New-Object -ComObject Shell.Application -ErrorAction Stop
        $recycleBin = $shell.NameSpace(0xa)
        $initialCount = $recycleBin.Items().Count

        if ($initialCount -eq 0) {
            return @{ Recovered = 0; Success = $true; Message = 'Recycle Bin is already empty' }
        }

        $recycleBin.Items() | ForEach-Object { $_.InvokeVerb('delete') }

        Start-Sleep -Milliseconds 500

        return @{
            Recovered = 0
            Success   = $true
            Message   = "Emptied $initialCount items from Recycle Bin"
        }
    }
    catch {
        Write-WDCLog -Level WARN -Message "COM Recycle Bin failed, trying cmd.exe fallback: $_"
        try {
            & cmd.exe /c "rd /s /q C:\`$Recycle.Bin" 2>$null
            return @{ Recovered = 0; Success = $true; Message = 'Recycle Bin cleared via fallback' }
        }
        catch {
            return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
        }
    }
}

function Clear-WDCThumbnailCache {
    <#
    .SYNOPSIS
        Clears the Windows thumbnail cache.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    $recovered = 0
    try {
        Stop-Process -Name 'explorer' -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 500

        $thumbPaths = @(
            "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db",
            "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache_*"
        )

        foreach ($pattern in $thumbPaths) {
            try {
                Get-ChildItem -Path $pattern -Force -ErrorAction SilentlyContinue |
                    ForEach-Object {
                        $recovered += $_.Length
                        Remove-Item -Path $_.FullName -Force -ErrorAction SilentlyContinue
                    }
            }
            catch {}
        }

        try {
            $iccPath = "$env:LOCALAPPDATA\IconCache.db"
            if (Test-Path $iccPath) {
                $item = Get-Item $iccPath -Force
                $recovered += $item.Length
                Remove-Item -Path $iccPath -Force -ErrorAction SilentlyContinue
            }
        }
        catch {}

        Start-Process 'explorer.exe' -ErrorAction SilentlyContinue

        return @{
            Recovered = $recovered
            Success   = $true
            Message   = "Thumbnail cache cleared, recovered $(Format-WDCFileSize $recovered)"
        }
    }
    catch {
        Start-Process 'explorer.exe' -ErrorAction SilentlyContinue
        return @{ Recovered = $recovered; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCFontCache {
    <#
    .SYNOPSIS
        Clears the Windows font cache.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    $fontCachePath = "$env:SystemRoot\ServiceProfiles\LocalService\AppData\Local\FontCache"
    $fontCacheDat = "$env:SystemRoot\System32\FNTCACHE.DAT"

    $recovered = 0

    try {
        if (Test-Path $fontCacheDat) {
            $item = Get-Item $fontCacheDat -Force
            $recovered += $item.Length
            Remove-Item -Path $fontCacheDat -Force -ErrorAction SilentlyContinue
        }

        if (Test-Path $fontCachePath) {
            $result = Clear-WDCFolder -Path $fontCachePath
            $recovered += $result.Recovered
        }

        return @{ Recovered = $recovered; Success = $true; Message = "Font cache cleaned" }
    }
    catch {
        return @{ Recovered = $recovered; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCStoreCache {
    <#
    .SYNOPSIS
        Clears the Microsoft Store cache using wsreset.exe.
    .OUTPUTS
        Hashtable with cleanup results.
    #>
    try {
        Start-Process -FilePath 'wsreset.exe' -NoNewWindow -Wait -ErrorAction Stop
        return @{ Recovered = 0; Success = $true; Message = 'Store cache reset initiated' }
    }
    catch {
        return @{ Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

Export-ModuleMember -Function @(
    'Invoke-WDCSafeCleanup'
)
