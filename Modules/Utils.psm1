<#
.SYNOPSIS
    Utility module for Windows Deep Cleaner - helper functions for formatting, paths, and common operations.
.DESCRIPTION
    Provides utility functions for size formatting, path resolution, hash calculations,
    byte conversion, and other common operations used across modules.
#>

#Requires -Version 5.1

function Format-WDCFileSize {
    <#
    .SYNOPSIS
        Converts a file size in bytes to a human-readable string.
    .PARAMETER Bytes
        Size in bytes.
    .OUTPUTS
        Formatted size string (e.g., "1.23 GB", "500.0 MB").
    .EXAMPLE
        Format-WDCFileSize -Bytes 1234567890
        Returns "1.15 GB"
    #>
    param(
        [Parameter(Mandatory = $true)]
        [long]$Bytes
    )

    if ($Bytes -lt 0) { return "0 B" }

    $units = @('B', 'KB', 'MB', 'GB', 'TB', 'PB')
    $unitIndex = 0
    $size = [double]$Bytes

    while ($size -ge 1024 -and $unitIndex -lt $units.Length - 1) {
        $size /= 1024
        $unitIndex++
    }

    $format = if ($unitIndex -eq 0) { 'F0' } else { 'F2' }
    return "$($size.ToString($format)) $($units[$unitIndex])"
}

function Convert-WDCToBytes {
    <#
    .SYNOPSIS
        Converts a human-readable size string to bytes.
    .PARAMETER SizeString
        Size string (e.g., "1.5 GB", "500 MB", "100 KB").
    .OUTPUTS
        Number of bytes as a long.
    .EXAMPLE
        Convert-WDCToBytes -SizeString "1.5 GB"
        Returns 1610612736
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$SizeString
    )

    $pattern = '^([\d.]+)\s*(B|KB|MB|GB|TB)$'
    if ($SizeString -notmatch $pattern) {
        throw "Invalid size format: '$SizeString'. Use format like '1.5 GB'."
    }

    $value = [double]$Matches[1]
    $unit = $Matches[2]

    $multipliers = @{
        'B'  = 1
        'KB' = 1024
        'MB' = 1048576
        'GB' = 1073741824
        'TB' = 1099511627776
    }

    return [long]($value * $multipliers[$unit])
}

function Get-WDCPathSize {
    <#
    .SYNOPSIS
        Recursively calculates the total size of a directory or file path.
    .PARAMETER Path
        The file system path to calculate size for.
    .PARAMETER MaxDepth
        Maximum recursion depth. Default 0 (no limit).
    .OUTPUTS
        Total size in bytes as a long, or -1 if the path does not exist.
    .EXAMPLE
        Get-WDCPathSize -Path "C:\Windows\Temp"
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [int]$MaxDepth = 0
    )

    try {
        if (-not (Test-Path -Path $Path)) { return -1 }

        $item = Get-Item -Path $Path -Force -ErrorAction Stop

        if (-not $item.PSIsContainer) {
            return $item.Length
        }

        $params = @{
            Path        = $Path
            Recurse     = $true
            Force       = $true
            ErrorAction = 'SilentlyContinue'
            File        = $true
        }

        if ($MaxDepth -gt 0) {
            $params['Depth'] = $MaxDepth
        }

        $files = Get-ChildItem @params
        $total = ($files | Measure-Object -Property Length -Sum -ErrorAction SilentlyContinue).Sum
        return [long]$total
    }
    catch {
        return -1
    }
}

function Get-WDCDirectorySizeInfo {
    <#
    .SYNOPSIS
        Gets detailed size information for a directory including file count.
    .PARAMETER Path
        Directory path to analyze.
    .PARAMETER MaxDepth
        Maximum recursion depth.
    .OUTPUTS
        Hashtable with Path, SizeBytes, SizeFormatted, FileCount, FolderCount, Exists.
    .EXAMPLE
        Get-WDCDirectorySizeInfo -Path "C:\Temp"
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [int]$MaxDepth = 0
    )

    $result = @{
        Path          = $Path
        SizeBytes     = 0
        SizeFormatted = '0 B'
        FileCount     = 0
        FolderCount   = 0
        Exists        = Test-Path -Path $Path
    }

    if (-not $result.Exists) { return $result }

    try {
        $params = @{
            Path        = $Path
            Recurse     = $true
            Force       = $true
            ErrorAction = 'SilentlyContinue'
        }
        if ($MaxDepth -gt 0) { $params['Depth'] = $MaxDepth }

        $allItems = Get-ChildItem @params
        $files = $allItems | Where-Object { -not $_.PSIsContainer }
        $folders = $allItems | Where-Object { $_.PSIsContainer }

        $sum = ($files | Measure-Object -Property Length -Sum -ErrorAction SilentlyContinue).Sum
        $result.SizeBytes = [long]$sum
        $result.SizeFormatted = Format-WDCFileSize -Bytes $result.SizeBytes
        $result.FileCount = ($files | Measure-Object).Count
        $result.FolderCount = ($folders | Measure-Object).Count
    }
    catch {
        # Partial results still returned
    }

    return $result
}

