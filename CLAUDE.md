# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**win-clean** — Professional PowerShell system analysis and cleanup utility for Windows 10/11. Analyze-first, confirm-before-cleanup philosophy. Repo: `github.com/julli047/win-clean`.

## Commands

- **Run interactively:** `.\win-clean.ps1` (PS 5.1+, Administrator recommended)
- **Install remotely:** `irm https://raw.githubusercontent.com/julli047/win-clean/main/install.ps1 | iex`
- **Build & validate:** `.\build.ps1`
- **Package release ZIP:** `.\build.ps1 -Package`
- **Run tests:** `Invoke-Pester -Path Tests -Output Detailed`
- **Tag release:** `git tag v1.0.0 && git push origin v1.0.0` (CI auto-creates GitHub Release)
- **Syntax check from Linux:** `pwsh -c "\$t=0;\$e=0;\$null=[System.Management.Automation.Language.Parser]::ParseFile('win-clean.ps1',[ref]\$t,[ref]\$e);\$e.Count"`

## Architecture

```
win-clean.ps1               — Main entry, menu loop, flow orchestration
win-clean.cmd               — PATH launcher wrapper
install.ps1                 — irm|iex installer (downloads from GitHub raw)
build.ps1                   — Build, validate, pack ZIP
Config/settings.json        — User configuration
Modules/
  Core.psm1                 — Constants, version, environment detection
  Logger.psm1               — Timestamped structured logging with rotation
  UI.psm1                   — Console UI: colors, tables, progress bars, menus
  Admin.psm1                — Admin privilege detection, elevation, feature checks
  Utils.psm1                — Size formatting, path resolution, directory scanning
  Analysis.psm1             — Read-only system analysis engine (20+ targets)
  SafeCleanup.psm1          — Low-risk temp/cache cleanup
  DevelopmentCleanup.psm1   — Dev tool detection and cache cleanup
  AdvancedCleanup.psm1      — DISM, WinSxS, Windows.old, driver store
  ExpertCleanup.psm1        — High-risk ops (DISM ResetBase, CompactOS, hibernate)
  HealthCheck.psm1          — 20-point system diagnostics
  Reporting.psm1            — Report generation, display, save (TXT/JSON)
Tests/
  Core.Tests.ps1, Utils.Tests.ps1, Logger.Tests.ps1, Analysis.Tests.ps1
.github/workflows/ci.yml    — CI: validate syntax + Pester tests + auto-release on v* tag
```

## CI/CD Pipeline

- **Push/PR to main:** validates PowerShell syntax, runs Pester tests, tests module loading
- **Tag push (v*):** runs validation, then creates GitHub Release with `win-clean-v*.zip` + SHA256

## Key Conventions

- `Verb-WDC*` naming with approved PowerShell verbs
- Comment-based help on all public functions
- Analysis is always read-only — cleanup requires separate explicit confirmation
- `#Requires -Version 5.1` and `Export-ModuleMember` on all modules
- Risk levels: Low (safe), Medium (caution), High (careful review), Expert (per-item confirm)
- Tests use Pester 5 (`Describe`/`It`/`Should` pattern)
- Release tagging: `vMAJOR.MINOR.PATCH` per SemVer
