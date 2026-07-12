<#
.SYNOPSIS
    Analysis engine for win-clean - read-only system analysis.
.DESCRIPTION
    Scans all target locations on the system to calculate current size and
    recoverable space. NEVER modifies any files. This is a read-only analysis
    engine that provides data for cleanup modules.
#>

#Requires -Version 5.1

# Analysis scan targets with metadata
$script:DefaultScanTargets = @(
    @{ Name = 'User Temp'; Category = 'System'; Risk = 'Low'; Path = '%TEMP%' },
    @{ Name = 'Windows Temp'; Category = 'System'; Risk = 'Low'; Path = "$env:SystemRoot\Temp" },
    @{ Name = 'Recycle Bin'; Category = 'System'; Risk = 'Low'; Path = ''; Special = 'RecycleBin' },
    @{ Name = 'Thumbnail Cache'; Category = 'System'; Risk = 'Low'; Path = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer" },
    @{ Name = 'Delivery Optimization'; Category = 'System'; Risk = 'Low'; Path = "$env:SystemRoot\SoftwareDistribution\DeliveryOptimization" },
    @{ Name = 'Windows Update Cache'; Category = 'System'; Risk = 'Medium'; Path = "$env:SystemRoot\SoftwareDistribution\Download" },
    @{ Name = 'Crash Dumps'; Category = 'System'; Risk = 'Low'; Path = "$env:LOCALAPPDATA\CrashDumps" },
    @{ Name = 'Windows Error Reports'; Category = 'System'; Risk = 'Low'; Path = "$env:LOCALAPPDATA\Microsoft\Windows\WER" },
    @{ Name = 'CBS Logs'; Category = 'System'; Risk = 'Medium'; Path = "$env:SystemRoot\Logs\CBS" },
    @{ Name = 'DISM Logs'; Category = 'System'; Risk = 'Low'; Path = "$env:SystemRoot\Logs\DISM" },
    @{ Name = 'DirectX Shader Cache'; Category = 'System'; Risk = 'Low'; Path = "$env:LOCALAPPDATA\Microsoft\DirectX\ShaderCache" },
    @{ Name = 'Font Cache'; Category = 'System'; Risk = 'Low'; Path = "$env:SystemRoot\ServiceProfiles\LocalService\AppData\Local\FontCache" },
    @{ Name = 'Defender Cache'; Category = 'System'; Risk = 'Low'; Path = "$env:ProgramData\Microsoft\Windows Defender\Scans" },
    @{ Name = 'Microsoft Store Cache'; Category = 'System'; Risk = 'Low'; Path = "$env:LOCALAPPDATA\Packages" },
    @{ Name = 'Windows.old'; Category = 'System'; Risk = 'High'; Path = "$env:SystemRoot.old" },
    @{ Name = 'WinSxS'; Category = 'System'; Risk = 'High'; Path = "$env:SystemRoot\WinSxS"; Special = 'WinSxS' },
    @{ Name = 'Temp ASP.NET Files'; Category = 'Development'; Risk = 'Low'; Path = "$env:SystemRoot\Microsoft.NET\Framework\v4.0.30319\Temporary ASP.NET Files" },
    @{ Name = 'Perf Logs'; Category = 'System'; Risk = 'Low'; Path = "$env:SystemRoot\PerfLogs" },
    @{ Name = 'SoftwareDistribution'; Category = 'System'; Risk = 'Medium'; Path = "$env:SystemRoot\SoftwareDistribution" },
    @{ Name = 'Restore Points'; Category = 'System'; Risk = 'High'; Path = ''; Special = 'RestorePoints' },
    @{ Name = 'Driver Store'; Category = 'System'; Risk = 'High'; Path = "$env:SystemRoot\System32\DriverStore\FileRepository" },
    @{ Name = 'Prefetch'; Category = 'System'; Risk = 'Low'; Path = "$env:SystemRoot\Prefetch" },
    @{ Name = 'IIS Logs'; Category = 'System'; Risk = 'Low'; Path = "$env:SystemRoot\System32\LogFiles" },
    @{ Name = 'Internet Cache (IE/Edge)'; Category = 'Browser'; Risk = 'Low'; Path = "$env:LOCALAPPDATA\Microsoft\Windows\INetCache" }
)

$script:DefaultExclusions = @(
    'C:\Windows\System32',
    'C:\Windows\SysWOW64',
    'C:\Program Files',
    'C:\Program Files (x86)',
    'C:\ProgramData\Microsoft\Windows\Start Menu'
)

function Invoke-WDCSystemAnalysis {
    <#
    .SYNOPSIS
        Performs a complete read-only system analysis of cleanup targets.
    .DESCRIPTION
        Scans all configured locations on the system to calculate current disk usage
        and estimated recoverable space. The analysis is purely read-only and never
        modifies any files or system state.
    .PARAMETER ScanTargets
        Array of targets to scan. Defaults to all known targets.
    .PARAMETER ProgressCallback
        Optional scriptblock to call with progress updates.
    .OUTPUTS
        Array of analysis results with Name, Category, CurrentSize, RecoverableSize, Risk, and Path.
    .EXAMPLE
        $results = Invoke-WDCSystemAnalysis
    #>
    param(
        [array]$ScanTargets = $script:DefaultScanTargets,
        [scriptblock]$ProgressCallback = $null
    )

    $results = [System.Collections.ArrayList]::new()
    $total = $ScanTargets.Count
    $current = 0

    foreach ($target in $ScanTargets) {
        $current++
        $percent = [math]::Floor($current * 100 / $total)

        if ($ProgressCallback) {
            &$ProgressCallback "Analyzing: $($target.Name)" $percent
        }

        Write-WDCLog -Level DEBUG -Message "Analyzing: $($target.Name) ($current/$total)"

        $analysis = $null
        try {
            $analysis = Invoke-WDCTargetAnalysis -Target $target
        }
        catch {
            Write-WDCError -Message "Analysis failed for $($target.Name)" -Exception $_
            $analysis = @{
                Name = $target.Name
                Category = $target.Category
                CurrentSize = -1
                RecoverableSize = 0
                Risk = $target.Risk
                Path = $target.Path
                ScanError = $true
            }
        }

        [void]$results.Add($analysis)
    }

    return $results
}

function Invoke-WDCTargetAnalysis {
    <#
    .SYNOPSIS
        Analyzes a single cleanup target for size and recoverable space.
    .PARAMETER Target
        Target hashtable with Name, Category, Risk, Path, and optional Special property.
    .OUTPUTS
        Hashtable with detailed analysis results.
    #>
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Target
    )

    $result = @{
        Name            = $Target.Name
        Category        = $Target.Category
        CurrentSize     = 0
        RecoverableSize = 0
        Risk            = $Target.Risk
        Path            = $Target.Path
        ScanError       = $false
        Details         = ''
    }

    if ($Target.ContainsKey('Special')) {
        switch ($Target.Special) {
            'RecycleBin' {
                $result = Invoke-WDCRecycleBinAnalysis
                $result.Name = $Target.Name
                $result.Category = $Target.Category
                $result.Risk = $Target.Risk
                return $result
            }
            'WinSxS' {
                return Invoke-WDCWinSxSAnalysis
            }
            'RestorePoints' {
                return Invoke-WDCRestorePointAnalysis
            }
        }
        return $result
    }

    $resolvedPath = Get-WDCResolvedPath -Path $Target.Path

    if (-not (Test-Path -Path $resolvedPath)) {
        $result.CurrentSize = 0
        $result.RecoverableSize = 0
        $result.Details = 'Path not found'
        return $result
    }

    $sizeInfo = Get-WDCDirectorySizeInfo -Path $resolvedPath -MaxDepth 0
    $result.CurrentSize = $sizeInfo.SizeBytes

    $recoveryRatio = Get-WDCExpectedRecoveryRatio -TargetName $Target.Name -Risk $Target.Risk
    $result.RecoverableSize = [long]($result.CurrentSize * $recoveryRatio)
    $result.Details = "$($sizeInfo.FileCount) files in $($sizeInfo.FolderCount) folders"

    return $result
}

