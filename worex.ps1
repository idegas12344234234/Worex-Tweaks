# WOREX TWEAKS
# PowerShell + WPF utility. Run with: powershell -ExecutionPolicy Bypass -File .\worex.ps1
# Some actions require Administrator privileges. Review each action before running.

$ErrorActionPreference = 'Stop'

if (-not $IsWindows -and $PSVersionTable.PSVersion.Major -ge 6) {
    throw 'WOREX TWEAKS currently supports Windows only.'
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$script:LogDir = Join-Path $env:LOCALAPPDATA 'WorexTweaks'
$script:LogFile = Join-Path $script:LogDir 'worex.log'
New-Item -ItemType Directory -Path $script:LogDir -Force | Out-Null

function Write-Log {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -Path $script:LogFile -Value $line -Encoding UTF8
    if ($script:LogBox) {
        $script:LogBox.AppendText($line + [Environment]::NewLine)
        $script:LogBox.ScrollToEnd()
    }
}

function Test-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-LoggedAction {
    param([string]$Name, [scriptblock]$Action)
    try {
        Write-Log "START: $Name"
        & $Action
        Write-Log "SUCCESS: $Name"
        [System.Windows.MessageBox]::Show("$Name je završen.", 'WOREX TWEAKS', 'OK', 'Information') | Out-Null
    } catch {
        Write-Log "ERROR: $Name - $($_.Exception.Message)"
        [System.Windows.MessageBox]::Show("Greška: $($_.Exception.Message)", 'WOREX TWEAKS', 'OK', 'Error') | Out-Null
    }
}

function Refresh-SystemInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpu = Get-CimInstance Win32_VideoController | Select-Object -First 1
    $ram = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $free = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $script:InfoText.Text = @"
PC: $env:COMPUTERNAME
Windows: $($os.Caption) ($($os.Version))
CPU: $($cpu.Name)
GPU: $($gpu.Name)
RAM: $ram GB total / $free GB free
Administrator: $(Test-Admin)
PowerShell: $($PSVersionTable.PSVersion)
"@
}

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="WOREX TWEAKS" Height="720" Width="1080" MinHeight="620" MinWidth="900"
        WindowStartupLocation="CenterScreen" Background="#080B12" Foreground="#EAF2FF">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#087CFF"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Padding" Value="14,9"/>
      <Setter Property="Margin" Value="5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
    </Style>
    <Style TargetType="TabItem">
      <Setter Property="Foreground" Value="#DDEBFF"/>
      <Setter Property="Background" Value="#111827"/>
      <Setter Property="Padding" Value="18,10"/>
      <Setter Property="Margin" Value="3"/>
    </Style>
    <Style TargetType="TextBlock">
      <Setter Property="Foreground" Value="#EAF2FF"/>
    </Style>
  </Window.Resources>
  <Grid Margin="18">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="150"/></Grid.RowDefinitions>
    <Border Grid.Row="0" Background="#101827" CornerRadius="12" Padding="18" Margin="0,0,0,14">
      <DockPanel>
        <StackPanel>
          <TextBlock Text="WOREX TWEAKS" FontSize="27" FontWeight="Bold" Foreground="#168BFF"/>
          <TextBlock Text="Windows utility • Gaming • Maintenance" Foreground="#8FA9C9" FontSize="12"/>
        </StackPanel>
        <TextBlock DockPanel.Dock="Right" Text="POWERED BY WOREX" Foreground="#6483A8" VerticalAlignment="Center"/>
      </DockPanel>
    </Border>
    <TabControl Grid.Row="1" Background="#080B12" BorderBrush="#1D2B40">
      <TabItem Header="Dashboard">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="16">
            <TextBlock Text="System overview" FontSize="22" FontWeight="Bold" Margin="0,0,0,12"/>
            <TextBlock x:Name="InfoText" FontFamily="Consolas" FontSize="14" Background="#101827" Padding="16"/>
            <Button x:Name="RefreshInfo" Content="REFRESH SYSTEM INFO" HorizontalAlignment="Left" Margin="0,14,0,0"/>
          </StackPanel>
        </ScrollViewer>
      </TabItem>
      <TabItem Header="Install">
        <StackPanel Margin="16">
          <TextBlock Text="Quick install" FontSize="22" FontWeight="Bold" Margin="0,0,0,10"/>
          <TextBlock Text="Aplikacije se instaliraju preko Windows Package Manager-a (winget)." Foreground="#9CB2CF" Margin="0,0,0,12"/>
          <WrapPanel>
            <Button x:Name="InstallChrome" Content="INSTALL CHROME"/>
            <Button x:Name="InstallDiscord" Content="INSTALL DISCORD"/>
            <Button x:Name="InstallSteam" Content="INSTALL STEAM"/>
            <Button x:Name="Install7zip" Content="INSTALL 7-ZIP"/>
            <Button x:Name="InstallVlc" Content="INSTALL VLC"/>
          </WrapPanel>
          <TextBlock Text="Ako winget nije instaliran, ažuriraj App Installer kroz Microsoft Store." Foreground="#8FA9C9" Margin="5,14"/>
        </StackPanel>
      </TabItem>
      <TabItem Header="Tweaks">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="16">
            <TextBlock Text="Gaming &amp; Windows tweaks" FontSize="22" FontWeight="Bold" Margin="0,0,0,10"/>
            <TextBlock Text="Svaka opcija menja određeno Windows podešavanje. Napravi restore point pre izmena." Foreground="#9CB2CF" Margin="0,0,0,12"/>
            <WrapPanel>
              <Button x:Name="EnableGameMode" Content="ENABLE GAME MODE"/>
              <Button x:Name="DisableGameDvr" Content="DISABLE GAME DVR"/>
              <Button x:Name="FlushDns" Content="FLUSH DNS"/>
              <Button x:Name="HighPerformance" Content="HIGH PERFORMANCE PLAN"/>
              <Button x:Name="BalancedPlan" Content="BALANCED PLAN"/>
              <Button x:Name="RestoreGameDvr" Content="RESTORE GAME DVR DEFAULT"/>
            </WrapPanel>
          </StackPanel>
        </ScrollViewer>
      </TabItem>
      <TabItem Header="Maintenance">
        <StackPanel Margin="16">
          <TextBlock Text="System maintenance" FontSize="22" FontWeight="Bold" Margin="0,0,0,10"/>
          <TextBlock Text="Ove operacije mogu trajati duže. SFC i DISM pokreni kao administrator." Foreground="#9CB2CF" Margin="0,0,0,12"/>
          <WrapPanel>
            <Button x:Name="CreateRestore" Content="CREATE RESTORE POINT"/>
            <Button x:Name="RunSfc" Content="RUN SFC /SCANNOW"/>
            <Button x:Name="RunDism" Content="RUN DISM RESTOREHEALTH"/>
            <Button x:Name="OpenWindowsUpdate" Content="WINDOWS UPDATE"/>
            <Button x:Name="OpenInstalledApps" Content="INSTALLED APPS"/>
          </WrapPanel>
        </StackPanel>
      </TabItem>
      <TabItem Header="Gaming">
        <StackPanel Margin="16">
          <TextBlock Text="Gaming center" FontSize="22" FontWeight="Bold" Margin="0,0,0,10"/>
          <TextBlock Text="Bezbedna osnovna podešavanja za igranje. Rezultati zavise od hardvera i igre." Foreground="#9CB2CF" Margin="0,0,0,12"/>
          <WrapPanel>
            <Button x:Name="GamingMode" Content="ENABLE GAME MODE"/>
            <Button x:Name="GamingPower" Content="HIGH PERFORMANCE PLAN"/>
            <Button x:Name="GamingXbox" Content="XBOX GAME BAR SETTINGS"/>
            <Button x:Name="GamingGraphics" Content="GRAPHICS SETTINGS"/>
          </WrapPanel>
          <TextBlock Text="Napomena: WOREX ne garantuje veći FPS ili manji ping. Ne primenjuj neproverene registry tweak-ove." Foreground="#8FA9C9" TextWrapping="Wrap" Margin="5,14"/>
        </StackPanel>
      </TabItem>
      <TabItem Header="Network">
        <StackPanel Margin="16">
          <TextBlock Text="Network tools" FontSize="22" FontWeight="Bold" Margin="0,0,0,10"/>
          <TextBlock Text="Dijagnostika mreže i osnovno održavanje." Foreground="#9CB2CF" Margin="0,0,0,12"/>
          <WrapPanel>
            <Button x:Name="NetworkFlushDns" Content="FLUSH DNS"/>
            <Button x:Name="NetworkInfo" Content="NETWORK INFORMATION"/>
            <Button x:Name="NetworkPing" Content="PING TEST (1.1.1.1)"/>
            <Button x:Name="NetworkSettings" Content="NETWORK SETTINGS"/>
          </WrapPanel>
          <TextBlock x:Name="NetworkOutput" Text="Rezultati dijagnostike biće prikazani ovde." Background="#101827" Padding="12" Margin="5,14" TextWrapping="Wrap" FontFamily="Consolas"/>
        </StackPanel>
      </TabItem>
      <TabItem Header="Privacy">
        <StackPanel Margin="16">
          <TextBlock Text="Privacy &amp; security" FontSize="22" FontWeight="Bold" Margin="0,0,0,10"/>
          <TextBlock Text="Otvori Windows podešavanja za pregled privatnosti i bezbednosti. WOREX neće samostalno isključivati Defender ili Windows Update." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,12"/>
          <WrapPanel>
            <Button x:Name="PrivacySettings" Content="PRIVACY SETTINGS"/>
            <Button x:Name="SecuritySettings" Content="WINDOWS SECURITY"/>
            <Button x:Name="StartupSettings" Content="STARTUP APPS"/>
          </WrapPanel>
        </StackPanel>
      </TabItem>
      <TabItem Header="About">
        <StackPanel Margin="16">
          <TextBlock Text="About WOREX TWEAKS" FontSize="22" FontWeight="Bold" Margin="0,0,0,10"/>
          <TextBlock TextWrapping="Wrap" Foreground="#B6C8E0" Text="WOREX TWEAKS je PowerShell alat za pregled sistema, instalaciju odabranih aplikacija i osnovno održavanje Windows-a. Ovo je početna verzija; podešavanja za NVIDIA, AMD, FiveM i Fortnite biće dodavana i testirana postepeno."/>
          <TextBlock Text="Log fajl:" FontWeight="Bold" Margin="0,18,0,4"/>
          <TextBlock Text="$env:LOCALAPPDATA\WorexTweaks\worex.log" Foreground="#168BFF"/>
        </StackPanel>
      </TabItem>
    </TabControl>
    <Border Grid.Row="2" Background="#101827" CornerRadius="12" Padding="12" Margin="0,14,0,0">
      <DockPanel>
        <TextBlock DockPanel.Dock="Top" Text="ACTIVITY LOG" Foreground="#168BFF" FontWeight="Bold" Margin="3,0,0,6"/>
        <TextBox x:Name="LogBox" Background="#0B1220" Foreground="#B9D2F2" BorderThickness="0" FontFamily="Consolas" FontSize="11" IsReadOnly="True" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
      </DockPanel>
    </Border>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