function Get-WDCResolvedPath {
    <#
    .SYNOPSIS
        Resolves a path string that may contain environment variables.
    .PARAMETER Path
        Path string with potential environment variables (e.g., %TEMP%, $env:TEMP).
    .OUTPUTS
        Resolved absolute path string.
    .EXAMPLE
        Get-WDCResolvedPath -Path "%TEMP%"
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $resolved = [System.Environment]::ExpandEnvironmentVariables($Path)

    $envVarPattern = '\$env:(\w+)'
    $resolved = [regex]::Replace($resolved, $envVarPattern, {
        param($match)
        $envVar = $match.Groups[1].Value
        $value = [Environment]::GetEnvironmentVariable($envVar)
        if ($value) { return $value }
        return $match.Value
    })

    return $resolved
}

function Get-WDCUserFolder {
    <#
    .SYNOPSIS
        Retrieves the full path of a known Windows folder.
    .PARAMETER Folder
        Known folder identifier. Supported: Desktop, Documents, Downloads, AppData, LocalAppData, Temp.
    .OUTPUTS
        Full path to the folder.
    .EXAMPLE
        Get-WDCUserFolder -Folder Temp
    #>
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('Desktop', 'Documents', 'Downloads', 'AppData', 'LocalAppData', 'Temp')]
        [string]$Folder
    )

    switch ($Folder) {
        'Desktop'     { return [Environment]::GetFolderPath('Desktop') }
        'Documents'   { return [Environment]::GetFolderPath('MyDocuments') }
        'Downloads'   { return Join-Path -Path $env:USERPROFILE -ChildPath 'Downloads' }
        'AppData'     { return $env:APPDATA }
        'LocalAppData' { return $env:LOCALAPPDATA }
        'Temp'        { return $env:TEMP }
    }
}

function Format-WDCDuration {
    <#
    .SYNOPSIS
        Formats a TimeSpan into a human-readable duration string.
    .PARAMETER TimeSpan
        The TimeSpan to format.
    .OUTPUTS
        Formatted duration string (e.g., "2m 34s", "1h 5m").
    .EXAMPLE
        Format-WDCDuration -TimeSpan (Measure-Command { Start-Sleep 1 })
    #>
    param(
        [Parameter(Mandatory = $true)]
        [TimeSpan]$TimeSpan
    )

    $parts = @()
    if ($TimeSpan.Days -gt 0) { $parts += "$($TimeSpan.Days)d" }
    if ($TimeSpan.Hours -gt 0) { $parts += "$($TimeSpan.Hours)h" }
    if ($TimeSpan.Minutes -gt 0) { $parts += "$($TimeSpan.Minutes)m" }
    if ($TimeSpan.Seconds -gt 0 -or $parts.Count -eq 0) { $parts += "$($TimeSpan.Seconds)s" }

    return $parts -join ' '
}

function Get-WDCTimestamp {
    <#
    .SYNOPSIS
        Returns a formatted timestamp string for the current time.
    .PARAMETER Format
        Timestamp format. Default: 'yyyy-MM-dd HH:mm:ss'.
    .OUTPUTS
        Formatted timestamp string.
    .EXAMPLE
        Get-WDCTimestamp
    #>
    param(
        [string]$Format = 'yyyy-MM-dd HH:mm:ss'
    )
    return Get-Date -Format $Format
}

function Test-WDCPathAccess {
    <#
    .SYNOPSIS
        Tests whether the current process can access a given path.
    .PARAMETER Path
        The path to test.
    .OUTPUTS
        Boolean indicating read access.
    .EXAMPLE
        Test-WDCPathAccess -Path "C:\System Volume Information"
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    try {
        Get-ChildItem -Path $Path -ErrorAction Stop | Out-Null
        return $true
    }
    catch {
        return $false
    }
}

function Get-WDCLargestFolders {
    <#
    .SYNOPSIS
        Finds the largest folders under a given path.
    .PARAMETER RootPath
        Starting directory for the search.
    .PARAMETER Top
        Number of top folders to return. Default: 10.
    .PARAMETER MinSizeMB
        Minimum folder size in MB to include. Default: 100.
    .PARAMETER MaxDepth
        Maximum recursion depth. Default: 2.
    .OUTPUTS
        Array of hashtables with Path and SizeBytes properties, sorted by size descending.
    .EXAMPLE
        Get-WDCLargestFolders -RootPath "C:\Users" -Top 5 -MinSizeMB 500
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath,

        [int]$Top = 10,

        [int]$MinSizeMB = 100,

        [int]$MaxDepth = 2
    )

    if (-not (Test-Path -Path $RootPath)) { return @() }

    $results = [System.Collections.ArrayList]::new()
    $minBytes = $MinSizeMB * 1MB

    try {
        $dirs = Get-ChildItem -Path $RootPath -Directory -Force -ErrorAction SilentlyContinue -Depth $MaxDepth

        $total = $dirs.Count
        $count = 0

        foreach ($dir in $dirs) {
            $count++
            $size = Get-WDCPathSize -Path $dir.FullName -MaxDepth 1
            if ($size -ge $minBytes) {
                [void]$results.Add(@{
                    Path      = $dir.FullName
                    SizeBytes = $size
                })
            }
        }

        return $results | Sort-Object -Property SizeBytes -Descending | Select-Object -First $Top
    }
    catch {
        return $results | Sort-Object -Property SizeBytes -Descending | Select-Object -First $Top
    }
}

Export-ModuleMember -Function @(
    'Format-WDCFileSize',
    'Convert-WDCToBytes',
    'Get-WDCPathSize',
    'Get-WDCDirectorySizeInfo',
    'Get-WDCResolvedPath',
    'Get-WDCUserFolder',
    'Format-WDCDuration',
    'Get-WDCTimestamp',
    'Test-WDCPathAccess',
    'Get-WDCLargestFolders'
)
