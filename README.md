# WOREX TWEAKS

A PowerShell-based Windows utility with a dark interface and electric-blue accents.

WOREX TWEAKS is an independent project. It is not affiliated with or endorsed by Chris Titus Tech.

## Project files

- `worex.ps1` — initial WPF interface
- `modules/Worex.Core.psm1` — reusable PowerShell functions
- `config/apps.json` — categorized WinGet app catalog
- `config/tweaks.json` — tweak metadata and safety labels
- `docs/ROADMAP.md` — feature roadmap and implementation status

## Run

Open Windows PowerShell as Administrator, download/clone this repository, then run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\worex.ps1
```

Only run scripts you have reviewed. Some operations require administrator rights. Create a restore point before applying system-wide changes.

## Important

This is an early development build. It is not yet a feature-complete WinUtil replacement. See [the roadmap](docs/ROADMAP.md).
