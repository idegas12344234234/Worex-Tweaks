# WOREX Diagnostics module
# Read-only inventory and explicitly invoked maintenance helpers.
Set-StrictMode -Version Latest
function Test-WorexWinget {
    $cmd = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { return [pscustomobject]@{Available=$false;Version=$null;Source='Not found'} }
    $version = (& winget.exe --version 2>$null | Select-Object -First 1)
    [pscustomobject]@{Available=$true;Version=[string]$version;Source=$cmd.Source}
}
function Get-WorexHardwareInventory {
    $cpu = Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed
    $gpu = Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,AdapterRAM,VideoModeDescription
    $memory = Get-CimInstance Win32_PhysicalMemory | Select-Object Manufacturer,Capacity,Speed
    $disk = Get-CimInstance Win32_DiskDrive | Select-Object Model,MediaType,Size,Status
    $nic = Get-NetAdapter -ErrorAction SilentlyContinue | Select-Object Name,InterfaceDescription,Status,LinkSpeed
    [pscustomobject]@{CPU=@($cpu);GPU=@($gpu);Memory=@($memory);Disks=@($disk);NetworkAdapters=@($nic)}
}
function Get-WorexServiceInventory {
    param([string]$Search = '')
    Get-Service | Where-Object { [string]::IsNullOrWhiteSpace($Search) -or $_.Name -like "*$Search*" -or $_.DisplayName -like "*$Search*" } | Sort-Object DisplayName | Select-Object DisplayName,Name,Status,StartType
}
function Get-WorexAppxInventory {
    param([string]$Search = '')
    Get-AppxPackage | Where-Object { [string]::IsNullOrWhiteSpace($Search) -or $_.Name -like "*$Search*" -or $_.PackageFullName -like "*$Search*" } | Sort-Object Name | Select-Object Name,Version,Publisher,PackageFamilyName,PackageFullName
}
function Get-WorexNetworkDiagnostics {
    $ip = Get-NetIPConfiguration -ErrorAction SilentlyContinue
    $dns = Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue
    $routes = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue
    [pscustomobject]@{
        Adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Select-Object Name,Status,LinkSpeed,MacAddress)
        IPConfiguration = @($ip | Select-Object InterfaceAlias,IPv4Address,IPv4DefaultGateway)
        DNS = @($dns | Select-Object InterfaceAlias,ServerAddresses)
        DefaultRoutes = @($routes | Select-Object InterfaceAlias,NextHop,RouteMetric)
    }
}
function Invoke-WorexPingTest {
    param([string]$Target = '1.1.1.1',[ValidateRange(1,20)][int]$Count = 4)
    if ($Target -notmatch '^[a-zA-Z0-9.:-]+$') { throw 'Invalid ping target.' }
    Test-Connection -ComputerName $Target -Count $Count -ErrorAction SilentlyContinue | Select-Object Address,Status,Latency,BufferSize
}
function New-WorexRestorePoint {
    param([string]$Description = 'WOREX TWEAKS restore point')
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Pokreni WOREX kao Administrator da bi napravio restore point.' }
    Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS'
}
function Get-WorexTempCleanupPreview {
    $paths = @($env:TEMP, (Join-Path $env:WINDIR 'Temp')) | Where-Object { Test-Path $_ }
    foreach ($path in $paths) {
        $files = @(Get-ChildItem -LiteralPath $path -Force -File -Recurse -ErrorAction SilentlyContinue)
        [pscustomobject]@{Path=$path;FileCount=$files.Count;SizeMB=[math]::Round((($files | Measure-Object Length -Sum).Sum / 1MB),2)}
    }
}
function Invoke-WorexTempCleanup {
    [CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
    param()
    $paths = @($env:TEMP, (Join-Path $env:WINDIR 'Temp')) | Where-Object { Test-Path $_ }
    foreach ($path in $paths) {
        Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($PSCmdlet.ShouldProcess($_.FullName,'Remove temporary item')) { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}
function Open-WorexMicrosoftWindowsDownload { Start-Process 'https://www.microsoft.com/software-download/windows11' }
Export-ModuleMember -Function Test-WorexWinget,Get-WorexHardwareInventory,Get-WorexServiceInventory,Get-WorexAppxInventory,Get-WorexNetworkDiagnostics,Invoke-WorexPingTest,New-WorexRestorePoint,Get-WorexTempCleanupPreview,Invoke-WorexTempCleanup,Open-WorexMicrosoftWindowsDownload
