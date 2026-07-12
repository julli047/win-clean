<#
.SYNOPSIS
    Console UI module for win-clean - provides colored output, menus, progress bars, and tables.
.DESCRIPTION
    Implements a modern console interface with Unicode box drawing, progress indicators,
    and formatted tables for a professional user experience.
#>

#Requires -Version 5.1

$script:UseColor = $true
$script:UseUnicode = $true
$script:UseProgressBar = $true
$script:ConsoleWidth = 80
$script:DefaultForeground = 'White'

# Unicode box-drawing characters
$script:BoxChars = @{
    H  = [char]0x2550  # ═
    V  = [char]0x2551  # ║
    TL = [char]0x2554  # ╔
    TR = [char]0x2557  # ╗
    BL = [char]0x255A  # ╚
    BR = [char]0x255D  # ╝
    LT = [char]0x2560  # ╠
    RT = [char]0x2563  # ╣
    TT = [char]0x2566  # ╦
    BT = [char]0x2569  # ╩
    CR = [char]0x256C  # ╬
    ARROW = [char]0x25B6 # ▶
    CHECK = [char]0x2713 # ✓
    CROSS = [char]0x2717 # ✗
    WARN  = [char]0x26A0 # ⚠
    INFO  = [char]0x2139 # ℹ
    GEAR  = [char]0x2699 # ⚙
    STAR  = [char]0x2605 # ★
}

$script:AsciiChars = @{
    H  = '='
    V  = '|'
    TL = '+'
    TR = '+'
    BL = '+'
    BR = '+'
    LT = '+'
    RT = '+'
    TT = '+'
    BT = '+'
    CR = '+'
    ARROW = '>'
    CHECK = '+'
    CROSS = 'x'
    WARN  = '!'
    INFO  = 'i'
    GEAR  = '*'
    STAR  = '*'
}

function Initialize-WDCUI {
    <#
    .SYNOPSIS
        Initializes the UI module with configuration from settings.
    .PARAMETER EnableColor
        Whether to enable colored console output.
    .PARAMETER EnableUnicode
        Whether to use Unicode box-drawing characters.
    .PARAMETER EnableProgress
        Whether to show progress bars.
    .EXAMPLE
        Initialize-WDCUI -EnableColor $true -EnableUnicode $true -EnableProgress $true
    #>
    param(
        [bool]$EnableColor = $true,
        [bool]$EnableUnicode = $true,
        [bool]$EnableProgress = $true
    )

    $script:UseColor = $EnableColor
    $script:UseUnicode = $EnableUnicode
    $script:UseProgressBar = $EnableProgress

    try {
        $script:ConsoleWidth = $Host.UI.RawUI.WindowSize.Width
        if ($script:ConsoleWidth -lt 60) { $script:ConsoleWidth = 80 }
    }
    catch {
        $script:ConsoleWidth = 80
    }
}

function Get-WDCChar {
    <#
    .SYNOPSIS
        Returns the appropriate box-drawing character based on Unicode setting.
    #>
    param([string]$CharName)
    if ($script:UseUnicode) { return "$($script:BoxChars[$CharName])" }
    return "$($script:AsciiChars[$CharName])"
}

function Write-WDCLine {
    <#
    .SYNOPSIS
        Writes a colored line to the console.
    .PARAMETER Message
        The message to display.
    .PARAMETER ForegroundColor
        Text color.
    .PARAMETER BackgroundColor
        Background color.
    .EXAMPLE
        Write-WDCLine -Message "Hello" -ForegroundColor Green
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [System.ConsoleColor]$ForegroundColor = 'White',

        [System.ConsoleColor]$BackgroundColor = 'Black'
    )

    if ($script:UseColor) {
        Write-Host $Message -ForegroundColor $ForegroundColor -BackgroundColor $BackgroundColor
    }
    else {
        Write-Host $Message
    }
}

