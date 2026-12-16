# WOREX TWEAKS architecture

## Goal
Build an independently implemented Windows administration utility with functional coverage comparable to the public feature areas of Chris Titus Tech WinUtil. This is a scope target, not a claim of feature parity today. WOREX is not affiliated with Chris Titus Tech and does not reuse WinUtil source code, branding, or assets.

## Runtime
- Windows PowerShell 5.1 is the compatibility baseline.
- WPF is the desktop shell.
- The UI is a thin presentation layer; system actions belong in modules.
- Catalogs and presets are JSON data, not hard-coded UI controls.
- No telemetry or remote command execution by default.

## Module boundaries

| Module | Responsibility |
|---|---|
| Worex.Core | OS detection, admin checks, logging, shared validation |
| Worex.Install | WinGet catalog, install/remove/upgrade, source diagnostics |
| Worex.Tweaks | Tweak metadata, current-state detection, apply/undo |
| Worex.Services | Service inventory and guarded service configuration |
| Worex.Appx | AppX inventory, package classification, guarded removal/reinstall |
| Worex.Updates | Windows Update status, supported policy changes, restore defaults |
| Worex.Network | Network diagnostics and reversible network configuration |
| Worex.Gaming | Game Mode, capture settings, power and per-game profiles |
| Worex.Privacy | Privacy settings with explicit opt-in and undo |
| Worex.Maintenance | Restore points, SFC, DISM, cleanup and troubleshooting |
| Worex.Hardware | CPU/GPU/RAM/storage/network/driver inventory |
| Worex.Backup | Registry/configuration snapshots, import/export, restore |
| Worex.ISO | Official ISO workflow and image preparation orchestration |

## Action contract
Every action definition must declare:
- stable ID and display name
- category and description
- risk: Low, Medium, High
- scope: CurrentUser or Machine
- administrator requirement
- reboot requirement
- detection logic
- apply and undo implementation, or an explicit statement that undo is unavailable
- backup strategy and validation

The UI must show these properties before the user applies a change. High-risk actions require a separate confirmation. Batch actions must show a review summary before execution.

## Release gates
1. Parse and import checks on Windows PowerShell 5.1.
2. Unit tests for catalog validation, backup serialization and action selection.
3. Windows 11 VM test for each system-changing action.
4. Verify undo on the same VM.
5. Versioned release notes and SHA256 checksum.
6. Mark a feature complete only after tests pass.

## Current implementation state
The current app is a working prototype with a WPF shell, app catalog, initial reversible user-level registry tweaks, read-only Services and AppX inventory, update shortcuts, Winget checks, diagnostics and hardware inventory. Several UI actions are still prototype-level and have not yet passed a Windows VM test matrix. Do not treat roadmap items as implemented.
