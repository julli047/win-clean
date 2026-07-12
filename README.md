# Windows Deep Cleaner

> Professional Windows system analysis and cleanup utility. Production-ready, Sysinternals-quality tool for Windows 10 and Windows 11.

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-blue)](https://github.com/PowerShell/PowerShell)
[![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-brightgreen)](https://www.microsoft.com/windows)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen)](CONTRIBUTING.md)

## Overview

Windows Deep Cleaner is a modular, professional-grade PowerShell utility for analyzing and cleaning Windows systems. It follows a strict **analyze-first, confirm-before-cleanup** philosophy — never modifying anything without explicit user consent.

### Key Features

- **Read-Only Analysis** — Scans 20+ system locations and provides detailed space reports
- **Multi-Level Cleanup** — Safe, Development, Advanced, and Expert cleanup tiers
- **Interactive Console UI** — Unicode box drawing, colored output, progress bars, formatted tables
- **Comprehensive Health Check** — 20 diagnostic checks including DISM, SFC, SMART, BitLocker
- **Custom Mode** — Select individual cleanup items
- **Largest Folders Scanner** — Find space-consuming directories
- **Detailed Logging** — Timestamped logs with rotation
- **HTML Reports** — Formatted analysis and cleanup reports
- **Modular Architecture** — 12 focused modules following PowerShell best practices

## Requirements

| Requirement | Minimum |
|------------|---------|
| OS | Windows 10 (Build 10240+) or Windows 11 |
| PowerShell | 5.1 or later (PowerShell 7+ recommended) |
| Permissions | Administrator (recommended for full functionality) |
| Execution Policy | `RemoteSigned` or `Bypass` |

## Installation

### Option 1: Download (Recommended)

1. Download the latest release from [Releases](https://github.com/WindowsDeepCleaner/Windows-Deep-Cleaner/releases)
2. Extract the ZIP archive
3. Run `.\Windows-Deep-Cleaner.ps1`

### Option 2: Clone

```powershell
git clone https://github.com/WindowsDeepCleaner/Windows-Deep-Cleaner.git
cd Windows-Deep-Cleaner
.\Windows-Deep-Cleaner.ps1
```

### Option 3: Build from Source

```powershell
.\build.ps1 -Package
```

## Quick Start

```powershell
# Set execution policy (if needed)
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

# Run the tool
.\Windows-Deep-Cleaner.ps1

# Or run as Administrator (recommended)
Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoExit -File `"$(Get-Location)\Windows-Deep-Cleaner.ps1`""
```

### First Run

1. Select **1. Analyze Computer** for a complete system scan
2. Review the analysis results and estimated recovery
3. Select **2. Safe Cleanup** to start with low-risk items
4. Progress through Advanced/Expert cleanup as needed

## Main Menu

```
═══════════════════════════════════════════════════════
║ Windows Deep Cleaner                                ║
║  Version 1.0                                        ║
║  Windows 11 [Build 22631]                           ║
║  Administrator: YES                                 ║
═══════════════════════════════════════════════════════

  MAIN MENU

  1. Analyze Computer
  2. Safe Cleanup
  3. Development Cleanup
  4. Advanced Cleanup
  5. Expert Cleanup
  6. Custom Cleanup
  7. Largest Folders
  8. Health Check
  9. Settings
  0. Exit
```

## Cleanup Levels

### Safe Cleanup (Low Risk)
Temporary files, Recycle Bin, thumbnail cache, browser caches, crash dumps, error reports, delivery optimization files, font cache, Defender cache.

### Development Cleanup
Automatically detects installed development tools and cleans their caches: npm, pnpm, yarn, NuGet, Visual Studio, VS Code, JetBrains, Docker, WSL, .NET SDK, Android Studio, Maven, Gradle.

### Advanced Cleanup (Medium/High Risk)
DISM component store, Windows.old removal, driver store cleanup, event log cleanup, restore point management, prefetch cleanup.

### Expert Cleanup (Requires Explicit Confirmation)
DISM ResetBase, disable Hibernate, CompactOS, old driver removal, WSL optimization, Docker full prune.

## Analysis Targets

| Category | Locations |
|----------|-----------|
| System | User Temp, Windows Temp, Recycle Bin, Thumbnail Cache, Delivery Optimization, Windows Update Cache |
| System | Crash Dumps, Windows Error Reports, CBS Logs, DISM Logs, DirectX Shader Cache |
| System | Font Cache, Defender Cache, Store Cache, Windows.old, WinSxS, Prefetch |
| System | Restore Points, Driver Store, SoftwareDistribution |
| Browser | Chrome, Edge, Firefox caches |
| Development | npm, pnpm, yarn, NuGet, .NET, VS, VS Code, JetBrains, Android Studio |

## Health Check Diagnostics

- Administrator status
- PowerShell & Windows version
- Free disk space
- Disk health (SMART)
- TRIM status
- Windows Update
- Pending reboot detection
- DISM component health
- SFC status
- Restore Points & BitLocker
- Defender, Page file, Hibernate
- Event log warnings
- System uptime
- WSL, Docker, Virtualization

## Configuration

Edit `Config\settings.json`:

```json
{
  "Logging": {
    "Enabled": true,
    "RetentionDays": 30
  },
  "UI": {
    "EnableColorOutput": true,
    "EnableUnicode": true,
    "EnableProgressBars": true
  },
  "Cleanup": {
    "ConfirmBeforeCleanup": true,
    "CreateRestorePoint": true
  },
  "Exclusions": {
    "Folders": [],
    "Drives": []
  }
}
```

## Project Architecture

```
Windows-Deep-Cleaner/
├── Windows-Deep-Cleaner.ps1    # Main entry point and menu flow
├── build.ps1                   # Build/validation/packaging script
├── README.md                   # Documentation
├── LICENSE                     # MIT License
├── Config/
│   └── settings.json           # User configuration
├── Modules/
│   ├── Core.psm1              # Constants, version, environment detection
│   ├── Logger.psm1            # Structured logging with rotation
│   ├── UI.psm1                # Console UI (colors, tables, progress, menus)
│   ├── Admin.psm1             # Privilege detection and elevation
│   ├── Utils.psm1             # Formatting, path resolution, size helpers
│   ├── Analysis.psm1          # Read-only system analysis engine
│   ├── SafeCleanup.psm1       # Low-risk temporary file cleanup
│   ├── DevelopmentCleanup.psm1 # Dev tool cache detection and cleanup
│   ├── AdvancedCleanup.psm1   # DISM, WinSxS, system-level cleanup
│   ├── ExpertCleanup.psm1     # High-risk operations (explicit confirm)
│   ├── HealthCheck.psm1       # 20-point system diagnostics
│   └── Reporting.psm1         # Reports and summaries
└── Logs/                       # Generated log files and reports
```

## Building

```powershell
# Validate all files
.\build.ps1

# Build and create distribution ZIP
.\build.ps1 -Package
```

## Logging

All operations are logged to `Logs\WDC_YYYYMMDD-HHmmss.log` with timestamps. Report files are saved in both TXT and JSON formats. Logs are automatically rotated based on the configured retention period.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Execution policy error | `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| "Not running as administrator" | Run PowerShell as Administrator |
| Module not loading | Ensure Modules directory is present next to the script |
| DISM operations fail | Check Windows features or run `sfc /scannow` |
| Browser caches not detected | Ensure browsers have been run at least once |
| Some paths not found | Normal - not all paths exist on every system |

## FAQ

**Q: Is this safe to use?**  
A: Yes. The tool follows an analyze-first approach. It never deletes without user confirmation. Safe Cleanup only removes temporary files. Higher tiers warn about risks.

**Q: Does it require administrator privileges?**  
A: Recommended but not required. Without admin rights, DISM, SFC, event log, and some system-level operations will be unavailable.

**Q: Can it recover deleted files?**  
A: No. Use the Recycle Bin for recovery. Some operations like DISM ResetBase are irreversible.

**Q: Will it delete my documents?**  
A: No. The tool explicitly excludes user document folders. Safe Cleanup targets only temporary and cache files.

**Q: How is this different from Windows Disk Cleanup?**  
A: Windows Deep Cleaner performs deeper analysis, covers more locations (including development tools, Docker, WSL), provides a health check, and offers modular tiered cleanup.

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

This project is licensed under the MIT License - see [LICENSE](LICENSE).

## Acknowledgments

- Inspired by Microsoft Sysinternals tools
- Built with PowerShell Best Practices
- Unicode console UI design
