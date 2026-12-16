# WOREX Backup module

PowerShell 5.1-compatible backup primitives for WOREX TWEAKS.

## Import
```powershell
Import-Module .\modules\Worex.Backup.psm1 -Force
```

## Create a backup
Pass only the registry values a specific WOREX action is about to change:
```powershell
$backup = New-WorexBackup -Name 'GameMode' -Description 'Before changing Game Mode' -RegistryValues @(
    @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled' }
)
$backup
```

## List and restore
```powershell
Get-WorexBackups
Restore-WorexBackup -Path $backup.Path -WhatIf
Restore-WorexBackup -Path $backup.Path
```

Restore supports PowerShell ShouldProcess. Review the backup and use -WhatIf first. A backup can restore values to their original state or remove values that did not exist when the snapshot was created.

## Scope and limitations
- Stores registry-value snapshots as JSON under %LOCALAPPDATA%\WorexTweaks\Backups.
- Does not create a full system image or replace Windows System Restore.
- Does not automatically back up arbitrary files, drivers, services, or installed applications.
- Callers must snapshot every affected value before applying a tweak.
- Test on a disposable Windows VM before relying on backups for important systems.
