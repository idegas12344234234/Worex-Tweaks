# WOREX TWEAKS roadmap

WOREX TWEAKS is an independent PowerShell/Windows utility aiming for broad feature parity with the public capabilities of Chris Titus Tech WinUtil. The product roadmap follows WinUtil's scope: Install, Tweaks, Config & Fixes, Updates, Automation/Presets and Windows 11 Creator. No separate FPS, gaming-monitor or unrelated utility features are planned. It is not affiliated with Chris Titus Tech, and it will use independently written code, UI, wording and configuration.

## Product scope

### 1. Install / App Manager
- [x] Initial WinGet install buttons and categorized application catalog data
- [ ] Search, category filters, multi-select and app details
- [ ] Install, uninstall, upgrade selected and upgrade all
- [ ] Detect installed apps and show installed status
- [ ] WinGet source repair and diagnostics
- [ ] Optional Chocolatey provider, clearly identified
- [ ] Export/import app selections

### 2. Tweaks
- [ ] Tweak Explorer with descriptions, risk levels, scope and reboot requirements
- [ ] Essential, Standard and Advanced presets
- [ ] Performance, privacy, UI, gaming, power, storage and device categories
- [ ] Apply selected tweaks in a controlled queue
- [ ] Undo selected tweaks using saved original registry/service/policy values
- [ ] Detect current state and show already-applied/reverted status
- [ ] Restore point and backup before applicable changes

### 3. Config / Tools / Fixes
- [ ] Network reset and network diagnostics
- [ ] Windows Update repair and WinGet repair
- [ ] SFC and DISM workflows with progress/output capture
- [ ] Legacy Windows panels: Control Panel, firewall, sound, mouse, programs, devices and system properties
- [ ] Startup and installed-app management shortcuts
- [ ] Environment/system report export with privacy review
- [ ] Troubleshooting logs and copy/export support

### 4. Windows Updates
- [ ] View update status and available update controls
- [ ] Recommended, Windows Default and paused/disabled modes where supported
- [ ] Explain policy scope, Windows edition limitations and security tradeoffs
- [ ] Restore Windows Update defaults
- [ ] Never silently disable updates

### 5. Automation / Presets
- [ ] Minimal, Standard and Advanced presets
- [ ] Import/export JSON configuration
- [ ] Command-line parameters and unattended mode
- [ ] Repeatable setup profiles and action queue
- [ ] Validate configuration before applying it

### 6. Windows 11 ISO Creator
- [ ] Official Microsoft ISO acquisition / user-supplied ISO workflow
- [ ] Verify source and image integrity
- [ ] Optional component/app removal and unattended setup choices
- [ ] Driver injection and output ISO/USB workflow
- [ ] Clearly explain unsupported hardware bypasses and security implications
- [ ] Never distribute modified Microsoft images from WOREX servers

### 7. Windows configuration and legacy panels
- [ ] Legacy Windows panels: Control Panel, firewall, sound, mouse, programs, devices and system properties
- [ ] Windows features: .NET Framework, Hyper-V, Sandbox, WSL, NFS and legacy media components
- [ ] PowerShell profile install/remove options where supported
- [ ] Remote access / OpenSSH configuration with explicit security warnings
- [ ] Windows preferences and service controls with reversible state tracking

### 8. ApplicationX / Windows components
- [ ] Optional Windows AppX package inventory
- [ ] Selective removal with clear package descriptions
- [ ] Restore/reinstall where Windows supports it
- [ ] Protect dependencies and core Windows components

### 9. Reliability / release engineering
- [x] Initial WPF shell and system overview
- [x] Initial PowerShell core module and catalog data
- [x] Initial Gaming, Network and Privacy navigation/tools
- [ ] Modular UI and data-driven action definitions
- [ ] PowerShell 5.1 compatibility and UTF-8 validation
- [ ] Automated syntax, Pester and Windows VM tests
- [ ] Windows 11 compatibility matrix and limited Windows 10 checks where feasible
- [ ] Signed, versioned releases, checksums and rollback notes
- [ ] No telemetry or data collection by default

## Safety rules

1. No hidden or forced changes. Every system change must be visible and documented.
2. Prefer reversible changes and save original values before modifying settings.
3. Clearly label administrator-only actions, risk, scope and reboot requirements.
4. Never silently disable Defender, firewall, security protections or Windows Update.
5. Do not promise FPS, ping or latency improvements without measurement.
6. Test on supported Windows builds before marking a feature complete.
7. Do not copy WinUtil source code, branding, assets or proprietary presentation; implement comparable functionality independently.

## Current status

The repository is an early prototype. The current UI has Dashboard, Install, Tweaks, Maintenance, About, plus initial Gaming, Network and Privacy tabs. The items above are the target scope, not claims that those features are already implemented.