$names = @('InfoText','RefreshInfo','InstallChrome','InstallDiscord','InstallSteam','Install7zip','InstallVlc','EnableGameMode','DisableGameDvr','FlushDns','HighPerformance','BalancedPlan','RestoreGameDvr','CreateRestore','RunSfc','RunDism','OpenWindowsUpdate','OpenInstalledApps','GamingMode','GamingPower','GamingXbox','GamingGraphics','NetworkFlushDns','NetworkInfo','NetworkPing','NetworkSettings','NetworkOutput','PrivacySettings','SecuritySettings','StartupSettings','LogBox')
foreach ($name in $names) { Set-Variable -Name $name -Value $window.FindName($name) -Scope Script }
$script:LogBox = $LogBox

$RefreshInfo.Add_Click({ Refresh-SystemInfo; Write-Log 'System information refreshed.' })

$packages = @{
    InstallChrome = 'Google.Chrome'
    InstallDiscord = 'Discord.Discord'
    InstallSteam = 'Valve.Steam'
    Install7zip = '7zip.7zip'
    InstallVlc = 'VideoLAN.VLC'
}
foreach ($entry in $packages.GetEnumerator()) {
    $button = Get-Variable -Name $entry.Key -Scope Script -ValueOnly
    $id = $entry.Value
    $button.Add_Click({
        $packageId = $id
        Invoke-LoggedAction "Install $packageId" {
            if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw 'winget was not found. Install or update App Installer.' }
            & winget install --id $packageId --exact --source winget --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) { throw "winget je završio sa kodom $LASTEXITCODE" }
        }
    }.GetNewClosure())
}