function Write-WDCHorizontalRule {
    <#
    .SYNOPSIS
        Draws a horizontal rule using box-drawing characters.
    .PARAMETER Title
        Optional title to display in the center of the rule.
    .EXAMPLE
        Write-WDCHorizontalRule -Title " Main Menu "
    #>
    param(
        [string]$Title = ''
    )

    $char = Get-WDCChar 'H'
    $width = $script:ConsoleWidth

    if ([string]::IsNullOrEmpty($Title)) {
        $line = $char * $width
    }
    else {
        $padding = ($width - $Title.Length) / 2
        if ($padding -lt 2) { $padding = 2 }
        $left = $char * [math]::Max(0, [math]::Floor($padding) - 1)
        $right = $char * [math]::Max(0, $width - $left.Length - $Title.Length - 2)
        $line = " $left$Title$right "
    }

    Write-WDCLine -Message $line -ForegroundColor Cyan
}

function Write-WDCHeader {
    <#
    .SYNOPSIS
        Displays the application header/banner.
    #>
    param(
        [string]$Title = (Get-WDCAppName),
        [string]$Version = (Get-WDCVersion),
        [string]$Subtitle = ''
    )

    $h = Get-WDCChar 'H'
    $v = Get-WDCChar 'V'
    $tl = Get-WDCChar 'TL'
    $tr = Get-WDCChar 'TR'
    $bl = Get-WDCChar 'BL'
    $br = Get-WDCChar 'BR'
    $width = $script:ConsoleWidth

    $topLine = $tl + ($h * ($width - 2)) + $tr
    $titleLine = "$v $Title".PadRight($width - 1) + $v
    $verLine = "$v  Version $Version".PadRight($width - 1) + $v

    Write-WDCLine -Message $topLine -ForegroundColor Cyan

    if (-not [string]::IsNullOrEmpty($Subtitle)) {
        $subLine = "$v $Subtitle".PadRight($width - 1) + $v
        Write-WDCLine -Message $subLine -ForegroundColor Cyan
    }

    Write-WDCLine -Message $titleLine -ForegroundColor Cyan
    Write-WDCLine -Message $verLine -ForegroundColor Cyan

    $os = Get-WindowsVersion
    $osLine = "$v $($os.ProductName) [Build $($os.Build)]".PadRight($width - 1) + $v
    Write-WDCLine -Message $osLine -ForegroundColor Cyan

    $adminStatus = if (Test-WDCAdministrator) { "YES" } else { "NO" }
    $adminColor = if (Test-WDCAdministrator) { 'Green' } else { 'Yellow' }
    $adminLine = "$v  Administrator: ".PadRight($width - 18) + "$adminStatus".PadRight(15) + $v
    Write-Host "$v  Administrator: " -ForegroundColor Cyan -NoNewline
    Write-WDCLine -Message ("$adminStatus".PadRight($width - 19) + "$v") -ForegroundColor $adminColor

    $bottomLine = $bl + ($h * ($width - 2)) + $br
    Write-WDCLine -Message $bottomLine -ForegroundColor Cyan
}

function Show-WDCMenu {
    <#
    .SYNOPSIS
        Displays a numbered menu and returns the user's selection.
    .PARAMETER Title
        Menu title.
    .PARAMETER Options
        Array of menu option strings.
    .PARAMETER Footer
        Optional footer text.
    .OUTPUTS
        Integer representing the selected option number (0-based).
    .EXAMPLE
        Show-WDCMenu -Title "Main Menu" -Options @("Option 1", "Option 2") -Footer "0: Exit"
    #>
    param(
        [string]$Title = 'Menu',
        [string[]]$Options = @(),
        [string]$Footer = '0: Exit'
    )

    Write-WDCHorizontalRule -Title " $Title "
    Write-Host ""

    for ($i = 0; $i -lt $Options.Count; $i++) {
        $num = $i + 1
        Write-WDCLine -Message "  $num. $($Options[$i])" -ForegroundColor $script:DefaultForeground
    }

    Write-Host ""
    Write-WDCLine -Message "  $Footer" -ForegroundColor Gray
    Write-Host ""

    do {
        try {
            $input = Read-Host "  Select option"
            if ([string]::IsNullOrWhiteSpace($input)) { continue }
            if ($input -eq '0') { return -1 }
            $selection = [int]$input
            if ($selection -ge 1 -and $selection -le $Options.Count) {
                return $selection - 1
            }
        }
        catch {}
        Write-WDCLine -Message "  Invalid selection. Please try again." -ForegroundColor Red
    } while ($true)
}

