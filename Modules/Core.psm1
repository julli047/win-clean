<#
.SYNOPSIS
    Core module for Windows Deep Cleaner - provides constants, environment detection, and shared state.
.DESCRIPTION
    This module defines version information, supported operating systems, configuration paths,
    and environment detection functions used across all other modules.
#>

#Requires -Version 5.1

# Module scoped variables
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot
$script:ConfigPath = Join-Path -Path $script:ModuleRoot -ChildPath "Config\settings.json"
$script:LogPath = Join-Path -Path $script:ModuleRoot -ChildPath "Logs"
$script:AppVersion = "1.0.0"
$script:AppName = "Windows Deep Cleaner"

# Supported Windows versions
$script:MinWindowsBuild = 10240  # Windows 10 RTM
$script:SupportedPlatforms = @("Microsoft Windows 10", "Microsoft Windows 11")

function Get-WDCVersion {
    <#
    .SYNOPSIS
        Returns the current application version.
    .EXAMPLE
        Get-WDCVersion
    #>
    return $script:AppVersion
}

function Get-WDCAppName {
    <#
    .SYNOPSIS
        Returns the application name.
    #>
    return $script:AppName
}

function Get-WDCModuleRoot {
    <#
    .SYNOPSIS
        Returns the root directory of the application.
    #>
    return $script:ModuleRoot
}

function Get-WDCConfigPath {
    <#
    .SYNOPSIS
        Returns the full path to the settings.json configuration file.
    #>
    return $script:ConfigPath
}

function Get-WDCLogPath {
    <#
    .SYNOPSIS
        Returns the path to the logs directory.
    #>
    return $script:LogPath
}

function Get-WindowsVersion {
    <#
    .SYNOPSIS
        Detects the current Windows version and build number.
    .OUTPUTS
        Hashtable with ProductName, Version, Build, DisplayVersion.
    #>
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        return @{
            ProductName     = $os.Caption
            Version         = $os.Version
            Build           = $os.BuildNumber
            DisplayVersion  = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -Name DisplayVersion -ErrorAction SilentlyContinue).DisplayVersion
        }
    }
    catch {
        return @{ ProductName = "Unknown"; Version = "0.0"; Build = "0"; DisplayVersion = "N/A" }
    }
}

function Test-SupportedPlatform {
    <#
    .SYNOPSIS
        Checks if the current OS is a supported Windows version.
    .OUTPUTS
        Boolean indicating whether the platform is supported.
    #>
    $os = Get-WindowsVersion
    foreach ($platform in $script:SupportedPlatforms) {
        if ($os.ProductName -like "$platform*") {
            return $true
        }
    }
    return $false
}

function Get-PowerShellVersionTable {
    <#
    .SYNOPSIS
        Returns the current PowerShell version details.
    .OUTPUTS
        Hashtable with Edition, Version, Major, PSVersion.
    #>
    return @{
        Edition    = $PSVersionTable.PSEdition
        Version    = "$($PSVersionTable.PSVersion.Major).$($PSVersionTable.PSVersion.Minor)"
        Major      = $PSVersionTable.PSVersion.Major
        PSVersion  = $PSVersionTable.PSVersion
    }
}

Export-ModuleMember -Function @(
    'Get-WDCVersion',
    'Get-WDCAppName',
    'Get-WDCModuleRoot',
    'Get-WDCConfigPath',
    'Get-WDCLogPath',
    'Get-WindowsVersion',
    'Test-SupportedPlatform',
    'Get-PowerShellVersionTable'
)