function Get-WDCExpectedRecoveryRatio {
    <#
    .SYNOPSIS
        Returns the expected recovery ratio for a given target type.
    .DESCRIPTION
        Based on typical usage patterns, estimates what percentage of space
        in a given location can be safely recovered.
    #>
    param(
        [string]$TargetName,
        [string]$Risk
    )

    $ratios = @{
        'User Temp'              = 0.80
        'Windows Temp'           = 0.90
        'Recycle Bin'            = 0.95
        'Thumbnail Cache'        = 0.70
        'Delivery Optimization'  = 0.90
        'Windows Update Cache'   = 0.60
        'Crash Dumps'            = 0.95
        'Windows Error Reports'  = 0.85
        'CBS Logs'               = 0.50
        'DISM Logs'              = 0.50
        'DirectX Shader Cache'   = 0.80
        'Font Cache'             = 0.50
        'Defender Cache'         = 0.30
        'Microsoft Store Cache'  = 0.40
        'Windows.old'            = 0.95
        'WinSxS'                 = 0.20
        'Restore Points'         = 0.50
        'Driver Store'           = 0.15
        'Prefetch'               = 0.60
        'IIS Logs'               = 0.80
        'Temp ASP.NET Files'     = 0.80
        'Perf Logs'              = 0.90
        'SoftwareDistribution'   = 0.40
    }

    if ($ratios.ContainsKey($TargetName)) {
        return $ratios[$TargetName]
    }

    switch ($Risk) {
        'Low'    { return 0.75 }
        'Medium' { return 0.50 }
        'High'   { return 0.25 }
        default  { return 0.50 }
    }
}

