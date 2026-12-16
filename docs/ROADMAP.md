# WOREX TWEAKS roadmap

WOREX TWEAKS is an independent PowerShell Windows utility. It is not affiliated with Chris Titus Tech.

## Target modules

- [x] Initial WPF shell and system overview
- [x] Categorized WinGet application catalog foundation
- [x] Core PowerShell module for system information, package operations, selected tweaks and repair commands
- [ ] Dynamic Install UI: search, category filters, multi-select, install/uninstall/upgrade
- [ ] Tweaks UI: categories, descriptions, risk labels, presets and revert support
- [ ] Config: repair, troubleshooting, system tools and network reset workflows
- [ ] Updates: Windows Update configuration and restore-to-default
- [ ] Automation: import/export JSON presets and unattended execution
- [ ] Win11 Creator: ISO acquisition and customization workflow
- [ ] Hardware pages: NVIDIA/AMD information and safe vendor settings
- [ ] Gaming pages: FiveM and Fortnite profiles, with documented changes and undo
- [ ] Automated tests, Windows 10/11 compatibility checks and signed release process

## Safety rules

1. No hidden or forced changes. Every system change must be visible and documented.
2. Prefer reversible changes and save original values before modifying settings.
3. Clearly label administrator-only actions and changes requiring a reboot.
4. Never disable security protections or Windows Update silently.
5. Test on supported Windows builds before marking a feature complete.

## Current status

The repository contains an early foundation, not a feature-complete WinUtil replacement. The roadmap is updated as features are implemented and tested.
