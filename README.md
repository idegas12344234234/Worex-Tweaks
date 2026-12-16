# WOREX TWEAKS

An independent PowerShell/WPF Windows utility with a dark interface and electric-blue accents.

WOREX TWEAKS is not affiliated with or endorsed by Chris Titus Tech. It aims to provide comparable categories of Windows utility features through original code.

## Run

Open Windows PowerShell in the repository folder. For administrator-only functions, start PowerShell as Administrator.

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
Unblock-File .\worex.ps1
.\worex.ps1
```

## Repository layout
- `worex.ps1` — WPF user interface
- `modules/Worex.Core.psm1` — core actions
- `modules/Worex.Diagnostics.psm1` — system, hardware, network, service and AppX diagnostics
- `config/apps.json` — categorized WinGet app catalog
- `config/tweaks.json` — tweak metadata
- `docs/FEATURE-MATRIX.md` — current baseline, additions and remaining work

## Important
This is an active development build, not yet feature-complete parity with WinUtil. Some tabs are inventory/shortcut tools rather than full managers. Review scripts before running; create a restore point before system changes. Never disable security features just to chase benchmark claims.
