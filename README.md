# win-clean

> Professional Windows system analysis and cleanup utility. Production-ready, Sysinternals-quality tool for Windows 10 and Windows 11.

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-blue)](https://github.com/PowerShell/PowerShell)
[![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-brightgreen)](https://www.microsoft.com/windows)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![CI/CD](https://github.com/julli047/win-clean/actions/workflows/ci.yml/badge.svg)](https://github.com/julli047/win-clean/actions/workflows/ci.yml)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen)](CONTRIBUTING.md)

## Quick Install

```powershell
# One-liner install (run as Administrator for best results)
irm https://raw.githubusercontent.com/julli047/win-clean/main/install.ps1 | iex
```

Or shorter — add this PowerShell profile function:

```powershell
function win-clean { irm https://raw.githubusercontent.com/julli047/win-clean/main/install.ps1 | iex }
```

Then run: `win-clean`

## Overview

win-clean is a modular, professional-grade PowerShell utility for analyzing and cleaning Windows systems. It follows a strict **analyze-first, confirm-before-cleanup** philosophy — never modifying anything without explicit user consent.

### Key Features

- **Read-Only Analysis** — Scans 20+ system locations and provides detailed space reports
- **Multi-Level Cleanup** — Safe, Development, Advanced, and Expert cleanup tiers
- **Interactive Console UI** — Unicode box drawing, colored output, progress bars, formatted tables
- **Comprehensive Health Check** — 20 diagnostic checks including DISM, SFC, SMART, BitLocker
- **Custom Mode** — Select individual cleanup items
- **Largest Folders Scanner** — Find space-consuming directories
- **Detailed Logging** — Timestamped logs with rotation
- **Modular Architecture** — 12 focused modules following PowerShell best practices
- **CI/CD** — Automated testing and release builds via GitHub Actions

## Requirements

| Requirement | Minimum |
|------------|---------|
| OS | Windows 10 (Build 10240+) or Windows 11 |
| PowerShell | 5.1 or later (PowerShell 7+ recommended) |
| Permissions | Administrator (recommended for full functionality) |
| Execution Policy | `RemoteSigned` or `Bypass` |

## Install Options

### One-liner (recommended)

```powershell
irm https://raw.githubusercontent.com/julli047/win-clean/main/install.ps1 | iex
```

Installs to `$env:USERPROFILE\win-clean` and adds it to PATH.

### Manual (via Git)

```powershell
git clone https://github.com/julli047/win-clean.git
cd win-clean
.\win-clean.ps1
```

### Direct Download

Download the latest `win-clean-v*.zip` from [Releases](https://github.com/julli047/win-clean/releases).

## Quick Start

```powershell
# Set execution policy (if needed)
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

# Run the tool
.\win-clean.ps1

# Or run as Administrator (recommended)
Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoExit -File `"$(Get-Location)\win-clean.ps1`""
```

### First Run

1. Select **1. Analyze Computer** for a complete system scan
2. Review the analysis results and estimated recovery
3. Select **2. Safe Cleanup** to start with low-risk items
4. Progress through Advanced/Expert cleanup as needed

## Main Menu

```
═══════════════════════════════════════════════════════
║ win-clean                                           ║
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
  "Logging": { "Enabled": true, "RetentionDays": 30 },
  "UI": { "EnableColorOutput": true, "EnableUnicode": true, "EnableProgressBars": true },
  "Cleanup": { "ConfirmBeforeCleanup": true, "CreateRestorePoint": true },
  "Exclusions": { "Folders": [], "Drives": [] }
}
```

## Project Architecture

```
win-clean/
├── win-clean.ps1               # Main entry point and menu flow
├── win-clean.cmd               # PATH launcher wrapper
├── install.ps1                 # irm|iex installer
├── build.ps1                   # Build/validation/packaging script
├── CHANGELOG.md                # Version history
├── CONTRIBUTING.md             # Contribution guidelines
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
├── Tests/
│   ├── Core.Tests.ps1         # Core module tests
│   ├── Utils.Tests.ps1        # Utility function tests
│   ├── Logger.Tests.ps1       # Logger tests
│   └── Analysis.Tests.ps1     # Analysis engine tests
├── .github/workflows/
│   └── ci.yml                 # CI/CD pipeline (validate + release)
└── Logs/                       # Generated log files and reports
```

## Building

```powershell
# Validate all files
.\build.ps1

# Create distribution ZIP
.\build.ps1 -Package
```

## Running Tests

Tests use [Pester](https://github.com/pester/Pester) 5:

```powershell
# Install Pester if needed
Install-Module -Name Pester -Force -SkipPublisherCheck -Scope CurrentUser

# Run all tests
Invoke-Pester -Path Tests -Output Detailed
```

## Logging

All operations are logged to `Logs\WDC_YYYYMMDD-HHmmss.log` with timestamps. Report files are saved in both TXT and JSON formats. Logs are automatically rotated based on the configured retention period.

## Versioning

This project uses [Semantic Versioning](https://semver.org/). Release tags:
- `v1.0.0`, `v1.1.0`, etc.

To create a release:
```bash
git tag v1.0.0
git push origin v1.0.0
```

GitHub Actions automatically builds and uploads the release artifact.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Execution policy error | `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| "Not running as administrator" | Run PowerShell as Administrator |
| Module not loading | Ensure Modules directory is present next to the script |
| DISM operations fail | Check Windows features or run `sfc /scannow` |
| Some paths not found | Normal — not all paths exist on every system |

## FAQ

**Q: Is this safe to use?**  
A: Yes. Analyze-first approach. Never deletes without confirmation. Safe Cleanup only removes temp files.

**Q: Does it require admin?**  
A: Recommended but not required. Some features (DISM, SFC, event logs) need elevation.

**Q: Will it delete my documents?**  
A: No. The tool explicitly excludes user document folders.

**Q: How is this different from Windows Disk Cleanup?**  
A: Deeper analysis, more locations (dev tools, Docker, WSL), health checks, modular tiered cleanup.

## License

MIT — see [LICENSE](LICENSE).

## Acknowledgments

- Inspired by Microsoft Sysinternals tools
- Built with PowerShell Best Practices
