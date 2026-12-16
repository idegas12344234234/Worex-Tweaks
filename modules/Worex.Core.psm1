Set-StrictMode -Version Latest

$script:WorexRoot = Split-Path -Parent $PSScriptRoot
$script:WorexData = Join-Path $env:LOCALAPPDATA 'WorexTweaks'
$script:BackupDir = Join-Path $script:WorexData 'Backups'
New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null

function Test-WorexAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-WorexSystemInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpus = @(Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name)
    [pscustomobject]@{
        ComputerName = $env:COMPUTERNAME
        Windows = $os.Caption
        Version = $os.Version
        Build = $os.BuildNumber
        CPU = $cpu.Name
        GPU = ($gpus -join '; ')
        TotalRamGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        FreeRamGB = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
        IsAdmin = Test-WorexAdmin
        PowerShell = $PSVersionTable.PSVersion.ToString()
    }
}

function Get-WorexAppCatalog {
    $path = Join-Path $script:WorexRoot 'config/apps.json'
    if (-not (Test-Path $path)) { throw "App catalog not found: $path" }
    return Get-Content -Path $path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-WorexTweakCatalog {
    $path = Join-Path $script:WorexRoot 'config/tweaks.json'
    if (-not (Test-Path $path)) { throw "Tweak catalog not found: $path" }
    return Get-Content -Path $path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Install-WorexPackage {
    param([Parameter(Mandatory)][string]$Id)
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget is not installed. Update App Installer from Microsoft Store.'
    }
    & winget install --id $Id --exact --source winget --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { throw "winget install failed for $Id (exit $LASTEXITCODE)." }
}

function Update-WorexPackages {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw 'winget is not installed.' }
    & winget upgrade --all --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { throw "winget upgrade returned exit code $LASTEXITCODE." }
}

function Get-WorexInstalledPackages {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw 'winget is not installed.' }
    & winget list
}

function Save-WorexRegistryKey {
    param([Parameter(Mandatory)][string]$RegistryPath,[Parameter(Mandatory)][string]$BackupName)
    $safeName = ($BackupName -replace '[^a-zA-Z0-9_-]','_')
    $file = Join-Path $script:BackupDir "$safeName.reg"
    $nativePath = $RegistryPath -replace '^HKCU:','HKEY_CURRENT_USER' -replace '^HKLM:','HKEY_LOCAL_MACHINE'
    & reg.exe export $nativePath $file /y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Could not back up registry key $RegistryPath." }
    return $file
}

function Set-GameMode {
    param([bool]$Enabled)
    $key = 'HKCU:\Software\Microsoft\GameBar'
    if (-not (Test-Path $key)) { New-Item -Path $key -Force | Out-Null }
    Set-ItemProperty -Path $key -Name AutoGameModeEnabled -Type DWord -Value ([int]$Enabled)
    Set-ItemProperty -Path $key -Name AllowAutoGameMode -Type DWord -Value ([int]$Enabled)
}

function Set-GameDvr {
    param([bool]$Enabled)
    $value = [int]$Enabled
    $a = 'HKCU:\System\GameConfigStore'
    $b = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
    New-Item -Path $a -Force | Out-Null
    New-Item -Path $b -Force | Out-Null
    Set-ItemProperty -Path $a -Name GameDVR_Enabled -Type DWord -Value $value
    Set-ItemProperty -Path $b -Name AppCaptureEnabled -Type DWord -Value $value
}

function Set-PowerPlan {
    param([ValidateSet('Balanced','HighPerformance','Previous')][string]$Plan)
    switch ($Plan) {
        'Balanced' { $guid = 'SCHEME_BALANCED' }
        'HighPerformance' { $guid = 'SCHEME_MIN' }
        'Previous' { throw 'Previous plan is not stored yet; choose a named plan.' }
    }
    & powercfg.exe /setactive $guid
    if ($LASTEXITCODE -ne 0) { throw "Could not activate power plan $Plan." }
}

function Clear-DnsCache {
    Clear-DnsClientCache
}

function Set-Transparency {
    param([bool]$Enabled)
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    New-Item -Path $key -Force | Out-Null
    Set-ItemProperty -Path $key -Name EnableTransparency -Type DWord -Value ([int]$Enabled)
}

function Set-MouseAcceleration {
    param([bool]$Enabled)
    $key = 'HKCU:\Control Panel\Mouse'
    Set-ItemProperty -Path $key -Name MouseSpeed -Value ([string]([int]$Enabled * 2))
    Set-ItemProperty -Path $key -Name MouseThreshold1 -Value ([string]([int]$Enabled * 6))
    Set-ItemProperty -Path $key -Name MouseThreshold2 -Value ([string]([int]$Enabled * 10))
}

function Invoke-WorexSfc {
    if (-not (Test-WorexAdmin)) { throw 'Run WOREX TWEAKS as Administrator.' }
    & sfc.exe /scannow
    if ($LASTEXITCODE -ne 0) { throw "SFC returned exit code $LASTEXITCODE." }
}

function Invoke-WorexDismRepair {
    if (-not (Test-WorexAdmin)) { throw 'Run WOREX TWEAKS as Administrator.' }
    & dism.exe /Online /Cleanup-Image /RestoreHealth
    if ($LASTEXITCODE -ne 0) { throw "DISM returned exit code $LASTEXITCODE." }
}

function Open-WorexWindowsUpdate {
    Start-Process 'ms-settings:windowsupdate'
}

function Export-WorexConfiguration {
    param([Parameter(Mandatory)][string]$Path,[hashtable]$Settings = @{})
    $payload = [pscustomobject]@{
        Product = 'WOREX TWEAKS'
        SchemaVersion = 1
        ExportedAt = (Get-Date).ToString('o')
        Settings = $Settings
    }
    $payload | ConvertTo-Json -Depth 10 | Set-Content -Path $Path -Encoding UTF8
}

Export-ModuleMember -Function Test-WorexAdmin,Get-WorexSystemInfo,Get-WorexAppCatalog,Get-WorexTweakCatalog,Install-WorexPackage,Update-WorexPackages,Get-WorexInstalledPackages,Save-WorexRegistryKey,Set-GameMode,Set-GameDvr,Set-PowerPlan,Clear-DnsCache,Set-Transparency,Set-MouseAcceleration,Invoke-WorexSfc,Invoke-WorexDismRepair,Open-WorexWindowsUpdate,Export-WorexConfiguration
