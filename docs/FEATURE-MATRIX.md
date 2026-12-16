# WOREX TWEAKS — Feature plan and implementation status

WOREX is an independent project. It is not affiliated with Chris Titus Tech and does not copy WinUtil source code. The goal is comparable breadth with original implementation and WOREX branding.

## Current baseline
- WPF desktop interface, dark/electric-blue theme, activity log and system overview.
- WinGet app installer with category/search UI, multi-select install, upgrade all and installed-app shortcut.
- Tweak Explorer with risk labels, state inspection, registry backup and undo for supported registry values.
- Basic gaming toggles: Game Mode, Game DVR, power plan and DNS flush.
- Maintenance entry points: restore point, SFC, DISM, Windows Update and installed-app settings.
- Read-only inventory for Windows services and AppX packages.
- Network tools, hardware overview, Windows Update/WinGet update check, backup import/export/restore.

## Added in this build
- Expanded app catalog: browsers, communication, gaming launchers, utilities, development, media/design and hardware diagnostics.
- Reusable diagnostics module for Winget availability, CPU/GPU/RAM/disk/network inventory, services, AppX inventory, network configuration and ping checks.
- Restore point helper with administrator check.
- Temporary-file cleanup preview and confirmation-aware cleanup command (supports -WhatIf).
- Official Microsoft Windows 11 download page shortcut.

## Remaining work before feature-complete parity
- Full preset engine (Default / Laptop / Desktop / Gaming / Minimal) with per-item preview and restore.
- More tested, reversible Windows policies and services controls; no blanket service-disabling scripts.
- Dedicated debloat workflow with package dependency checks, per-user vs provisioned package distinction and reinstall guidance.
- Full Windows Update control panel that preserves security updates and explains pause/deferral policy.
- Driver update discovery and vendor links; no silent third-party driver installation.
- Advanced network profiles with before/after export, adapter selection and reset-to-default.
- GPU vendor-specific guidance and detection (NVIDIA / AMD / Intel), not unsupported registry FPS-boost recipes.
- Game-specific profiles for FiveM and Fortnite, each with a read-only audit before changes.
- Windows ISO workflow using official Microsoft sources, integrity checks where available and clear download status.
- Scheduled task inventory and safe controls, startup manager, process manager, restore-point status, event-log diagnostics.
- Automated tests on Windows 10/11, PowerShell 5.1 and PowerShell 7; signed release and checksum.

## Safety model
- Security protections (Defender, firewall, SmartScreen, UAC) and Windows security updates are never silently disabled.
- Every system-changing action must show scope, risk, admin requirement and restart requirement.
- Prefer reversible settings and export previous values before changing them.
- Destructive cleanup must show a preview and require confirmation.
- Do not claim guaranteed FPS, latency or boot-time gains.