function Invoke-WDCRecycleBinAnalysis {
    <#
    .SYNOPSIS
        Analyzes the Recycle Bin size using Shell.Application COM object.
    #>
    try {
        $shell = New-Object -ComObject Shell.Application -ErrorAction Stop
        $recycleBin = $shell.NameSpace(0xa)
        $items = $recycleBin.Items()

        $totalSize = 0
        $itemCount = 0
        $count = $items.Count

        for ($i = 0; $i -lt $count; $i++) {
            try {
                $totalSize += $items.Item($i).ExtendedProperty("Size")
                $itemCount++
            }
            catch {}
        }

        return @{
            Name            = 'Recycle Bin'
            Category        = 'System'
            CurrentSize     = $totalSize
            RecoverableSize = [long]($totalSize * 0.95)
            Risk            = 'Low'
            Path            = 'shell:RecycleBinFolder'
            ScanError       = $false
            Details         = "$itemCount items"
        }
    }
    catch {
        Write-WDCError -Message "Recycle Bin analysis failed" -Exception $_
        return @{
            Name            = 'Recycle Bin'
            Category        = 'System'
            CurrentSize     = -1
            RecoverableSize = -1
            Risk            = 'Low'
            Path            = 'shell:RecycleBinFolder'
            ScanError       = $true
            Details         = 'Analysis failed'
        }
    }
}

