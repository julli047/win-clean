# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Windows Deep Cleaner** — A professional PowerShell system analysis and cleanup utility for Windows 10/11, comparable in quality to Sysinternals tools. Follows an analyze-first, confirm-before-cleanup philosophy.

## Commands

- **Run interactively:** `.\Windows-Deep-Cleaner.ps1` (requires PowerShell 5.1+, ideally as Administrator)
- **Build & validate:** `.\build.ps1` — merges modules, validates syntax, tests loading
- **Package for distribution:** `.\build.ps1 -Package` — creates a ZIP distribution
- **Syntax validation only:** `.\build.ps1 -SkipValidation` — skips module loading test
- **Run from Linux (dev only):** `pwsh -File Windows-Deep-Cleaner.ps1`

## Architecture

```
Windows-Deep-Cleaner.ps1   — Main entry point, menu loop, flow orchestration
Config/settings.json        — User configuration (logging, UI, exclusions)
Modules/
  Core.psm1                 — Constants, version info, environment detection
  Logger.psm1               — Timestamped structured logging with rotation
  UI.psm1                   — Console UI: colors, tables, progress bars, menus, confirm prompts
  Admin.psm1                — Admin privilege detection, elevation, feature checks
  Utils.psm1                — Size formatting, path resolution, directory scanning
  Analysis.psm1             — Read-only system analysis engine (20+ targets)
  SafeCleanup.psm1          — Low-risk temp/cache cleanup
  DevelopmentCleanup.psm1   — Dev tool detection and cache cleanup (npm, VS, Docker, etc.)
  AdvancedCleanup.psm1      — DISM, WinSxS, Windows.old, driver store cleanup
  ExpertCleanup.psm1        — High-risk operations (DISM ResetBase, CompactOS, hibernate)
  HealthCheck.psm1          — 20-point system diagnostics (SMART, DISM, Defender, etc.)
  Reporting.psm1            — Report generation, console display, file save (TXT/JSON)
```

## Key Conventions

- All functions use the `Verb-WDC*` naming convention with approved PowerShell verbs
- Comment-based help (`<# .SYNOPSIS #>`) on all public functions
- Analysis is always read-only — cleanup operations require separate explicit confirmation
- Modules use `#Requires -Version 5.1` and `Export-ModuleMember`
- Logging via `Write-WDCLog` with levels: DEBUG, INFO, WARN, ERROR
- Risk levels: Low (safe), Medium (caution), High (careful review needed)
- Expert operations require explicit per-item user confirmation