function Show-WDCProgress {
    <#
    .SYNOPSIS
        Displays a progress bar for long-running operations.
    .PARAMETER Activity
        Description of the current activity.
    .PARAMETER PercentComplete
        Percentage complete (0-100).
    .PARAMETER Status
        Current status message.
    .EXAMPLE
        Show-WDCProgress -Activity "Scanning" -PercentComplete 50 -Status "Processing..."
    #>
    param(
        [string]$Activity = 'Processing',
        [int]$PercentComplete = 0,
        [string]$Status = ''
    )

    if (-not $script:UseProgressBar) {
        if ($PercentComplete -eq 0) {
            Write-Host "  $Activity... " -NoNewline
        }
        if ($PercentComplete -ge 100) {
            Write-WDCLine -Message "Done" -ForegroundColor Green
        }
        return
    }

    $barWidth = $script:ConsoleWidth - 12
    if ($barWidth -lt 20) { $barWidth = 20 }

    $filled = [math]::Max(0, [math]::Min($barWidth, [math]::Floor($barWidth * $PercentComplete / 100)))
    $empty = $barWidth - $filled

    $block = if ($script:UseUnicode) { "$([char]0x2588)" } else { '#' }
    $bar = $block * $filled + '-' * $empty

    Write-Host "`r  [$bar] $($PercentComplete)% " -NoNewline
    if ($PercentComplete -ge 100) {
        Write-Host ""
    }
}

function Write-WDCSuccess {
    <#
    .SYNOPSIS
        Writes a success message with checkmark icon.
    #>
    param([string]$Message)
    $icon = Get-WDCChar 'CHECK'
    Write-WDCLine -Message "  $icon $Message" -ForegroundColor Green
}

function Write-WDCError {
    <#
    .SYNOPSIS
        Writes an error message with cross icon.
    #>
    param([string]$Message)
    $icon = Get-WDCChar 'CROSS'
    Write-WDCLine -Message "  $icon $Message" -ForegroundColor Red
}

function Write-WDCWarning {
    <#
    .SYNOPSIS
        Writes a warning message with warning icon.
    #>
    param([string]$Message)
    $icon = Get-WDCChar 'WARN'
    Write-WDCLine -Message "  $icon $Message" -ForegroundColor Yellow
}

function Write-WDCInfo {
    <#
    .SYNOPSIS
        Writes an info message with info icon.
    #>
    param([string]$Message)
    $icon = Get-WDCChar 'INFO'
    Write-WDCLine -Message "  $icon $Message" -ForegroundColor Blue
}

