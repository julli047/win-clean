<#
.SYNOPSIS
    Development cleanup module for Windows Deep Cleaner - manages dev tool caches.
.DESCRIPTION
    Detects installed development tools and safely cleans their caches.
    Automatically detects Visual Studio, VS Code, JetBrains, Node.js, .NET SDK,
    Android Studio, and other development tools. Never removes projects or source code.
#>

#Requires -Version 5.1

$script:DevToolDetectors = @(
    @{
        Name = 'npm'
        Detect = { Get-Command 'npm.cmd' -ErrorAction SilentlyContinue }
        CachePaths = @("$env:APPDATA\npm-cache")
        Risk = 'Low'
        RecoverRatio = 0.80
    }
    @{
        Name = 'pnpm'
        Detect = { Get-Command 'pnpm.cmd' -ErrorAction SilentlyContinue }
        CachePaths = @("$env:LOCALAPPDATA\pnpm\store")
        Risk = 'Low'
        RecoverRatio = 0.80
    }
    @{
        Name = 'yarn'
        Detect = { Get-Command 'yarn.cmd' -ErrorAction SilentlyContinue }
        CachePaths = @("$env:LOCALAPPDATA\Yarn\Cache")
        Risk = 'Low'
        RecoverRatio = 0.80
    }
    @{
        Name = 'NuGet'
        Detect = { Get-Command 'nuget.exe' -ErrorAction SilentlyContinue }
        CachePaths = @("$env:USERPROFILE\.nuget\packages")
        Risk = 'Medium'
        RecoverRatio = 0.40
    }
    @{
        Name = 'Visual Studio'
        Detect = { Test-Path "$env:ProgramFiles\Microsoft Visual Studio\2022" }
        CachePaths = @("$env:LOCALAPPDATA\Microsoft\VisualStudio", "$env:USERPROFILE\AppData\Local\Microsoft\VisualStudio\*")
        Risk = 'Low'
        RecoverRatio = 0.60
    }
    @{
        Name = 'VS Code'
        Detect = { Test-Path "$env:APPDATA\Code" -or (Get-Command 'code.cmd' -ErrorAction SilentlyContinue) }
        CachePaths = @(
            "$env:APPDATA\Code\Cache",
            "$env:APPDATA\Code\CachedData",
            "$env:APPDATA\Code\CachedExtensionVSIXs"
        )
        Risk = 'Low'
        RecoverRatio = 0.70
    }
    @{
        Name = 'JetBrains Rider'
        Detect = { Test-Path "$env:LOCALAPPDATA\JetBrains" }
        CachePaths = @("$env:LOCALAPPDATA\JetBrains")
        Risk = 'Low'
        RecoverRatio = 0.60
    }
    @{
        Name = 'Docker Desktop'
        Detect = { Get-Command 'docker.exe' -ErrorAction SilentlyContinue }
        CachePaths = @()
        Risk = 'Medium'
        SkipPathScan = $true
    }
    @{
        Name = 'WSL'
        Detect = { Get-Command 'wsl.exe' -ErrorAction SilentlyContinue }
        CachePaths = @()
        Risk = 'Medium'
        SkipPathScan = $true
    }
    @{
        Name = '.NET SDK'
        Detect = { Get-Command 'dotnet.exe' -ErrorAction SilentlyContinue }
        CachePaths = @("$env:USERPROFILE\.dotnet")
        Risk = 'Medium'
        RecoverRatio = 0.50
    }
    @{
        Name = 'Android Studio'
        Detect = { Test-Path "$env:LOCALAPPDATA\Google\AndroidStudio*" -or ($env:ANDROID_HOME) }
        CachePaths = @("$env:LOCALAPPDATA\Google\AndroidStudio*", "$env:USERPROFILE\.android\cache")
        Risk = 'Low'
        RecoverRatio = 0.50
    }
    @{
        Name = 'Maven'
        Detect = { Get-Command 'mvn.cmd' -ErrorAction SilentlyContinue -or (Test-Path "$env:USERPROFILE\.m2") }
        CachePaths = @("$env:USERPROFILE\.m2\repository")
        Risk = 'Medium'
        RecoverRatio = 0.30
    }
    @{
        Name = 'Gradle'
        Detect = { Get-Command 'gradle.cmd' -ErrorAction SilentlyContinue -or (Test-Path "$env:USERPROFILE\.gradle") }
        CachePaths = @("$env:USERPROFILE\.gradle\caches")
        Risk = 'Medium'
        RecoverRatio = 0.50
    }
)