function Invoke-WDCWinSxSAnalysis {
    <#
    .SYNOPSIS
        Analyzes the WinSxS component store using DISM.
    #>
    try {
        if (-not (Test-WDCFeature -Feature DISM)) {
            return @{
                Name            = 'WinSxS'
                Category        = 'System'
                CurrentSize     = -1
                RecoverableSize = -1
                Risk            = 'High'
                Path            = "$env:SystemRoot\WinSxS"
                ScanError       = $true
                Details         = 'DISM not available'
            }
        }

        $dismOutput = & dism.exe /Online /English /AnalyzeComponentStore | Out-String

        $sizeMatch = [regex]::Match($dismOutput, 'Component Store \(WinSxS\) size\s*:\s*([\d.]+)\s*(MB|GB)')
        $cleanupMatch = [regex]::Match($dismOutput, 'Cleanup may free approximately\s*:\s*([\d.]+)\s*(MB|GB)')

        $currentSize = 0
        $recoverableSize = 0

        if ($sizeMatch.Success) {
            $value = [double]$sizeMatch.Groups[1].Value
            $unit = $sizeMatch.Groups[2].Value
            $currentSize = [long]($value * (if ($unit -eq 'GB') { 1GB } else { 1MB }))
        }

        if ($cleanupMatch.Success) {
            $value = [double]$cleanupMatch.Groups[1].Value
            $unit = $cleanupMatch.Groups[2].Value
            $recoverableSize = [long]($value * (if ($unit -eq 'GB') { 1GB } else { 1MB }))
        }

        return @{
            Name            = 'WinSxS'
            Category        = 'System'
            CurrentSize     = $currentSize
            RecoverableSize = $recoverableSize
            Risk            = 'High'
            Path            = "$env:SystemRoot\WinSxS"
            ScanError       = $false
            Details         = 'DISM analysis completed'
        }
    }
    catch {
        return @{
            Name            = 'WinSxS'
            Category        = 'System'
            CurrentSize     = -1
            RecoverableSize = -1
            Risk            = 'High'
            Path            = "$env:SystemRoot\WinSxS"
            ScanError       = $true
            Details         = "Analysis failed: $_"
        }
    }
}

function Invoke-WDCRestorePointAnalysis {
    <#
    .SYNOPSIS
        Analyzes System Restore Point disk usage.
    #>
    try {
        $rp = Get-CimInstance -ClassName Win32_SystemRestore -ErrorAction Stop
        $rpCount = ($rp | Measure-Object).Count

        $vss = Get-CimInstance -ClassName Win32_ShadowStorage -ErrorAction SilentlyContinue
        $vssSize = ($vss | Measure-Object -Property UsedSpace -Sum -ErrorAction SilentlyContinue).Sum

        $currentSize = [long]$vssSize * 1MB
        $recoverableSize = [long]($currentSize * 0.50)

        return @{
            Name            = 'Restore Points'
            Category        = 'System'
            CurrentSize     = [math]::Max(0, $currentSize)
            RecoverableSize = $recoverableSize
            Risk            = 'High'
            Path            = 'VSS'
            ScanError       = $false
            Details         = "$rpCount restore points, $($vssSize) MB used"
        }
    }
    catch {
        return @{
            Name            = 'Restore Points'
            Category        = 'System'
            CurrentSize     = -1
            RecoverableSize = -1
            Risk            = 'High'
            Path            = 'VSS'
            ScanError       = $true
            Details         = 'Analysis failed'
        }
    }
}