$EnableGameMode.Add_Click({
    Invoke-LoggedAction 'Enable Game Mode' {
        New-Item -Path 'HKCU:\Software\Microsoft\GameBar' -Force | Out-Null
        Set-ItemProperty -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Type DWord -Value 1
        Set-ItemProperty -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode' -Type DWord -Value 1
    }
})
$DisableGameDvr.Add_Click({
    Invoke-LoggedAction 'Disable Game DVR' {
        New-Item -Path 'HKCU:\System\GameConfigStore' -Force | Out-Null
        Set-ItemProperty -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Type DWord -Value 0
        New-Item -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Force | Out-Null
        Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -Type DWord -Value 0
    }
})
$RestoreGameDvr.Add_Click({
    Invoke-LoggedAction 'Restore Game DVR defaults' {
        Set-ItemProperty -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Type DWord -Value 1
        Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -Type DWord -Value 1
    }
})
$FlushDns.Add_Click({ Invoke-LoggedAction 'Flush DNS' { & ipconfig /flushdns } })
$HighPerformance.Add_Click({
    Invoke-LoggedAction 'High performance power plan' {
        & powercfg /setactive SCHEME_MIN
        if ($LASTEXITCODE -ne 0) { throw 'Power plan nije mogao biti aktiviran.' }
    }
})
$BalancedPlan.Add_Click({
    Invoke-LoggedAction 'Balanced power plan' {
        & powercfg /setactive SCHEME_BALANCED
        if ($LASTEXITCODE -ne 0) { throw 'Power plan nije mogao biti aktiviran.' }
    }
})
$CreateRestore.Add_Click({
    Invoke-LoggedAction 'Create restore point' {
        if (-not (Test-Admin)) { throw 'Pokreni WOREX TWEAKS kao Administrator.' }
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description 'WOREX TWEAKS restore point' -RestorePointType 'MODIFY_SETTINGS'
    }
})
$RunSfc.Add_Click({
    Invoke-LoggedAction 'SFC scan' {
        if (-not (Test-Admin)) { throw 'Pokreni WOREX TWEAKS kao Administrator.' }
        Start-Process -FilePath 'sfc.exe' -ArgumentList '/scannow' -Wait
    }
})
$RunDism.Add_Click({
    Invoke-LoggedAction 'DISM RestoreHealth' {
        if (-not (Test-Admin)) { throw 'Pokreni WOREX TWEAKS kao Administrator.' }
        Start-Process -FilePath 'dism.exe' -ArgumentList '/Online','/Cleanup-Image','/RestoreHealth' -Wait
    }
})
$OpenWindowsUpdate.Add_Click({ Start-Process 'ms-settings:windowsupdate' })
$OpenInstalledApps.Add_Click({ Start-Process 'ms-settings:appsfeatures' })
$GamingMode.Add_Click({ $EnableGameMode.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) })
$GamingPower.Add_Click({ $HighPerformance.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) })
$GamingXbox.Add_Click({ Start-Process 'ms-settings:gaming-gamebar' })
$GamingGraphics.Add_Click({ Start-Process 'ms-settings:display-advancedgraphics' })
$NetworkFlushDns.Add_Click({ Invoke-LoggedAction 'Flush DNS' { & ipconfig /flushdns } })
$NetworkInfo.Add_Click({
    try {
        $script:NetworkOutput.Text = (Get-NetIPConfiguration | Format-List InterfaceAlias,IPv4Address,IPv4DefaultGateway,DNSServer | Out-String)
        Write-Log 'Network information displayed.'
    } catch { $script:NetworkOutput.Text = $_.Exception.Message; Write-Log "ERROR: Network info - $($_.Exception.Message)" }
})
$NetworkPing.Add_Click({
    try {
        $result = Test-Connection -ComputerName '1.1.1.1' -Count 4 -ErrorAction Stop
        $script:NetworkOutput.Text = ($result | Select-Object Address,ResponseTime | Format-Table -AutoSize | Out-String)
        Write-Log 'Ping test completed.'
    } catch { $script:NetworkOutput.Text = "Ping test failed: $($_.Exception.Message)"; Write-Log "ERROR: Ping test - $($_.Exception.Message)" }
})
$NetworkSettings.Add_Click({ Start-Process 'ms-settings:network-status' })
$PrivacySettings.Add_Click({ Start-Process 'ms-settings:privacy' })
$SecuritySettings.Add_Click({ Start-Process 'windowsdefender:' })
$StartupSettings.Add_Click({ Start-Process 'ms-settings:startupapps' })


Refresh-SystemInfo
Write-Log 'WOREX TWEAKS started.'
$null = $window.ShowDialog()