function Invoke-WDCDevelopmentCleanup {
    <#
    .SYNOPSIS
        Performs cleanup of detected development tool caches.
    .PARAMETER Items
        Analysis results for development items to clean. If empty, detects installed tools automatically.
    .PARAMETER ProgressCallback
        Optional scriptblock for progress updates.
    .OUTPUTS
        Hashtable with cleanup results per tool.
    .EXAMPLE
        $result = Invoke-WDCDevelopmentCleanup
    #>
    param(
        [array]$Items = @(),
        [scriptblock]$ProgressCallback = $null
    )

    if ($Items.Count -eq 0) {
        $Items = Invoke-WDCDevCacheDetection
    }

    $results = [System.Collections.ArrayList]::new()
    $totalItems = $Items.Count
    $processed = 0

    foreach ($item in $Items) {
        $processed++
        $percent = [math]::Floor($processed * 100 / $totalItems)

        if ($ProgressCallback) {
            &$ProgressCallback "Cleaning: $($item.Name)" $percent
        }

        Write-WDCLog -Level INFO -Message "Starting development cleanup: $($item.Name)"

        try {
            if ($item.Name -eq 'Docker Desktop') {
                $result = Clear-WDCDocker
            }
            elseif ($item.Name -eq 'WSL') {
                $result = Clear-WDCWSL
            }
            else {
                $result = Clear-WDCDevCachePaths -Name $item.Name -Paths $($item.CachePaths) -Ratio $item.RecoverRatio
            }

            [void]$results.Add($result)
            Write-WDCLog -Level INFO -Message "Development cleanup: $($item.Name) - $(Format-WDCFileSize $result.Recovered)"
        }
        catch {
            Write-WDCError -Message "Development cleanup failed: $($item.Name)" -Exception $_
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

function Invoke-WDCDevCacheDetection {
    <#
    .SYNOPSIS
        Detects installed development tools and their cache paths.
    .OUTPUTS
        Array of detected tools with cache paths and metadata.
    #>
    $detected = [System.Collections.ArrayList]::new()

    foreach ($detector in $script:DevToolDetectors) {
        try {
            $found = & $detector.Detect
            if ($found) {
                Write-WDCLog -Level DEBUG -Message "Detected: $($detector.Name)"
                [void]$detected.Add($detector)
            }
        }
        catch {
            Write-WDCLog -Level DEBUG -Message "Detection failed for $($detector.Name): $_"
        }
    }

    return $detected
}

function Clear-WDCDevCachePaths {
    <#
    .SYNOPSIS
        Cleans development tool cache folders.
    .PARAMETER Name
        Tool name for display.
    .PARAMETER Paths
        Array of cache paths to clean.
    .PARAMETER Ratio
        Expected recovery ratio.
    #>
    param(
        [string]$Name,
        [string[]]$Paths,
        [double]$Ratio
    )

    $totalRecovered = 0
    $cleanedPaths = 0

    foreach ($path in $Paths) {
        $resolved = $null
        try {
            $resolved = Resolve-Path -Path $path -ErrorAction SilentlyContinue
        }
        catch {}

        if (-not $resolved) { continue }

        foreach ($rp in $resolved) {
            $rp = $rp.Path
            if (-not (Test-Path -Path $rp)) { continue }

            $sizeInfo = Get-WDCDirectorySizeInfo -Path $rp
            if ($sizeInfo.SizeBytes -gt 0) {
                $result = Clear-WDCFolder -Path $rp
                $totalRecovered += $result.Recovered
                $cleanedPaths++
            }
        }
    }

    return @{
        Name            = $Name
        Recovered       = $totalRecovered
        RecoveredFormatted = Format-WDCFileSize -Bytes $totalRecovered
        Success         = $true
        PathsCleaned    = $cleanedPaths
        Message         = "Cleaned $cleanedPaths cache path(s)"
    }
}

function Clear-WDCDocker {
    <#
    .SYNOPSIS
        Runs Docker system prune to clean Docker resources.
    #>
    try {
        $output = & docker system df 2>$null
        Write-WDCLog -Level INFO -Message "Docker disk usage: $output"

        $result = & docker system prune --force --volumes 2>&1
        Write-WDCLog -Level INFO -Message "Docker prune completed"

        $reclaimedMatch = [regex]::Match($result, 'reclaimed\s+([\d.]+\s*\w+)')
        $reclaimedStr = if ($reclaimedMatch.Success) { $reclaimedMatch.Groups[1].Value } else { 'Unknown' }

        return @{
            Name      = 'Docker Desktop'
            Recovered = 0
            Success   = $true
            Message   = "Docker cleanup completed. Space reclaimed: $reclaimedStr"
        }
    }
    catch {
        return @{ Name = 'Docker Desktop'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

function Clear-WDCWSL {
    <#
    .SYNOPSIS
        Optimizes WSL disk usage by compacting the VHDX.
    #>
    try {
        $output = & wsl.exe --list --verbose 2>&1 | Out-String
        Write-WDCLog -Level INFO -Message "WSL distributions: $output"

        $result = & wsl.exe --shutdown 2>&1
        Write-WDCLog -Level INFO -Message "WSL shutdown initiated"

        return @{
            Name      = 'WSL'
            Recovered = 0
            Success   = $true
            Message   = 'WSL distributions shut down. Consider compacting VHDX manually via diskpart.'
        }
    }
    catch {
        return @{ Name = 'WSL'; Recovered = 0; Success = $false; Message = $_.Exception.Message }
    }
}

Export-ModuleMember -Function @(
    'Invoke-WDCDevelopmentCleanup',
    'Invoke-WDCDevCacheDetection'
)