function Show-WDCTable {
    <#
    .SYNOPSIS
        Displays data in a formatted table.
    .PARAMETER Headers
        Array of column header strings.
    .PARAMETER Rows
        Array of rows, each row is an array of values.
    .PARAMETER Colors
        Array of foreground colors per column.
    .EXAMPLE
        Show-WDCTable -Headers @("Item", "Size") -Rows @(@("Temp", "1.2 GB"), @("Cache", "500 MB"))
    #>
    param(
        [string[]]$Headers,
        [array[]]$Rows,
        [System.ConsoleColor[]]$Colors = @()
    )

    if ($Rows.Count -eq 0) {
        Write-WDCInfo "No data to display."
        return
    }

    $colCount = $Headers.Count
    $colWidths = @()

    for ($c = 0; $c -lt $colCount; $c++) {
        $maxLen = $Headers[$c].Length
        foreach ($row in $Rows) {
            if ($row.Count -gt $c -and $null -ne $row[$c]) {
                $len = $row[$c].ToString().Length
                if ($len -gt $maxLen) { $maxLen = $len }
            }
        }
        $colWidths += [math]::Min($maxLen + 2, 60)
    }

    $totalWidth = $colWidths | ForEach-Object { $_ + 3 } | Measure-Object -Sum | Select-Object -ExpandProperty Sum
    $totalWidth += 1

    $v = Get-WDCChar 'V'
    $h = Get-WDCChar 'H'
    $tt = Get-WDCChar 'TT'
    $bt = Get-WDCChar 'BT'
    $lt = Get-WDCChar 'LT'
    $rt = Get-WDCChar 'RT'
    $tl = Get-WDCChar 'TL'
    $tr = Get-WDCChar 'TR'
    $bl = Get-WDCChar 'BL'
    $br = Get-WDCChar 'BR'

    # Top border
    $line = $tl
    for ($c = 0; $c -lt $colCount; $c++) {
        $line += $h * ($colWidths[$c] + 1)
        if ($c -lt $colCount - 1) { $line += $tt } else { $line += $tr }
    }

    # Header row
    $headerLine = $v
    for ($c = 0; $c -lt $colCount; $c++) {
        $cell = " $($Headers[$c])".PadRight($colWidths[$c] + 1)
        if ($c -lt $Colors.Count) {
            $headerLine += "$cell$v"
        }
        else {
            $headerLine += "$cell$v"
        }
    }

    # Separator
    $sepLine = $lt
    for ($c = 0; $c -lt $colCount; $c++) {
        $sepLine += $h * ($colWidths[$c] + 1)
        if ($c -lt $colCount - 1) { $sepLine += $cr } else { $sepLine += $rt }
    }

    Write-WDCLine -Message $line -ForegroundColor Cyan
    Write-WDCLine -Message $headerLine -ForegroundColor Cyan

    if ($Rows.Count -gt 0) {
        Write-WDCLine -Message $sepLine -ForegroundColor Cyan
    }

    # Data rows
    foreach ($row in $Rows) {
        $dataLine = $v
        for ($c = 0; $c -lt $colCount; $c++) {
            $val = if ($c -lt $row.Count -and $null -ne $row[$c]) { $row[$c].ToString() } else { '' }
            $cell = " $val".PadRight($colWidths[$c] + 1)

            if ($c -lt $Colors.Count) {
                Write-Host $v -ForegroundColor Cyan -NoNewline
                Write-Host $cell -ForegroundColor $Colors[$c] -NoNewline
            }
            else {
                $dataLine += "$cell$v"
            }
        }
        if ($Colors.Count -eq 0) {
            Write-WDCLine -Message $dataLine -ForegroundColor $script:DefaultForeground
        }
        else {
            Write-Host $v -ForegroundColor Cyan
        }
    }

    # Bottom border
    $botLine = $bl
    for ($c = 0; $c -lt $colCount; $c++) {
        $botLine += $h * ($colWidths[$c] + 1)
        if ($c -lt $colCount - 1) { $botLine += $bt } else { $botLine += $br }
    }
    Write-WDCLine -Message $botLine -ForegroundColor Cyan
}

function Read-WDCConfirm {
    <#
    .SYNOPSIS
        Prompts the user for a yes/no confirmation.
    .PARAMETER Message
        Confirmation message.
    .PARAMETER Default
        Default answer: $true for Yes, $false for No.
    .OUTPUTS
        Boolean indicating user confirmation.
    .EXAMPLE
        Read-WDCConfirm -Message "Proceed with cleanup?" -Default $false
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [bool]$Default = $false
    )

    $prompt = if ($Default) { " [Y/n]: " } else { " [y/N]: " }
    do {
        $response = Read-Host "  $Message$prompt"
        if ([string]::IsNullOrWhiteSpace($response)) { return $Default }
        $response = $response.ToLower().Trim()
        if ($response -in 'y', 'yes') { return $true }
        if ($response -in 'n', 'no') { return $false }
        Write-WDCLine -Message "  Please answer 'y' or 'n'." -ForegroundColor Yellow
    } while ($true)
}

Export-ModuleMember -Function @(
    'Initialize-WDCUI',
    'Get-WDCChar',
    'Write-WDCLine',
    'Write-WDCHorizontalRule',
    'Write-WDCHeader',
    'Show-WDCMenu',
    'Show-WDCProgress',
    'Write-WDCSuccess',
    'Write-WDCError',
    'Write-WDCWarning',
    'Write-WDCInfo',
    'Show-WDCTable',
    'Read-WDCConfirm'
)