function Invoke-WDCBrowserCacheAnalysis {
    <#
    .SYNOPSIS
        Analyzes browser cache sizes for Chrome, Edge, and Firefox.
    .OUTPUTS
        Array of browser cache analysis results.
    .EXAMPLE
        $browserCaches = Invoke-WDCBrowserCacheAnalysis
    #>
    $browsers = @(
        @{ Name = 'Chrome Cache'; Path = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache" },
        @{ Name = 'Chrome Code Cache'; Path = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Code Cache" },
        @{ Name = 'Edge Cache'; Path = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache" },
        @{ Name = 'Edge Code Cache'; Path = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Code Cache" },
        @{ Name = 'Firefox Cache'; Path = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles" }
    )

    $results = [System.Collections.ArrayList]::new()

    foreach ($browser in $browsers) {
        $resolvedPath = Get-WDCResolvedPath -Path $browser.Path
        if (-not (Test-Path -Path $resolvedPath)) { continue }

        $sizeInfo = Get-WDCDirectorySizeInfo -Path $resolvedPath
        [void]$results.Add(@{
            Name            = $browser.Name
            Category        = 'Browser'
            CurrentSize     = $sizeInfo.SizeBytes
            RecoverableSize = [long]($sizeInfo.SizeBytes * 0.85)
            Risk            = 'Low'
            Path            = $resolvedPath
            ScanError       = $false
            Details         = "$($sizeInfo.FileCount) files"
        })
    }

    return $results
}

function Invoke-WDCDevelopmentCacheAnalysis {
    <#
    .SYNOPSIS
        Analyzes development tool caches for space usage.
    .OUTPUTS
        Array of development cache analysis results.
    .EXAMPLE
        $devCaches = Invoke-WDCDevelopmentCacheAnalysis
    #>
    $devPaths = @(
        @{ Name = 'npm Cache'; Path = "$env:APPDATA\npm-cache" },
        @{ Name = 'pnpm Store'; Path = "$env:LOCALAPPDATA\pnpm\store" },
        @{ Name = 'Yarn Cache'; Path = "$env:LOCALAPPDATA\Yarn\Cache" },
        @{ Name = 'NuGet Cache'; Path = "$env:USERPROFILE\.nuget\packages" },
        @{ Name = 'VS Code Cache'; Path = "$env:APPDATA\Code\Cache" },
        @{ Name = 'VS Code Cached Data'; Path = "$env:APPDATA\Code\CachedData" },
        @{ Name = 'VS Caches'; Path = "$env:LOCALAPPDATA\Microsoft\VisualStudio" },
        @{ Name = 'JetBrains Caches'; Path = "$env:LOCALAPPDATA\JetBrains" },
        @{ Name = '.NET SDK Cache'; Path = "$env:USERPROFILE\.dotnet" }
    )

    $results = [System.Collections.ArrayList]::new()

    foreach ($dp in $devPaths) {
        $resolvedPath = Get-WDCResolvedPath -Path $dp.Path
        if (-not (Test-Path -Path $resolvedPath)) { continue }

        $sizeInfo = Get-WDCDirectorySizeInfo -Path $resolvedPath -MaxDepth 2
        [void]$results.Add(@{
            Name            = $dp.Name
            Category        = 'Development'
            CurrentSize     = $sizeInfo.SizeBytes
            RecoverableSize = [long]($sizeInfo.SizeBytes * 0.60)
            Risk            = 'Low'
            Path            = $resolvedPath
            ScanError       = $false
            Details         = "$($sizeInfo.FileCount) files"
        })
    }

    return $results
}

function Get-WDCAnalysisSummary {
    <#
    .SYNOPSIS
        Generates a summary from analysis results.
    .PARAMETER Results
        Array of analysis result hashtables.
    .OUTPUTS
        Hashtable with total, recoverable, and per-category breakdowns.
    .EXAMPLE
        $summary = Get-WDCAnalysisSummary -Results $results
    #>
    param(
        [array]$Results
    )

    $totalCurrent = ($results | Where-Object { $_.CurrentSize -gt 0 } | Measure-Object -Property CurrentSize -Sum).Sum
    $totalRecoverable = ($results | Where-Object { $_.RecoverableSize -gt 0 } | Measure-Object -Property RecoverableSize -Sum).Sum
    $errorCount = ($results | Where-Object { $_.ContainsKey("ScanError") -and $_.ScanError }).Count
    $scannedCount = ($results | Where-Object { $_.CurrentSize -ge 0 }).Count

    $categories = $results | Group-Object -Property Category | ForEach-Object {
        $catRecoverable = ($_.Group | Where-Object { $_.RecoverableSize -gt 0 } | Measure-Object -Property RecoverableSize -Sum).Sum
        $catCurrent = ($_.Group | Where-Object { $_.CurrentSize -gt 0 } | Measure-Object -Property CurrentSize -Sum).Sum
        @{
            Category        = $_.Name
            Count           = $_.Count
            CurrentSize     = [long]$catCurrent
            RecoverableSize = [long]$catRecoverable
        }
    }

    return @{
        TotalScanned       = $scannedCount
        TotalCurrentSize   = [long]$totalCurrent
        TotalRecoverable   = [long]$totalRecoverable
        Errors             = $errorCount
        Categories         = $categories
        ScanTimestamp      = Get-WDCTimestamp
    }
}

Export-ModuleMember -Function @(
    'Invoke-WDCSystemAnalysis',
    'Invoke-WDCBrowserCacheAnalysis',
    'Invoke-WDCDevelopmentCacheAnalysis',
    'Get-WDCAnalysisSummary'
)
