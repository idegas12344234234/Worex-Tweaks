Set-StrictMode -Version Latest

$script:WorexBackupRoot = Join-Path $env:LOCALAPPDATA 'WorexTweaks\Backups'
New-Item -ItemType Directory -Path $script:WorexBackupRoot -Force | Out-Null

function Get-WorexRegistryValueSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name
    )
    $exists = $false
    $value = $null
    $kind = $null
    if (Test-Path -LiteralPath $Path) {
        try {
            $key = Get-Item -LiteralPath $Path -ErrorAction Stop
            $kind = $key.GetValueKind($Name).ToString()
            $value = Get-ItemPropertyValue -LiteralPath $Path -Name $Name -ErrorAction Stop
            $exists = $true
        } catch [System.Management.Automation.PSArgumentException] {
            $exists = $false
        } catch {
            if ($_.Exception.Message -notmatch 'cannot find|does not exist|not found') { throw }
        }
    }
    [pscustomobject]@{
        Path = $Path
        Name = $Name
        Exists = $exists
        Kind = $kind
        Value = $value
    }
}

function New-WorexBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][object[]]$RegistryValues,
        [string]$Description = ''
    )
    $safeName = ($Name -replace '[^a-zA-Z0-9_-]', '_')
    if ([string]::IsNullOrWhiteSpace($safeName)) { throw 'Backup name is required.' }
    $id = '{0}_{1}' -f (Get-Date -Format 'yyyyMMdd_HHmmss'), $safeName
    $file = Join-Path $script:WorexBackupRoot ($id + '.json')
    $snapshots = @()
    foreach ($entry in $RegistryValues) {
        if (-not $entry.Path -or -not $entry.Name) { throw 'Each registry item must include Path and Name.' }
        $snapshots += Get-WorexRegistryValueSnapshot -Path ([string]$entry.Path) -Name ([string]$entry.Name)
    }
    $document = [pscustomobject]@{
        Product = 'WOREX TWEAKS'
        SchemaVersion = 1
        BackupId = $id
        CreatedAt = (Get-Date).ToString('o')
        Description = $Description
        RegistryValues = $snapshots
    }
    $document | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $file -Encoding UTF8
    [pscustomobject]@{ BackupId = $id; Path = $file; Count = $snapshots.Count; CreatedAt = $document.CreatedAt }
}

function Get-WorexBackups {
    [CmdletBinding()]
    param()
    Get-ChildItem -LiteralPath $script:WorexBackupRoot -Filter '*.json' -File |
        ForEach-Object {
            try {
                $data = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
                [pscustomobject]@{
                    BackupId = $data.BackupId
                    CreatedAt = $data.CreatedAt
                    Description = $data.Description
                    Count = @($data.RegistryValues).Count
                    Path = $_.FullName
                }
            } catch {
                Write-Warning "Skipping unreadable backup file: $($_.Name)"
            }
        } | Sort-Object CreatedAt -Descending
}

function Restore-WorexBackup {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Backup file not found: $Path" }
    $data = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($data.Product -ne 'WOREX TWEAKS' -or $data.SchemaVersion -ne 1) {
        throw 'Unsupported or invalid WOREX backup format.'
    }
    $restored = 0
    foreach ($entry in @($data.RegistryValues)) {
        if (-not $entry.Path -or -not $entry.Name) { throw 'Backup contains an invalid registry entry.' }
        if ($entry.Exists) {
            if (-not (Test-Path -LiteralPath $entry.Path)) {
                New-Item -Path $entry.Path -Force | Out-Null
            }
            if ($PSCmdlet.ShouldProcess("$($entry.Path)\$($entry.Name)", 'Restore registry value')) {
                New-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -PropertyType $entry.Kind -Value $entry.Value -Force | Out-Null
                $restored++
            }
        } else {
            if (Test-Path -LiteralPath $entry.Path) {
                if ($PSCmdlet.ShouldProcess("$($entry.Path)\$($entry.Name)", 'Remove value created after backup')) {
                    Remove-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -ErrorAction SilentlyContinue
                    $restored++
                }
            }
        }
    }
    [pscustomobject]@{ BackupId = $data.BackupId; Processed = $restored; Path = $Path }
}

function Export-WorexBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$BackupPath,
        [Parameter(Mandatory)][string]$DestinationPath
    )
    if (-not (Test-Path -LiteralPath $BackupPath -PathType Leaf)) { throw 'Backup source does not exist.' }
    Copy-Item -LiteralPath $BackupPath -Destination $DestinationPath -Force
    Get-Item -LiteralPath $DestinationPath
}

Export-ModuleMember -Function Get-WorexRegistryValueSnapshot,New-WorexBackup,Get-WorexBackups,Restore-WorexBackup,Export-WorexBackup
