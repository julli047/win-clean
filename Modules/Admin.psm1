<#
.SYNOPSIS
    Admin module for Windows Deep Cleaner - handles privilege detection and elevation.
.DESCRIPTION
    Provides functions to check for administrator privileges, request elevation,
    and verify that the tool has necessary permissions for its operations.
#>

#Requires -Version 5.1

function Test-WDCAdministrator {
    <#
    .SYNOPSIS
        Checks if the current PowerShell session is running with administrator privileges.
    .OUTPUTS
        Boolean - $true if running as administrator, otherwise $false.
    .EXAMPLE
        if (Test-WDCAdministrator) { "Running elevated" }
    #>
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Request-WDCElevation {
    <#
    .SYNOPSIS
        Restarts the current script with administrator privileges.
    .DESCRIPTION
        If not already running as administrator, this function relaunches the script
        with a UAC prompt. Returns $true if already elevated, $false if elevation was cancelled.
    .OUTPUTS
        Boolean indicating whether the session is elevated after the attempt.
    .EXAMPLE
        if (-not (Request-WDCElevation)) { exit }
    #>
    param(
        [string]$ScriptPath = $MyInvocation.ScriptName
    )

    if (Test-WDCAdministrator) {
        return $true
    }

    Write-WDCWarning "Windows Deep Cleaner requires administrator privileges for most operations."

    if (-not (Read-WDCConfirm -Message "Restart as Administrator?" -Default $true)) {
        return $false
    }

    try {
        $startParams = @{
            FilePath     = 'powershell.exe'
            Verb         = 'RunAs'
            ArgumentList = "-NoExit -File `"$ScriptPath`""
        }

        if ($PSVersionTable.PSEdition -eq 'Core') {
            $startParams.FilePath = 'pwsh.exe'
        }

        Start-Process @startParams
        Write-WDCSuccess "Elevation requested. The new window will open with admin privileges."
        return $false
    }
    catch {
        Write-WDCError "Failed to request elevation: $_"
        return $false
    }
}

function Test-WDCFeature {
    <#
    .SYNOPSIS
        Checks if a specific Windows feature or capability is available.
    .PARAMETER Feature
        The feature name to check. Supported values: DISM, SFC, RestorePoint, BitLocker.
    .OUTPUTS
        Boolean indicating whether the feature is available.
    .EXAMPLE
        Test-WDCFeature -Feature DISM
    #>
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('DISM', 'SFC', 'RestorePoint', 'BitLocker', 'TRIM', 'HyperV')]
        [string]$Feature
    )

    switch ($Feature) {
        'DISM' {
            return $null -ne (Get-Command 'dism.exe' -ErrorAction SilentlyContinue)
        }
        'SFC' {
            return $null -ne (Get-Command 'sfc.exe' -ErrorAction SilentlyContinue)
        }
        'RestorePoint' {
            try {
                $rp = Get-CimInstance -ClassName Win32_SystemRestore -ErrorAction Stop
                return $null -ne $rp
            }
            catch { return $false }
        }
        'BitLocker' {
            try {
                $bl = Get-CimInstance -ClassName Win32_EncryptableVolume -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -ErrorAction Stop
                return $null -ne $bl
            }
            catch { return $false }
        }
        'TRIM' {
            try {
                $fs = Get-CimInstance -ClassName MSFT_PhysicalDisk -Namespace 'root\Microsoft\Windows\Storage' -ErrorAction Stop
                return ($fs | Where-Object { $null -ne $_ }).Count -gt 0
            }
            catch { return $false }
        }
        'HyperV' {
            try {
                $hv = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -ErrorAction Stop
                return $hv.State -eq 'Enabled'
            }
            catch { return $false }
        }
    }
}

function Test-WDCPowerShellVersion {
    <#
    .SYNOPSIS
        Checks if the PowerShell version meets the minimum requirement (5.1).
    .OUTPUTS
        Boolean indicating whether the version requirement is met.
    .EXAMPLE
        Test-WDCPowerShellVersion
    #>
    return $PSVersionTable.PSVersion.Major -ge 5 -and $PSVersionTable.PSVersion.Minor -ge 1
}

function Test-WDCScriptExecution {
    <#
    .SYNOPSIS
        Checks if PowerShell script execution is allowed.
    .OUTPUTS
        Hashtable with ExecutionPolicy and IsAllowed.
    #>
    try {
        $policy = Get-ExecutionPolicy -Scope CurrentUser -ErrorAction Stop
        $isAllowed = $policy -in 'RemoteSigned', 'Unrestricted', 'Bypass'
        return @{
            ExecutionPolicy = $policy
            IsAllowed       = $isAllowed
        }
    }
    catch {
        return @{ ExecutionPolicy = 'Unknown'; IsAllowed = $false }
    }
}

Export-ModuleMember -Function @(
    'Test-WDCAdministrator',
    'Request-WDCElevation',
    'Test-WDCFeature',
    'Test-WDCPowerShellVersion',
    'Test-WDCScriptExecution'
)
