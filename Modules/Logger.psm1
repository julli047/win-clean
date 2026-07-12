<#
.SYNOPSIS
    Logging module for Windows Deep Cleaner - provides structured, timestamped logging.
.DESCRIPTION
    Supports multiple log levels (INFO, WARN, ERROR, DEBUG), automatic log rotation,
    and both file and console output.
#>

#Requires -Version 5.1

$script:LogLevels = @{
    DEBUG = 0
    INFO  = 1
    WARN  = 2
    ERROR = 3
}

$script:CurrentLogLevel = 'INFO'
$script:LogFile = $null
$script:LogInitialized = $false

function Initialize-WDCLogger {
    <#
    .SYNOPSIS
        Initializes the logging system. Creates log directory and opens a new log file.
    .PARAMETER LogPath
        Directory path where log files will be stored.
    .PARAMETER Level
        Minimum log level to capture. Valid values: DEBUG, INFO, WARN, ERROR.
    .EXAMPLE
        Initialize-WDCLogger -LogPath "C:\Logs" -Level INFO
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$LogPath,

        [Parameter(Mandatory = $false)]
        [ValidateSet('DEBUG', 'INFO', 'WARN', 'ERROR')]
        [string]$Level = 'INFO'
    )

    try {
        if (-not (Test-Path -Path $LogPath)) {
            New-Item -Path $LogPath -ItemType Directory -Force | Out-Null
        }

        $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $script:LogFile = Join-Path -Path $LogPath -ChildPath "WDC_$timestamp.log"
        $script:CurrentLogLevel = $Level
        $script:LogInitialized = $true

        Write-WDCLog -Level INFO -Message "Logging initialized. Log file: $script:LogFile"
        Write-WDCLog -Level INFO -Message "PowerShell version: $($PSVersionTable.PSVersion)"
    }
    catch {
        Write-Warning "Failed to initialize logger: $_"
        $script:LogInitialized = $false
    }
}

function Write-WDCLog {
    <#
    .SYNOPSIS
        Writes a log entry with timestamp, level, and message.
    .PARAMETER Level
        Log level for this entry.
    .PARAMETER Message
        The log message text.
    .EXAMPLE
        Write-WDCLog -Level INFO -Message "Analysis completed"
    #>
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('DEBUG', 'INFO', 'WARN', 'ERROR')]
        [string]$Level,

        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    if ($script:LogLevels[$Level] -lt $script:LogLevels[$script:CurrentLogLevel]) {
        return
    }

    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'
    $logEntry = "[$timestamp] [$Level] $Message"

    if ($script:LogInitialized -and $script:LogFile) {
        try {
            Add-Content -Path $script:LogFile -Value $logEntry -ErrorAction SilentlyContinue
        }
        catch {
            Write-Warning "Failed to write to log file: $_"
        }
    }
}

function Write-WDCError {
    <#
    .SYNOPSIS
        Writes an error to the log and optionally to the console.
    .PARAMETER Message
        Error message description.
    .PARAMETER Exception
        Optional exception object to log details from.
    .EXAMPLE
        Write-WDCError -Message "Failed to analyze directory" -Exception $_
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [Parameter(Mandatory = $false)]
        [System.Exception]$Exception = $null
    )

    Write-WDCLog -Level ERROR -Message $Message
    if ($Exception) {
        Write-WDCLog -Level ERROR -Message "Exception: $($Exception.Message)"
        Write-WDCLog -Level DEBUG -Message "Stack trace: $($Exception.StackTrace)"
    }
}

function Close-WDCLogger {
    <#
    .SYNOPSIS
        Closes the current log session and writes a summary entry.
    .EXAMPLE
        Close-WDCLogger
    #>
    if ($script:LogInitialized) {
        Write-WDCLog -Level INFO -Message "Logging session ended."
        $script:LogInitialized = $false
        $script:LogFile = $null
    }
}

function Invoke-WDCLogCleanup {
    <#
    .SYNOPSIS
        Removes log files older than the specified retention period.
    .PARAMETER RetentionDays
        Number of days to keep log files. Files older than this are deleted.
    .PARAMETER LogPath
        Directory containing log files.
    .EXAMPLE
        Invoke-WDCLogCleanup -RetentionDays 30 -LogPath "C:\Logs"
    #>
    param(
        [Parameter(Mandatory = $true)]
        [int]$RetentionDays,

        [Parameter(Mandatory = $true)]
        [string]$LogPath
    )

    try {
        if (-not (Test-Path -Path $LogPath)) { return }

        $cutoff = (Get-Date).AddDays(-$RetentionDays)
        $oldLogs = Get-ChildItem -Path $LogPath -Filter "WDC_*.log" | Where-Object { $_.LastWriteTime -lt $cutoff }

        foreach ($log in $oldLogs) {
            Remove-Item -Path $log.FullName -Force -ErrorAction SilentlyContinue
            Write-WDCLog -Level DEBUG -Message "Removed old log: $($log.Name)"
        }
    }
    catch {
        Write-WDCError -Message "Log cleanup failed" -Exception $_
    }
}

Export-ModuleMember -Function @(
    'Initialize-WDCLogger',
    'Write-WDCLog',
    'Write-WDCError',
    'Close-WDCLogger',
    'Invoke-WDCLogCleanup'
)
