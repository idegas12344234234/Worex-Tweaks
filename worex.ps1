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

function Update-WorexPerformance {
    try {
        $cpuValue = [math]::Round((Get-Counter '\Processor(_Total)\% Processor Time' -ErrorAction Stop).CounterSamples[0].CookedValue)
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $totalKb = [double]$os.TotalVisibleMemorySize
        $freeKb = [double]$os.FreePhysicalMemory
        $ramValue = if ($totalKb -gt 0) { [math]::Round((($totalKb - $freeKb) / $totalKb) * 100) } else { 0 }
        $script:CpuUsageText.Text = "$cpuValue %"; $script:CpuUsageBar.Value = [math]::Max(0,[math]::Min(100,$cpuValue))
        $script:RamUsageText.Text = "$ramValue %"; $script:RamUsageBar.Value = [math]::Max(0,[math]::Min(100,$ramValue))
        $gpu = Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction SilentlyContinue | Where-Object { $_.UtilizationPercentage -ge 0 }
        if ($gpu) {
            $gpuValue = [math]::Min(100,[math]::Round((($gpu | Measure-Object UtilizationPercentage -Maximum).Maximum)))
            $script:GpuUsageText.Text = "$gpuValue %"; $script:GpuUsageBar.Value = $gpuValue
        } else { $script:GpuUsageText.Text = 'N/A'; $script:GpuUsageBar.Value = 0 }

        # Short ICMP probe; this is latency to Cloudflare DNS, not game-server ping.
        try {
            $pinger = New-Object System.Net.NetworkInformation.Ping
            $reply = $pinger.Send('1.1.1.1',700)
            if ($reply.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) {
                $script:PingMonitorText.Text = "$($reply.RoundtripTime) ms"
            } else { $script:PingMonitorText.Text = 'Timeout' }
            $pinger.Dispose()
        } catch { $script:PingMonitorText.Text = 'N/A' }

        # ACPI thermal zones are not guaranteed to represent CPU/GPU package temperature.
        try {
            $zones = @(Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue)
            if ($zones.Count -gt 0) {
                $celsius = [math]::Round((($zones | Measure-Object -Property CurrentTemperature -Maximum).Maximum / 10) - 273.15)
                $script:ThermalMonitorText.Text = "$celsius C (ACPI)"
            } else { $script:ThermalMonitorText.Text = 'N/A' }
        } catch { $script:ThermalMonitorText.Text = 'N/A' }
    } catch { Write-Log "Performance monitor: $($_.Exception.Message)" }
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
        Title="WOREX TWEAKS" Height="1000" Width="1800" MinHeight="820" MinWidth="1350" WindowState="Maximized"
        WindowStartupLocation="CenterScreen" Background="#080B12" Foreground="#EAF2FF">
  <Window.Resources>
    <SolidColorBrush x:Key="WorexPanel" Color="#101827"/>
    <SolidColorBrush x:Key="WorexBorder" Color="#23344B"/>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#087CFF"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Padding" Value="17,11"/>
      <Setter Property="Margin" Value="5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="10"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value><ControlTemplate TargetType="Button">
          <Border x:Name="ButtonBorder" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}">
            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <ControlTemplate.Triggers>
            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ButtonBorder" Property="Background" Value="#2695FF"/></Trigger>
            <Trigger Property="IsPressed" Value="True"><Setter TargetName="ButtonBorder" Property="Background" Value="#0565CF"/></Trigger>
            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="ButtonBorder" Property="Opacity" Value="0.45"/></Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate></Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="TabItem">
      <Setter Property="Foreground" Value="#B8CBE3"/>
      <Setter Property="Background" Value="#111B2B"/>
      <Setter Property="Padding" Value="3,1"/>
      <Setter Property="Width" Value="148"/>
      <Setter Property="Height" Value="26"/>
      <Setter Property="MinHeight" Value="0"/>
      <Setter Property="HorizontalContentAlignment" Value="Left"/>
      <Setter Property="Margin" Value="0,0,3,0"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="10"/>
      <Setter Property="Template">
        <Setter.Value><ControlTemplate TargetType="TabItem">
          <Border x:Name="TabBorder" Background="{TemplateBinding Background}" BorderBrush="#26364D" BorderThickness="1" CornerRadius="7" Padding="{TemplateBinding Padding}">
            <ContentPresenter ContentSource="Header" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <ControlTemplate.Triggers>
            <Trigger Property="IsSelected" Value="True"><Setter TargetName="TabBorder" Property="Background" Value="#12345A"/><Setter TargetName="TabBorder" Property="BorderBrush" Value="#168BFF"/><Setter Property="Foreground" Value="#FFFFFF"/></Trigger>
            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="TabBorder" Property="Background" Value="#1A2A40"/></Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate></Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#101827"/>
      <Setter Property="Foreground" Value="#EAF2FF"/>
      <Setter Property="BorderBrush" Value="#2B4260"/>
      <Setter Property="Padding" Value="9"/>
      <Setter Property="CaretBrush" Value="#168BFF"/>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Background" Value="#101827"/>
      <Setter Property="Foreground" Value="#EAF2FF"/>
      <Setter Property="Padding" Value="7"/>
    </Style>
    <Style TargetType="TextBlock">
      <Setter Property="Foreground" Value="#EAF2FF"/>
    </Style>
  </Window.Resources>
  <Grid Margin="18">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="105"/></Grid.RowDefinitions>
    <Border Grid.Row="0" Background="#101827" BorderBrush="#1B3452" BorderThickness="1" CornerRadius="14" Padding="18" Margin="0,0,0,12">
      <DockPanel>
        <Image x:Name="WorexLogo" DockPanel.Dock="Left" Width="88" Height="56" Margin="0,0,16,0" Stretch="Uniform"/>
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="WOREX TWEAKS" FontSize="31" FontWeight="Bold" Foreground="#168BFF"/>
          <TextBlock Text="WINDOWS OPTIMIZATION  •  GAMING PERFORMANCE  •  SYSTEM TOOLS" Foreground="#8FA9C9" FontSize="12"/>
        </StackPanel>
        <TextBlock DockPanel.Dock="Right" Text="WOREX PERFORMANCE SUITE" Foreground="#6483A8" FontWeight="SemiBold" VerticalAlignment="Center"/>
      </DockPanel>
    </Border>
    <TabControl x:Name="MainTabs" Grid.Row="1" TabStripPlacement="Left" HorizontalContentAlignment="Stretch" VerticalContentAlignment="Stretch" Background="#080B12" BorderBrush="#1D2B40" Padding="5" ClipToBounds="False">
      <TabItem Header="Dashboard">
        <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
          <Grid Margin="20">
            <Grid.RowDefinitions>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>
            <Grid Grid.Row="0" Margin="0,0,0,18">
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
              <StackPanel Grid.Column="0" VerticalAlignment="Center">
                <TextBlock Text="Welcome back to WOREX" FontSize="30" FontWeight="Bold" Foreground="#2695FF"/>
                <TextBlock Text="Your PC performance at a glance." FontSize="13" Foreground="#91A9C7" Margin="0,5,0,0"/>
              </StackPanel>
              <Button x:Name="RefreshInfo" Grid.Column="1" Content="⟳  RESCAN SYSTEM" HorizontalAlignment="Stretch" VerticalAlignment="Center" Height="44" FontSize="12"/>
            </Grid>
            <Grid Grid.Row="1" Margin="0,0,0,18">
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
              <Border Grid.Column="0" Background="#111D30" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="17" Margin="0,0,10,0">
                <StackPanel><TextBlock Text="SYSTEM STATUS" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock Text="OPTIMIZED" Foreground="#35D49A" FontSize="22" FontWeight="Bold" Margin="0,8,0,2"/><TextBlock Text="WOREX engine is running" Foreground="#91A9C7" FontSize="11"/></StackPanel>
              </Border>
              <Border Grid.Column="1" Background="#111D30" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="17" Margin="0,0,10,0">
                <StackPanel><TextBlock Text="OPERATING SYSTEM" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock Text="WINDOWS" Foreground="#2695FF" FontSize="22" FontWeight="Bold" Margin="0,8,0,2"/><TextBlock Text="System information detected" Foreground="#91A9C7" FontSize="11"/></StackPanel>
              </Border>
              <Border Grid.Column="2" Background="#111D30" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="17" Margin="0,0,10,0">
                <StackPanel><TextBlock Text="GAMING" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock Text="GAME READY" Foreground="#2695FF" FontSize="22" FontWeight="Bold" Margin="0,8,0,2"/><TextBlock Text="Optimization and diagnostics" Foreground="#91A9C7" FontSize="11"/></StackPanel>
              </Border>
              <Border Grid.Column="3" Background="#111D30" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="17">
                <StackPanel><TextBlock Text="PRIVACY &amp; SECURITY" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock Text="PROTECTED" Foreground="#35D49A" FontSize="22" FontWeight="Bold" Margin="0,8,0,2"/><TextBlock Text="No silent security changes" Foreground="#91A9C7" FontSize="11"/></StackPanel>
              </Border>
            </Grid>
            <Border Grid.Row="2" Background="#111D30" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="16" Margin="0,0,0,12" MinHeight="164">
                <Grid VerticalAlignment="Center">
                  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                  <Grid Grid.Row="0">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <StackPanel Grid.Column="0" Margin="4,0,14,12"><TextBlock Text="CPU LOAD" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="CpuUsageText" Text="-- %" Foreground="#2695FF" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><ProgressBar x:Name="CpuUsageBar" Height="7" Minimum="0" Maximum="100" Value="0" Background="#0A1424" Foreground="#168BFF"/></StackPanel>
                    <StackPanel Grid.Column="1" Margin="4,0,14,12"><TextBlock Text="MEMORY LOAD" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="RamUsageText" Text="-- %" Foreground="#2695FF" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><ProgressBar x:Name="RamUsageBar" Height="7" Minimum="0" Maximum="100" Value="0" Background="#0A1424" Foreground="#168BFF"/></StackPanel>
                    <StackPanel Grid.Column="2" Margin="4,0,4,12"><TextBlock Text="GPU LOAD" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="GpuUsageText" Text="N/A" Foreground="#2695FF" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><ProgressBar x:Name="GpuUsageBar" Height="7" Minimum="0" Maximum="100" Value="0" Background="#0A1424" Foreground="#168BFF"/></StackPanel>
                  </Grid>
                  <Grid Grid.Row="1" Margin="4,6,4,0">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <StackPanel Grid.Column="0"><TextBlock Text="NETWORK PING (1.1.1.1)" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="PingMonitorText" Text="Checking..." Foreground="#35D49A" FontSize="20" FontWeight="Bold" Margin="0,4,0,0"/></StackPanel>
                    <StackPanel Grid.Column="1"><TextBlock Text="THERMAL SENSOR" Foreground="#8FA9C9" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="ThermalMonitorText" Text="N/A" Foreground="#2695FF" FontSize="20" FontWeight="Bold" Margin="0,4,0,0"/></StackPanel>
                  </Grid>
                </Grid>
              </Border>
            <Grid Grid.Row="3" Margin="0,0,0,18">
                <Grid.ColumnDefinitions><ColumnDefinition Width="1.55*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border Grid.Row="1" Grid.Column="0" Background="#111D30" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="18" Margin="0,0,12,0">
                  <StackPanel>
                    <TextBlock Text="SYSTEM OVERVIEW" FontSize="14" FontWeight="Bold" Foreground="#2695FF" Margin="0,0,0,13"/>
                    <TextBlock x:Name="InfoText" FontFamily="Consolas" FontSize="13" Background="#0A1424" Padding="17" TextWrapping="Wrap" LineHeight="24"/>
                  </StackPanel>
                </Border>
                <Border Grid.Row="1" Grid.Column="1" Background="#111D30" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="18">
                  <StackPanel>
                    <TextBlock Text="SMART RECOMMENDATIONS" FontSize="14" FontWeight="Bold" Foreground="#2695FF" Margin="0,0,0,10"/>
                    <TextBlock Text="Review these areas to keep your PC running smoothly." Foreground="#91A9C7" TextWrapping="Wrap" Margin="0,0,0,8"/>
                    <Border Background="#0A1424" CornerRadius="8" Padding="12" Margin="0,5"><StackPanel><TextBlock Text="Startup applications" FontWeight="SemiBold"/><TextBlock Text="Review apps that launch with Windows." Foreground="#91A9C7" FontSize="11" Margin="0,4,0,0"/></StackPanel></Border>
                    <Border Background="#0A1424" CornerRadius="8" Padding="12" Margin="0,5"><StackPanel><TextBlock Text="Windows maintenance" FontWeight="SemiBold"/><TextBlock Text="Check system files and update status." Foreground="#91A9C7" FontSize="11" Margin="0,4,0,0"/></StackPanel></Border>
                    <Border Background="#0A1424" CornerRadius="8" Padding="12" Margin="0,5"><StackPanel><TextBlock Text="Gaming configuration" FontWeight="SemiBold"/><TextBlock Text="Review Game Mode and graphics settings." Foreground="#91A9C7" FontSize="11" Margin="0,4,0,0"/></StackPanel></Border>
                  </StackPanel>
                </Border>
              </Grid>
            <Grid Grid.Row="4">
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
              <Border Grid.Column="0" Background="#0D1728" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="16" Margin="0,0,12,0">
                <StackPanel><TextBlock Text="QUICK ACTIONS" Foreground="#2695FF" FontWeight="Bold" FontSize="13" Margin="0,0,0,8"/><TextBlock Text="•  Gaming optimizations&#10;•  Install applications&#10;•  Windows maintenance&#10;•  Network diagnostics" TextWrapping="Wrap" LineHeight="25"/></StackPanel>
              </Border>
              <Border Grid.Column="1" Background="#0D1728" BorderBrush="#24466D" BorderThickness="1" CornerRadius="12" Padding="16">
                <StackPanel><TextBlock Text="BEFORE YOU OPTIMIZE" Foreground="#2695FF" FontWeight="Bold" FontSize="13" Margin="0,0,0,8"/><TextBlock Text="Create a restore point before major changes. Performance depends on your hardware, drivers and games. WOREX does not guarantee FPS or ping improvements." Foreground="#A9BED8" TextWrapping="Wrap" FontSize="12" LineHeight="20"/></StackPanel>
              </Border>
            </Grid>
          </Grid>
        </ScrollViewer>
      </TabItem>
      <TabItem Header="Startup Manager">
        <Grid Margin="16">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <StackPanel Grid.Row="0">
            <TextBlock Text="Startup Manager" FontSize="23" FontWeight="Bold" Foreground="#2695FF" Margin="0,0,0,8"/>
            <TextBlock Text="Pregled aplikacija koje se pokreću uz Windows. Za bezbedno upravljanje koristi Windows Startup Settings." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,12"/>
            <WrapPanel><Button x:Name="RefreshStartup" Content="REFRESH STARTUP LIST"/><Button x:Name="OpenStartupSettings" Content="MANAGE IN WINDOWS SETTINGS"/></WrapPanel>
          </StackPanel>
          <TextBlock x:Name="StartupStatus" Grid.Row="1" Text="Učitavanje startup aplikacija..." Foreground="#8FA9C9" Margin="0,4,0,10"/>
          <Border Grid.Row="2" Background="#0D1420" BorderBrush="#1D2B40" BorderThickness="1" CornerRadius="8" Padding="10">
            <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="StartupPanel"/></ScrollViewer>
          </Border>
          <TextBlock Grid.Row="3" Text="Napomena: WOREX prikazuje inventar bez menjanja startup unosa. Windows Settings omogućava upravljanje." Foreground="#8FA9C9" TextWrapping="Wrap" Margin="0,10,0,0"/>
        </Grid>
      </TabItem>

      <TabItem Header="Install">
        <Grid Margin="16">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <StackPanel Grid.Row="0">
            <TextBlock Text="Application manager" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
            <TextBlock Text="Pretraži katalog, izaberi više aplikacija i instaliraj ih preko Windows Package Manager-a." Foreground="#9CB2CF" Margin="0,0,0,10"/>
            <DockPanel Margin="0,0,0,8">
              <ComboBox x:Name="InstallCategory" Width="190" Margin="0,0,8,0" Padding="6"/>
              <TextBox x:Name="InstallSearch" MinWidth="250" Padding="8" Background="#101827" Foreground="#EAF2FF" BorderBrush="#29415F" VerticalContentAlignment="Center"/>
              <Button x:Name="SelectVisibleApps" Content="SELECT VISIBLE" Margin="6,0,0,0"/>
              <Button x:Name="ClearAppSelection" Content="CLEAR SELECTION" Margin="6,0,0,0"/>
            </DockPanel>
          </StackPanel>
          <TextBlock x:Name="InstallStatus" Grid.Row="1" Text="Učitavanje kataloga..." Foreground="#8FA9C9" Margin="0,0,0,8"/>
          <Border Grid.Row="2" Background="#0D1420" BorderBrush="#1D2B40" BorderThickness="1" CornerRadius="6" Padding="8">
            <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="AppsPanel"/></ScrollViewer>
          </Border>
          <WrapPanel Grid.Row="3" Margin="0,8,0,0">
            <Button x:Name="InstallSelected" Content="INSTALL SELECTED"/>
            <Button x:Name="UpgradeSelected" Content="UPGRADE SELECTED"/>
            <Button x:Name="UninstallSelected" Content="UNINSTALL SELECTED"/>
            <Button x:Name="UpgradeAll" Content="UPGRADE ALL"/>
            <Button x:Name="RefreshInstalledApps" Content="REFRESH INSTALLED"/>
            <Button x:Name="OpenWingetApps" Content="WINDOWS APP SETTINGS"/>
          </WrapPanel>
        </Grid>
      </TabItem>
      <TabItem Header="Debloat">
        <Grid Margin="16">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <StackPanel Grid.Row="0">
            <TextBlock Text="Windows Debloat" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
            <TextBlock Text="Pregled bezbedno uklonjivih ugrađenih aplikacija. WOREX ne dira Microsoft Store, Windows Security, framework pakete ili sistemske komponente." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <WrapPanel>
              <TextBox x:Name="DebloatSearch" Width="260" Margin="5" ToolTip="Pretraži aplikacije"/>
              <ComboBox x:Name="DebloatCategory" Width="170" Margin="5" Padding="5"/>
              <Button x:Name="DebloatRefresh" Content="SCAN APPS"/>
              <Button x:Name="DebloatClearSelection" Content="CLEAR SELECTION"/>
              <Button x:Name="DebloatSelectSafe" Content="SELECT SAFE APPS"/>
            </WrapPanel>
          </StackPanel>
          <TextBlock x:Name="DebloatStatus" Grid.Row="1" Text="Klikni SCAN APPS za pregled." Foreground="#8FA9C9" Margin="5,0,5,8"/>
          <Border Grid.Row="2" Background="#0D1420" BorderBrush="#1D2B40" BorderThickness="1" CornerRadius="6" Padding="8">
            <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="DebloatPanel"/></ScrollViewer>
          </Border>
          <WrapPanel Grid.Row="3" Margin="0,8,0,0">
            <Button x:Name="DebloatRemove" Content="REMOVE SELECTED APPS"/>
            <Button x:Name="DebloatOpenSettings" Content="OPEN INSTALLED APPS"/>
          </WrapPanel>
        </Grid>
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
      <TabItem Header="Tweak Explorer" HorizontalContentAlignment="Stretch" VerticalContentAlignment="Stretch">
        <Grid Margin="14" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" >
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <StackPanel Grid.Row="0" HorizontalAlignment="Stretch">
            <TextBlock Text="Tweak Explorer" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
            <TextBlock Text="Izaberi podešavanja, pročitaj opis i proveri rizik pre primene. Podržane izmene čuvaju prethodno stanje radi vraćanja." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <DockPanel Margin="0,0,0,8">
              <ComboBox x:Name="TweakCategory" Width="180" Margin="0,0,8,0" Padding="6"/>
              <ComboBox x:Name="TweakPreset" Width="150" Margin="0,0,8,0" Padding="6"/>
              <Button x:Name="TweakRefresh" Content="REFRESH STATUS"/>
            </DockPanel>
          </StackPanel>
          <TextBlock x:Name="TweakStatus" Grid.Row="1" Text="Učitavanje tweakova..." Foreground="#8FA9C9" Margin="0,0,0,8"/>
          <Border Grid.Row="2" MinHeight="320" HorizontalAlignment="Stretch" Background="#0D1420" BorderBrush="#1D2B40" BorderThickness="1" CornerRadius="6" Padding="8">
            <ScrollViewer x:Name="TweakListScroll" MinHeight="300" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Hidden"><Grid x:Name="TweaksPanelHost" HorizontalAlignment="Stretch"><StackPanel x:Name="TweaksPanel" HorizontalAlignment="Stretch"/></Grid></ScrollViewer>
          </Border>
          <WrapPanel Grid.Row="3" Margin="0,8,0,0">
            <Button x:Name="ApplyTweaks" Content="APPLY SELECTED"/>
            <Button x:Name="UndoTweaks" Content="UNDO SELECTED"/>
          </WrapPanel>
        </Grid>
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
            <Button x:Name="GamingScan" Content="SCAN GAMING READINESS"/>
          </WrapPanel>
          <TextBlock Text="Gaming readiness • Proveri hardver, drajvere i aktivni power plan pre podešavanja." FontSize="16" FontWeight="SemiBold" Margin="5,18,5,8"/>
          <TextBox x:Name="GamingOutput" IsReadOnly="True" Text="Klikni SCAN GAMING READINESS za pregled sistema." MinHeight="190" MaxHeight="300" Background="#101827" Foreground="#DCE8F8" BorderBrush="#26364D" Padding="12" FontFamily="Consolas" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/>
          <TextBlock Text="Napomena: WOREX ne garantuje veći FPS ili manji ping. Skeniranje je read-only; ne menja podešavanja." Foreground="#8FA9C9" TextWrapping="Wrap" Margin="5,14"/>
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

      <TabItem Header="Services">
        <Grid Margin="14"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
          <StackPanel Grid.Row="0"><TextBlock Text="Windows Services Manager" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
            <TextBlock Text="Pregled servisa i statusa. Ova verzija je read-only i ne menja Windows servise." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <DockPanel><TextBox x:Name="ServiceSearch" MinWidth="250" Padding="8" Background="#101827" Foreground="#EAF2FF" BorderBrush="#29415F"/><Button x:Name="RefreshServices" Content="REFRESH SERVICES"/></DockPanel></StackPanel>
          <TextBlock x:Name="ServiceStatus" Grid.Row="1" Text="Učitavanje servisa..." Foreground="#8FA9C9" Margin="0,8"/>
          <Border Grid.Row="2" Background="#0D1420" BorderBrush="#1D2B40" BorderThickness="1" CornerRadius="6" Padding="8"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="ServicesPanel"/></ScrollViewer></Border>
        </Grid>
      </TabItem>
      <TabItem Header="AppX Manager">
        <Grid Margin="14"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
          <StackPanel Grid.Row="0"><TextBlock Text="Windows AppX inventory" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
            <TextBlock Text="Pregled instaliranih Windows paketa. U ovoj verziji nema automatskog uklanjanja." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <WrapPanel><TextBox x:Name="AppxSearch" Width="280" Padding="8" Background="#101827" Foreground="#EAF2FF"/><Button x:Name="RefreshAppx" Content="SCAN APPX PACKAGES"/><Button x:Name="OpenAppsSettings" Content="APPS SETTINGS"/></WrapPanel></StackPanel>
          <TextBlock x:Name="AppxStatus" Grid.Row="1" Text="Klikni Scan AppX Packages." Foreground="#8FA9C9" Margin="0,8"/>
          <Border Grid.Row="2" Background="#0D1420" BorderBrush="#1D2B40" BorderThickness="1" CornerRadius="6" Padding="8"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="AppxPanel"/></ScrollViewer></Border>
        </Grid>
      </TabItem>
      <TabItem Header="Updates"><StackPanel Margin="16">
        <TextBlock Text="Windows Update Manager" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
        <TextBlock Text="Pristup Windows Update podešavanjima i provera Winget nadogradnji. WOREX ne isključuje bezbednosna ažuriranja." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,12"/>
        <WrapPanel><Button x:Name="OpenUpdatePage" Content="OPEN WINDOWS UPDATE"/><Button x:Name="CheckWingetUpdates" Content="CHECK APP UPDATES"/><Button x:Name="OpenUpdateHistory" Content="UPDATE HISTORY"/></WrapPanel>
        <TextBlock x:Name="UpdateOutput" Text="Rezultati provere biće prikazani ovde." Background="#101827" Padding="12" Margin="5,14" TextWrapping="Wrap" FontFamily="Consolas"/>
      </StackPanel></TabItem>
      <TabItem Header="Config &amp; Fixes"><StackPanel Margin="16">
        <TextBlock Text="Configuration &amp; fixes" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
        <TextBlock Text="Alati za dijagnostiku i popravku Windows-a." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,12"/>
        <WrapPanel><Button x:Name="FixFlushDns" Content="FLUSH DNS"/><Button x:Name="FixNetworkSettings" Content="NETWORK SETTINGS"/><Button x:Name="FixWindowsUpdate" Content="WINDOWS UPDATE"/><Button x:Name="FixSfc" Content="RUN SFC"/><Button x:Name="FixDism" Content="RUN DISM"/><Button x:Name="FixWinget" Content="WINGET DIAGNOSTICS"/></WrapPanel>
        <TextBlock x:Name="FixOutput" Text="Izaberi alat za dijagnostiku." Background="#101827" Padding="12" Margin="5,14" TextWrapping="Wrap" FontFamily="Consolas"/>
      </StackPanel></TabItem>
      <TabItem Header="Hardware"><StackPanel Margin="16">
        <TextBlock Text="Driver &amp; Hardware overview" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
        <TextBlock Text="Pregled CPU, GPU, RAM, diskova i mrežnih adaptera. Ne instalira niti menja drajvere." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,12"/>
        <Button x:Name="ScanHardware" Content="SCAN HARDWARE" HorizontalAlignment="Left"/>
        <TextBox x:Name="HardwareOutput" Background="#101827" Foreground="#B9D2F2" BorderThickness="0" FontFamily="Consolas" IsReadOnly="True" TextWrapping="Wrap" Height="300" Margin="5,12"/>
      </StackPanel></TabItem>
      <TabItem Header="Backup &amp; Restore">
        <Grid Margin="14"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <StackPanel Grid.Row="0"><TextBlock Text="Backup &amp; Restore Center" FontSize="22" FontWeight="Bold" Margin="0,0,0,8"/>
            <TextBlock Text="Čuva i vraća vrednosti Windows podešavanja koje WOREX podržava. Nije zamena za System Restore ili system image." Foreground="#9CB2CF" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <WrapPanel><Button x:Name="CreateWorexBackup" Content="BACKUP NOW"/><Button x:Name="RefreshWorexBackups" Content="REFRESH BACKUPS"/><Button x:Name="ExportWorexBackup" Content="EXPORT SELECTED"/><Button x:Name="ImportWorexBackup" Content="IMPORT BACKUP"/></WrapPanel></StackPanel>
          <TextBlock x:Name="BackupStatus" Grid.Row="1" Text="Backup folder: %LOCALAPPDATA%\WorexTweaks\Backups" Foreground="#8FA9C9" Margin="0,8"/>
          <Border Grid.Row="2" Background="#0D1420" BorderBrush="#1D2B40" BorderThickness="1" CornerRadius="6" Padding="8"><ListBox x:Name="BackupList" Background="#0D1420" Foreground="#EAF2FF" BorderThickness="0"/></Border>
          <WrapPanel Grid.Row="3" Margin="0,8,0,0"><Button x:Name="RestoreWorexBackup" Content="RESTORE SELECTED"/><Button x:Name="OpenBackupFolder" Content="OPEN BACKUP FOLDER"/></WrapPanel>
        </Grid>
      </TabItem>
      <TabItem Header="About">
        <StackPanel Margin="16">
          <Border Background="#101827" BorderBrush="#23344B" BorderThickness="1" CornerRadius="14" Padding="18" Margin="0,0,0,16">
            <StackPanel HorizontalAlignment="Center">
              <Image Source="$logoPath" Width="150" Height="92" Stretch="Uniform" Margin="0,0,0,12"/>
              <TextBlock Text="WOREX TWEAKS" FontSize="25" FontWeight="Bold" Foreground="#168BFF" HorizontalAlignment="Center"/>
              <TextBlock Text="WOREX PERFORMANCE SUITE" FontSize="11" Foreground="#8FA9C9" HorizontalAlignment="Center" Margin="0,5,0,0"/>
            </StackPanel>
          </Border>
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
  </Grid>
</Window>
'@

# Materialize the embedded brand mark and set its XAML source before WPF parses the view.
$logoBase64 = 'iVBORw0KGgoAAAANSUhEUgAAAIAAAABOCAMAAADfAu49AAAAwFBMVEUGWqjk5OQEWdHg3t8FFCwDMaDAvr3Cwb4DNc20tLQGk9MDGmrBv8AD1P8GUX1/f3+goJ8AAAABAQL7+/v+/v7o5+cBhfzY19cBePrJyMcAZ/o5OToAV/f6+vq5ubgVFhcASPIBpf0nJyf19fX5+fkBlvv19fWGhoYDFS339/dGRkZXV1cFKE+op6f4+Ph2dnYFN2xnZ2cGNVSYmJgGV6sGRFoFR40Fac0Btf0Dw/4DGEwDJm8EWNAAPOwEOY0GRHbVuCmfAAAAQHRSTlP/FP///v////8D//////8C/AD+/QT+//7//v/9/5P+/v///i/O/079/2/9/f/9sP3//f/9////////////////Urp85QAACRhJREFUeNqdWoly4jgQdYCcM7O7vrANxFwBEoMDBEISCOH//2rV3Tp9YUa1VVN4pdbrp9ctqRVr+ljVXmzPrmqefbbDS/UE1titbNUIwPy5DtX2p5b96Mbdspa47rhiAs9m8KeVHa5cd15qfuM+2pY3dv2RU9bW7pPneaXmPXCiHCIb+uTOSo33fXfsWR6jIC3t48RuKceed8XMzxnE0h5sAaJy2zOwbTEzrtsFPG+LxeJNtvf39zdCWcIxI+bVjcFMGUm4AMBu6x2aNM2meRYEeBbCBAqe29Am0IbD4efn19cXIJiX2Qfqgj7rkZaQhAytYf4vaJ+fzCxYh2kWggDbsiUFp3bYFm0CED4fgKiN+1pkH3Bz8UTFsSIX94FNzmfn5rfs68h1wTOLTMXQUZt/ghT8sYCpoGgRPHtKsMGUX9YDGbL+CAKE/+1ndAxhW5yqhH1atcOwvV3xhusG9rsFQscAnKOUy3oAsWDVeUNLpxNa3WUIAACIFcXaYIuwLVLra0YGTPdP7hL+Xxo4KBQ3Ewoo0YII3GUIIAAQrnNBwSI/KrvIzLtXd0PYaJmX7tOVgbEkAp+zBCAARcEHA/CByyqzVZ96GxSDvGLKU6zNuFR1ljACMbhV3oNuFgj9GUOH+2RxlzQKVsQpb1E+IYJ3KK+EuixFxro3UiD/LNqMCAjbFqpGGLSUYpEC1qFhDqSl1hYBOmMAMvVTm1Ow6F1eNIqw+YB4myOAA8hT0FUb1ohnLT4CAyChKUXrmsEIC2BCdCkj5QmQAHQKQvJZNHQlEUNw/jVJU7k3ogUhkBjXc5PHgBTAEJgECAA2RA2YXQAFJxKeDp4nTr4DmQjBfp8rBfrcixSolIR4FhACO5MADUCWgo25fMzhKYjLUwGot1QlDJkC+74p5Q9BQKzJxbKLKNiZw1OeEL1MAOqNs/IIIHkKVC7g77ciAnQAY7FQIeFcmgSy36/ZANTbWqQskQKTDD8NIICUoW0dlq1TsKSVIqlqKqdFYAOnOXWbXsLOxZOaI4f7GCUrIOBEer5SKcsy9hcerDxdazRvHDFt14TmZkIB+4wMkfg0upgADYCkQOZrPdASrupMdLm5UEj4YohE4rM2wtMGaysR0HYxAJ2CBU7oG3HspLOMuNyNrkaU5zJ1dPC+j4rog81GngAdgEnBR8ZVtbUuTaf1fLDJdWL+IzE7jYArfds0AHicAktQkCgKxPFHzy740RDEkncaqflxRXSfzNOTZZ+hwDdyibFJ+DSfEZJzcZqXAsBxW+WSSUAGgKBAEtZFH7TZlL/seyro9n0jFIR4YH6EVE6ACUBSgOfTBuU2nzeyHcnfPqme82R8ZCjlh9gx1/Qpc8bPADAowD3JV7ZTHQ/7ncg7VqB9jSFMxK/AT8QuZBUSkAGAuX4mKAgpnyjb86U+P1JlWSQD7fss0eZPxS7UbhEB95nTcxaAoGAl9yTNO6Oh6cXw85SBCdPyf4PA74pdaCt31EoAioKG2pOa+dmbFN19uMXhMTr2c0BhfpmEMbczAv7NXmByAPIURH7QhCkljmYzoLV1LLhxPeDBOWAfm6wFfhP/oTaiXSgsJSAHAI8zM34yCZGCtR/kmr+U8w+HKIN5US8uJ24ogfOKfQ6ApABPJgj8JmebBPA25O0flEEeQTTCgOJUFhKQB6BUwG4phDzvXCQFQI1kkOkTNYGmPlgJnTICigBICmDkli6ApumABDCcDBHDZNgmGRjTR1HcFwT8lBJQAEBRsAUEmL/YnGiSWkACwFLG5AEv3SQDrQ90w10IbHQoPRfWGYoAMArwUIODv/EEoJsOKANMoJoyfOtjTWVC2cBAEEsnVuUEFAEooKBruNZHcFjIOBESnumdWMeZCB8+KggoBiAp6IQdGq77lsjtZYIKOWHVA3U2iqLb21vodBul5EKngy6wI+q4NgCkAHPYDsav0PLtzW9m+zYmAeywnvRBe9FW1n2ceRTfxDfsvyjooo7Z+G+6RxQTUAIA7hZEAWtoYAmWWYsQGOQInqllzsLzgzOL4lj1+z5LQDEAVeD6AQsQRP2YN740oV5LwZUmtfTTGwIwEgRs+aWmpJpp2aUU4CEQKMAoWqNrJIDvUHrcxTMYpgyKti71QxF/w+Bn83ZfD4CqMKzAxo9wLVpyZbDpdvyEhjhXocxaTAbxbyTgwIaGVjUBpQAkBdILZpgLAOcnAab8OgJyD0mvIANSqkGAdxkARcGh0+t00I00+i2FGaJhqBPz2zLqrdPZo1woVUjyRG3hMgBQtKEFBwS0J82lXyTtNdzYnyhiEVenhzKgzboHH1p0SbjyLgWgCn2LTq+HFPTxzveD86/4FYFlV1GxWSAC5Go9wo5s3A9d5SqeVcoBiLqV02CWensecbginR1/b3ixsR5CVCG0zkqEZg+aqGx4lwNQRZs9WGpoZik1sd2FqkaybG4hOA71GjoenExB5hIAWLpDcq2epKABZnstozYKWYvubd8d4TUhbRj1tcsBCAqUsR8kYM+rw7w+jYWrVNFuSdCHiteEGgDURe26N0Bri540q7+nqdq57KCWbZ4tY18EgB/OWoPBgJkjB3/ybxTq9eC6R8vVgBF72oWmlS+Lln2GAkzq12DvgEQ0nGxhWC8fE1mNA+s/uObbsFf5tloNQJxMnAFvvUGLhP1qZ54H+AsWk6no+1y5DdcCoE4mB2F1zzNwZl2VEFui5/WZXageALkn3ZHVA8/ABU9E4pF0zwG0qrfhegDUyeTX4Ci8StziRzIhRGDrSF2rdqGaAGTh944ZveMBUPJMKB7yrgfH47GlPwz9PQC1J+2Px7uWloGLu5IQ7zgBqXvu7w9qAJB70h06xYy+lj0VQ9Qi2Nbx6GSr4n8LQNuTfvEAKH8sB7Ab1TeuQcB5AGpP4lXKsXocKxSi1rc6CdcGIBKyPIJU0yWLZ9GZJFwXgErIuQxc+aa+zpUE/x4Ao0AGwP35xEH1q7NJuDYAmZA3pQGQyclxrSR8AQDYk7raEaQaLebkUcVV4GIASMF/c7cep5STayThSwB4+Pc603omMRRqJOELANAfRL3Um//C3jUBMAoe685PgVuTgJoAYGHrWiS807pw/wdcKj8p7DlYbAAAAABJRU5ErkJggg=='
try {
    $logoDirectory = Join-Path $env:LOCALAPPDATA 'WorexTweaks\Assets'
    New-Item -ItemType Directory -Path $logoDirectory -Force | Out-Null
    $logoPath = Join-Path $logoDirectory 'worex-logo.png'
    [IO.File]::WriteAllBytes($logoPath, [Convert]::FromBase64String($logoBase64))
    $logoNode = $xaml.SelectSingleNode("//*[local-name()='Image' and @*[local-name()='Name']='WorexLogo']")
    if (-not $logoNode) { throw 'WorexLogo Image element was not found in XAML.' }
    $logoNode.SetAttribute('Source', $logoPath)
} catch {
    Write-Log "Logo preparation failed: $($_.Exception.Message)"
}

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)
try { $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([Uri]$logoPath) } catch { Write-Log "Window icon setup failed: $($_.Exception.Message)" }
function Find-WorexNamedControl {
    param([System.Windows.DependencyObject]$Root, [string]$Name)
    if (-not $Root) { return $null }
    if ($Root -is [System.Windows.FrameworkElement] -and $Root.Name -eq $Name) { return $Root }
    $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($Root)
    for ($i = 0; $i -lt $count; $i++) {
        $found = Find-WorexNamedControl -Root ([System.Windows.Media.VisualTreeHelper]::GetChild($Root, $i)) -Name $Name
        if ($found) { return $found }
    }
    foreach ($child in [System.Windows.LogicalTreeHelper]::GetChildren($Root)) {
        if ($child -is [System.Windows.DependencyObject]) {
            $found = Find-WorexNamedControl -Root $child -Name $Name
            if ($found) { return $found }
        }
    }
    return $null
}

$names = @('StartupPanel','StartupStatus','RefreshStartup','OpenStartupSettings','CpuUsageText','CpuUsageBar','RamUsageText','RamUsageBar','GpuUsageText','GpuUsageBar','PingMonitorText','ThermalMonitorText','InfoText','RefreshInfo','ServiceSearch','RefreshServices','ServiceStatus','ServicesPanel','AppxSearch','RefreshAppx','AppxStatus','AppxPanel','OpenAppsSettings','OpenUpdatePage','CheckWingetUpdates','OpenUpdateHistory','UpdateOutput','FixFlushDns','FixNetworkSettings','FixWindowsUpdate','FixSfc','FixDism','FixWinget','FixOutput','ScanHardware','HardwareOutput','CreateWorexBackup','RefreshWorexBackups','ExportWorexBackup','ImportWorexBackup','BackupStatus','BackupList','RestoreWorexBackup','OpenBackupFolder','TweakCategory','TweakPreset','TweakRefresh','TweakStatus','TweaksPanel','ApplyTweaks','UndoTweaks','InstallCategory','InstallSearch','InstallStatus','AppsPanel','SelectVisibleApps','ClearAppSelection','InstallSelected','UpgradeSelected','UninstallSelected','UpgradeAll','RefreshInstalledApps','OpenWingetApps','EnableGameMode','DisableGameDvr','FlushDns','HighPerformance','BalancedPlan','RestoreGameDvr','CreateRestore','RunSfc','RunDism','OpenWindowsUpdate','OpenInstalledApps','GamingMode','GamingPower','GamingXbox','GamingGraphics','GamingScan','GamingOutput','NetworkFlushDns','NetworkInfo','NetworkPing','NetworkSettings','NetworkOutput','PrivacySettings','SecuritySettings','StartupSettings','LogBox','DebloatSearch','DebloatRefresh','DebloatSelectSafe','DebloatCategory','DebloatClearSelection','DebloatStatus','DebloatPanel','DebloatRemove','DebloatOpenSettings','WorexLogo')
foreach ($name in $names) {
    $control = $window.FindName($name)
    if (-not $control) { $control = Find-WorexNamedControl -Root $window -Name $name }
    Set-Variable -Name $name -Value $control -Scope Script
    if (-not $control) { Write-Warning "Optional WOREX UI control not found: $name" }
}
$script:LogBox = $LogBox

# Assign the bitmap to the actual WPF Image control after the visual tree exists.
try {
    if ($script:WorexLogo -and $logoPath -and (Test-Path -LiteralPath $logoPath)) {
        $logoBitmap = New-Object System.Windows.Media.Imaging.BitmapImage
        $logoBitmap.BeginInit()
        $logoBitmap.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $logoBitmap.UriSource = [Uri]::new((Resolve-Path -LiteralPath $logoPath).Path)
        $logoBitmap.EndInit()
        $logoBitmap.Freeze()
        $script:WorexLogo.Source = $logoBitmap
        $script:WorexLogo.Visibility = [System.Windows.Visibility]::Visible
        Write-Log "WOREX logo loaded from $logoPath"
    } else {
        Write-Log "WOREX logo control or image file not found. Control=$([bool]$script:WorexLogo); Path=$logoPath"
    }
} catch {
    Write-Log "WOREX logo assignment failed: $($_.Exception.Message)"
}


$RefreshInfo.Add_Click({ Refresh-SystemInfo; Write-Log 'System information refreshed.' })

function Refresh-ServiceInventory {
  $script:ServicesPanel.Children.Clear(); $q=[string]$script:ServiceSearch.Text
  try { $items=@(Get-Service | Where-Object { $_.Name -like "*$q*" -or $_.DisplayName -like "*$q*" } | Sort-Object DisplayName)
    foreach($svc in $items){ $line=New-Object System.Windows.Controls.TextBlock; $line.Text="{0} | {1} | {2}" -f $svc.DisplayName,$svc.Name,$svc.Status; $line.Foreground=[System.Windows.Media.Brushes]::LightSteelBlue; $line.Margin="4,4,4,4"; $script:ServicesPanel.Children.Add($line) | Out-Null }
    $script:ServiceStatus.Text="$($items.Count) servisa • samo pregled, bez izmena."
  } catch { $script:ServiceStatus.Text=$_.Exception.Message }
}
$script:RefreshServices.Add_Click({ Refresh-ServiceInventory })
$script:ServiceSearch.Add_TextChanged({ Refresh-ServiceInventory })
function Refresh-AppxInventory {
  $script:AppxPanel.Children.Clear(); $q=[string]$script:AppxSearch.Text
  try { $items=@(Get-AppxPackage | Where-Object { $_.Name -like "*$q*" -or $_.PackageFullName -like "*$q*" } | Sort-Object Name)
    foreach($pkg in $items){ $line=New-Object System.Windows.Controls.TextBlock; $line.Text=("{0} | Version: {1}" -f $pkg.Name,$pkg.Version); $line.Foreground=[System.Windows.Media.Brushes]::LightSteelBlue; $line.Margin="4,4,4,4"; $script:AppxPanel.Children.Add($line) | Out-Null }
    $script:AppxStatus.Text="$($items.Count) paketa • pregled trenutnog korisnika."
  } catch { $script:AppxStatus.Text=$_.Exception.Message }
}
$script:RefreshAppx.Add_Click({ Refresh-AppxInventory })
$script:AppxSearch.Add_TextChanged({ Refresh-AppxInventory })
$script:OpenAppsSettings.Add_Click({ Start-Process "ms-settings:appsfeatures" })
$script:OpenUpdatePage.Add_Click({ Start-Process "ms-settings:windowsupdate" })
$script:OpenUpdateHistory.Add_Click({ Start-Process "ms-settings:windowsupdate-history" })
$script:CheckWingetUpdates.Add_Click({ try { if(-not (Get-Command winget -ErrorAction SilentlyContinue)){throw "winget nije pronađen"}; $script:UpdateOutput.Text=(& winget upgrade 2>&1 | Out-String); Write-Log "Winget update check completed." } catch { $script:UpdateOutput.Text=$_.Exception.Message } })
$script:FixFlushDns.Add_Click({ try { & ipconfig /flushdns | Out-Null; $script:FixOutput.Text="DNS cache flush komanda je izvršena."; Write-Log "DNS cache flushed." } catch { $script:FixOutput.Text=$_.Exception.Message } })
$script:FixNetworkSettings.Add_Click({ Start-Process "ms-settings:network-status" })
$script:FixWindowsUpdate.Add_Click({ Start-Process "ms-settings:windowsupdate" })
$script:FixSfc.Add_Click({ $script:RunSfc.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) })
$script:FixDism.Add_Click({ $script:RunDism.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) })
$script:FixWinget.Add_Click({ try { $cmd=Get-Command winget -ErrorAction Stop; $script:FixOutput.Text=("Path: {0}`nVersion: {1}" -f $cmd.Source,(& winget --version 2>&1 | Out-String)); Write-Log "Winget diagnostics completed." } catch { $script:FixOutput.Text=$_.Exception.Message } })
$script:ScanHardware.Add_Click({ try { $cpu=Get-CimInstance Win32_Processor | Select-Object -First 1; $gpu=Get-CimInstance Win32_VideoController; $os=Get-CimInstance Win32_OperatingSystem; $disks=Get-CimInstance Win32_DiskDrive; $nics=Get-CimInstance Win32_NetworkAdapter | Where-Object { $_.PhysicalAdapter -and $_.NetEnabled }; $out=@("CPU: $($cpu.Name)","RAM: $([math]::Round($os.TotalVisibleMemorySize/1MB,1)) GB"); foreach($g in $gpu){$out+= "GPU: $($g.Name)"}; foreach($d in $disks){$out+= "Disk: $($d.Model) - $([math]::Round($d.Size/1GB,1)) GB"}; foreach($n in $nics){$out+= "Network: $($n.Name)"}; $script:HardwareOutput.Text=$out -join [Environment]::NewLine; Write-Log "Hardware inventory completed." } catch { $script:HardwareOutput.Text=$_.Exception.Message } })
Refresh-ServiceInventory
$script:WorexBackupDir = Join-Path $script:LogDir 'Backups'
New-Item -ItemType Directory -Path $script:WorexBackupDir -Force | Out-Null
function Get-WorexBackupSnapshot {
  $items=@(); foreach($tweak in $script:TweakCatalog){ $exists=$false; $value=$null; $kind=$tweak.Kind; if(Test-Path -LiteralPath $tweak.Path){ try { $key=Get-Item -LiteralPath $tweak.Path -ErrorAction Stop; $kind=$key.GetValueKind($tweak.NameValue).ToString(); $value=Get-ItemPropertyValue -LiteralPath $tweak.Path -Name $tweak.NameValue -ErrorAction Stop; $exists=$true } catch {} }; $items += [pscustomobject]@{Id=$tweak.Id;Path=$tweak.Path;Name=$tweak.NameValue;Exists=$exists;Kind=$kind;Value=$value} }; return $items
}
function Refresh-WorexBackupList {
  $script:BackupList.Items.Clear(); $files=@(Get-ChildItem -LiteralPath $script:WorexBackupDir -Filter '*.json' -File | Sort-Object LastWriteTime -Descending); foreach($file in $files){ try { $data=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json; $item=New-Object System.Windows.Controls.ListBoxItem; $item.Content=('{0} | {1} values | {2}' -f $data.BackupId,@($data.RegistryValues).Count,$file.LastWriteTime); $item.Tag=$file.FullName; $script:BackupList.Items.Add($item) | Out-Null } catch { Write-Log ('Invalid backup: '+$file.Name) } }; $script:BackupStatus.Text=('{0} backup fajlova | {1}' -f $files.Count,$script:WorexBackupDir)
}
$script:CreateWorexBackup.Add_Click({ try { $id='WOREX_'+(Get-Date -Format 'yyyyMMdd_HHmmss'); $data=[pscustomobject]@{Product='WOREX TWEAKS';SchemaVersion=1;BackupId=$id;CreatedAt=(Get-Date).ToString('o');Description='Snapshot of WOREX-supported tweak registry values';RegistryValues=@(Get-WorexBackupSnapshot)}; $path=Join-Path $script:WorexBackupDir ($id+'.json'); $data | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $path -Encoding UTF8; Write-Log ('Backup created: '+$path); Refresh-WorexBackupList; [System.Windows.MessageBox]::Show(('Backup sačuvan: '+$path),'WOREX TWEAKS') | Out-Null } catch { Write-Log ('Backup error: '+$_.Exception.Message); [System.Windows.MessageBox]::Show($_.Exception.Message,'Backup error') | Out-Null } })
$script:RefreshWorexBackups.Add_Click({ Refresh-WorexBackupList })
$script:RestoreWorexBackup.Add_Click({ $selected=$script:BackupList.SelectedItem; if(-not $selected){[System.Windows.MessageBox]::Show('Izaberi backup iz liste.','WOREX TWEAKS')|Out-Null;return}; $confirm=[System.Windows.MessageBox]::Show('Vrati Registry vrednosti iz izabranog backup-a? Preporučljivo je prvo napraviti novi backup.','Potvrda vraćanja','YesNo','Warning'); if($confirm -ne 'Yes'){return}; try { $data=Get-Content -LiteralPath $selected.Tag -Raw | ConvertFrom-Json; if($data.Product -ne 'WOREX TWEAKS' -or $data.SchemaVersion -ne 1){throw 'Nepodržan format backup-a.'}; foreach($entry in @($data.RegistryValues)){ if($entry.Exists){if(-not(Test-Path -LiteralPath $entry.Path)){New-Item -Path $entry.Path -Force|Out-Null}; New-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -PropertyType $entry.Kind -Value $entry.Value -Force|Out-Null} elseif(Test-Path -LiteralPath $entry.Path){Remove-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -ErrorAction SilentlyContinue} }; Write-Log ('Restored backup '+$data.BackupId); Refresh-WorexBackupList; [System.Windows.MessageBox]::Show('Vraćanje je završeno. Neke promene mogu zahtevati odjavu ili restart.','WOREX TWEAKS')|Out-Null } catch { Write-Log ('Restore error: '+$_.Exception.Message); [System.Windows.MessageBox]::Show($_.Exception.Message,'Restore error')|Out-Null } })
$script:ExportWorexBackup.Add_Click({ $selected=$script:BackupList.SelectedItem; if(-not $selected){[System.Windows.MessageBox]::Show('Izaberi backup iz liste.')|Out-Null;return}; $dialog=New-Object Microsoft.Win32.SaveFileDialog; $dialog.Filter='WOREX backup (*.json)|*.json'; $dialog.FileName=[IO.Path]::GetFileName($selected.Tag); if($dialog.ShowDialog()){Copy-Item -LiteralPath $selected.Tag -Destination $dialog.FileName -Force; Write-Log ('Exported backup to '+$dialog.FileName)} })
$script:ImportWorexBackup.Add_Click({ $dialog=New-Object Microsoft.Win32.OpenFileDialog; $dialog.Filter='WOREX backup (*.json)|*.json'; if($dialog.ShowDialog()){try{$data=Get-Content -LiteralPath $dialog.FileName -Raw|ConvertFrom-Json; if($data.Product -ne 'WOREX TWEAKS' -or $data.SchemaVersion -ne 1 -or -not $data.RegistryValues){throw 'Fajl nije validan WOREX backup.'}; $dest=Join-Path $script:WorexBackupDir ([IO.Path]::GetFileName($dialog.FileName)); Copy-Item -LiteralPath $dialog.FileName -Destination $dest -Force; Refresh-WorexBackupList; Write-Log ('Imported backup from '+$dialog.FileName)}catch{[System.Windows.MessageBox]::Show($_.Exception.Message,'Import error')|Out-Null}} })
$script:OpenBackupFolder.Add_Click({ Start-Process explorer.exe $script:WorexBackupDir })
Refresh-WorexBackupList
$script:TweakCatalog = @(
    @{ Id='GameMode'; Name='Enable Windows Game Mode'; Category='Gaming'; Description='Uključuje Windows Game Mode za fokusiranje sistemskih resursa na aktivnu igru.'; Risk='Low'; Path='HKCU:\Software\Microsoft\GameBar'; NameValue='AutoGameModeEnabled'; Kind='DWord'; Value=1 },
    @{ Id='GameDvrOff'; Name='Disable Game DVR capture'; Category='Gaming'; Description='Isključuje pozadinsko Game DVR snimanje. Ne utiče na sve third-party snimače.'; Risk='Low'; Path='HKCU:\System\GameConfigStore'; NameValue='GameDVR_Enabled'; Kind='DWord'; Value=0 },
    @{ Id='TransparencyOff'; Name='Turn off transparency effects'; Category='Appearance'; Description='Isključuje Windows providne efekte radi jednostavnijeg prikaza.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; NameValue='EnableTransparency'; Kind='DWord'; Value=0 },
    @{ Id='MouseAccelOff'; Name='Disable mouse acceleration'; Category='Gaming'; Description='Isključuje Enhance Pointer Precision za doslednije kretanje miša.'; Risk='Low'; Path='HKCU:\Control Panel\Mouse'; NameValue='MouseSpeed'; Kind='String'; Value='0' },
    @{ Id='ShowExtensions'; Name='Show file extensions'; Category='Explorer'; Description='Prikazuje ekstenzije poznatih tipova fajlova u File Explorer-u.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='HideFileExt'; Kind='DWord'; Value=0 },
    @{ Id='DarkApps'; Name='Use dark mode for apps'; Category='Appearance'; Description='Postavlja tamni režim za Windows aplikacije.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; NameValue='AppsUseLightTheme'; Kind='DWord'; Value=0 },
    @{ Id='ShowHiddenFiles'; Name='Show hidden files'; Category='Explorer'; Description='Prikazuje fajlove i foldere označene kao hidden.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='Hidden'; Kind='DWord'; Value=1 },
    @{ Id='LaunchToThisPC'; Name='Open File Explorer to This PC'; Category='Explorer'; Description='Otvara File Explorer na This PC umesto Quick Access.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='LaunchTo'; Kind='DWord'; Value=1 },
    @{ Id='TaskbarEndTask'; Name='Enable End task on taskbar'; Category='Windows'; Description='Dodaje End task opciju u taskbar meni aplikacija, ako je podržano u ovoj verziji Windows-a.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; NameValue='TaskbarEndTask'; Kind='DWord'; Value=1 },
    @{ Id='DisableSearchHighlights'; Name='Disable Search highlights'; Category='Windows'; Description='Isključuje istaknute sadržaje u Windows Search-u.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings'; NameValue='IsDynamicSearchBoxEnabled'; Kind='DWord'; Value=0 },
    @{ Id='TaskbarWidgetsOff'; Name='Hide taskbar Widgets'; Category='Windows'; Description='Isključuje prikaz Widgets dugmeta na taskbaru za trenutnog korisnika.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='TaskbarDa'; Kind='DWord'; Value=0 },
    @{ Id='TaskbarChatOff'; Name='Hide Chat button'; Category='Windows'; Description='Isključuje Chat/Meet Now dugme na taskbaru na sistemima koji podržavaju ovu postavku.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='TaskbarMn'; Kind='DWord'; Value=0 },
    @{ Id='SnapAssistOn'; Name='Enable Snap Assist suggestions'; Category='Appearance'; Description='Uključuje predloge za raspored prozora pri korišćenju Snap funkcija.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='EnableSnapAssistFlyout'; Kind='DWord'; Value=1 },
    @{ Id='MouseTrailsOff'; Name='Disable mouse pointer trails'; Category='Gaming'; Description='Isključuje tragove pokazivača miša.'; Risk='Low'; Path='HKCU:\Control Panel\Mouse'; NameValue='MouseTrails'; Kind='String'; Value='0' },
    @{ Id='GameDvrCaptureOff'; Name='Disable background game capture'; Category='Gaming'; Description='Isključuje pozadinsko Windows snimanje igara za trenutnog korisnika.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; NameValue='AppCaptureEnabled'; Kind='DWord'; Value=0 },
    @{ Id='MenuShowDelay'; Name='Set menu show delay to 100 ms'; Category='Appearance'; Description='Smanjuje čekanje pri otvaranju Windows menija; subjektivna promena odziva.'; Risk='Low'; Path='HKCU:\Control Panel\Desktop'; NameValue='MenuShowDelay'; Kind='String'; Value='100' },
    @{ Id='DisableAeroShake'; Name='Disable title bar window shake'; Category='Appearance'; Description='Sprečava minimizovanje drugih prozora kada se prozor protrese mišem.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='DisallowShaking'; Kind='DWord'; Value=1 },
    @{ Id='DisableLockScreenTips'; Name='Disable lock screen tips'; Category='Privacy'; Description='Isključuje Microsoft savete i promotivne poruke na zaključanom ekranu.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; NameValue='RotatingLockScreenOverlayEnabled'; Kind='DWord'; Value=0 },
    @{ Id='DisableSoftLanding'; Name='Disable Windows welcome experience'; Category='Privacy'; Description='Isključuje automatske predloge i welcome experience poruke nakon ažuriranja.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; NameValue='SoftLandingEnabled'; Kind='DWord'; Value=0 },
    @{ Id='DisableSubscribedContent'; Name='Disable suggested content'; Category='Privacy'; Description='Isključuje deo predloženog sadržaja u Windows podešavanjima i Start meniju.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; NameValue='SubscribedContent-338387Enabled'; Kind='DWord'; Value=0 },
    @{ Id='DisableAppSuggestions'; Name='Disable Start menu app suggestions'; Category='Privacy'; Description='Isključuje predloge aplikacija u Start meniju za trenutnog korisnika.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; NameValue='SystemPaneSuggestionsEnabled'; Kind='DWord'; Value=0 },
    @{ Id='DisableActivityHistory'; Name='Disable activity history publishing'; Category='Privacy'; Description='Isključuje objavljivanje aktivnosti ovog korisnika u Windows activity history.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; NameValue='PublishUserActivities'; Kind='DWord'; Value=0 },
    @{ Id='DisableAppLaunchTracking'; Name='Disable app launch tracking'; Category='Privacy'; Description='Isključuje praćenje pokretanja aplikacija radi personalizacije Start menija.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='Start_TrackProgs'; Kind='DWord'; Value=0 },
    @{ Id='DisableFileSearchCloud'; Name='Limit cloud search in Windows'; Category='Privacy'; Description='Isključuje prikaz cloud sadržaja u Windows Search-u gde je podržano.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; NameValue='BingSearchEnabled'; Kind='DWord'; Value=0 },
    @{ Id='DisableClipboardHistory'; Name='Disable clipboard history'; Category='Privacy'; Description='Isključuje čuvanje istorije clipboard-a za trenutnog korisnika.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Clipboard'; NameValue='EnableClipboardHistory'; Kind='DWord'; Value=0 },
    @{ Id='DisableTaskbarAnimations'; Name='Disable taskbar animations'; Category='Performance'; Description='Isključuje animacije taskbara; vizuelni efekat može biti manje gladak.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='TaskbarAnimations'; Kind='DWord'; Value=0 },
    @{ Id='DisableWindowAnimations'; Name='Disable window minimize and maximize animations'; Category='Performance'; Description='Isključuje animacije minimizovanja i maksimizovanja prozora.'; Risk='Low'; Path='HKCU:\Control Panel\Desktop\WindowMetrics'; NameValue='MinAnimate'; Kind='String'; Value='0' },
    @{ Id='DisableThumbnailCache'; Name='Disable thumbnail cache'; Category='Explorer'; Description='Isključuje čuvanje thumbnail keša; može usporiti prikaz foldera sa slikama.'; Risk='Medium'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='DisableThumbnailCache'; Kind='DWord'; Value=1 },
    @{ Id='ShowFullPathExplorer'; Name='Show full path in Explorer title bar'; Category='Explorer'; Description='Prikazuje punu putanju otvorenog foldera u naslovnoj traci gde je podržano.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\CabinetState'; NameValue='FullPath'; Kind='DWord'; Value=1 },
    @{ Id='SeparateProcessExplorer'; Name='Launch Explorer windows in separate process'; Category='Explorer'; Description='Pokreće Explorer prozore u odvojenom procesu; može povećati potrošnju memorije.'; Risk='Medium'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; NameValue='SeparateProcess'; Kind='DWord'; Value=1 },
    @{ Id='DisableRecentFiles'; Name='Hide recently used files in Quick Access'; Category='Explorer'; Description='Isključuje prikaz nedavno korišćenih fajlova u Quick Access prikazu.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; NameValue='ShowRecent'; Kind='DWord'; Value=0 },
    @{ Id='DisableFrequentFolders'; Name='Hide frequently used folders'; Category='Explorer'; Description='Isključuje prikaz često korišćenih foldera u Quick Access prikazu.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; NameValue='ShowFrequent'; Kind='DWord'; Value=0 },
    @{ Id='DisableSearchWebSuggestions'; Name='Disable web suggestions in Search'; Category='Privacy'; Description='Isključuje web predloge u Windows pretrazi za trenutnog korisnika gde je podržano.'; Risk='Low'; Path='HKCU:\Software\Policies\Microsoft\Windows\Explorer'; NameValue='DisableSearchBoxSuggestions'; Kind='DWord'; Value=1 },
    @{ Id='DisableTailoredExperiences'; Name='Disable tailored experiences'; Category='Privacy'; Description='Isključuje personalizovane savete zasnovane na dijagnostičkim podacima.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; NameValue='TailoredExperiencesWithDiagnosticDataEnabled'; Kind='DWord'; Value=0 },
    @{ Id='DisableAdvertisingId'; Name='Disable advertising ID'; Category='Privacy'; Description='Isključuje korišćenje advertising ID-a za personalizovane oglase za ovog korisnika.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; NameValue='Enabled'; Kind='DWord'; Value=0 },
    @{ Id='DisableFeedbackNotifications'; Name='Disable feedback notifications'; Category='Privacy'; Description='Sprečava Windows da traži povratne informacije kroz obaveštenja gde je podržano.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Siuf\Rules'; NameValue='NumberOfSIUFInPeriod'; Kind='DWord'; Value=0 },
    @{ Id='DisableCortanaSearch'; Name='Disable Cortana search integration'; Category='Privacy'; Description='Isključuje Cortana integraciju u pretrazi na Windows verzijama koje podržavaju ovu postavku.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; NameValue='CortanaConsent'; Kind='DWord'; Value=0 },
    @{ Id='DisableTaskbarBing'; Name='Disable taskbar search web integration'; Category='Privacy'; Description='Ograničava web integraciju Windows Search-a gde je podržano.'; Risk='Low'; Path='HKCU:\Software\Policies\Microsoft\Windows\Windows Search'; NameValue='ConnectedSearchUseWeb'; Kind='DWord'; Value=0 },
    @{ Id='DisableBackgroundApps'; Name='Disable background apps permission'; Category='Windows'; Description='Isključuje pozadinsko izvršavanje podržanih Store aplikacija za trenutnog korisnika.'; Risk='Medium'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; NameValue='GlobalUserDisabled'; Kind='DWord'; Value=1 },
    @{ Id='DisableDeliveryOptimizationPeer'; Name='Disable update sharing with other PCs'; Category='Privacy'; Description='Isključuje peer-to-peer deljenje Windows Update sadržaja.'; Risk='Low'; Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config'; NameValue='DODownloadMode'; Kind='DWord'; Value=0 },
    @{ Id='DisableStickyKeysShortcut'; Name='Disable Sticky Keys shortcut prompt'; Category='Gaming'; Description='Sprečava iskačući Sticky Keys dijalog kada se Shift pritisne više puta.'; Risk='Low'; Path='HKCU:\Control Panel\Accessibility\StickyKeys'; NameValue='Flags'; Kind='String'; Value='506' },
    @{ Id='DisableFilterKeysShortcut'; Name='Disable Filter Keys shortcut prompt'; Category='Gaming'; Description='Sprečava slučajno aktiviranje Filter Keys prečicom.'; Risk='Low'; Path='HKCU:\Control Panel\Accessibility\Keyboard Response'; NameValue='Flags'; Kind='String'; Value='122' },
    @{ Id='DisableToggleKeysShortcut'; Name='Disable Toggle Keys shortcut prompt'; Category='Gaming'; Description='Sprečava slučajno aktiviranje Toggle Keys prečicom.'; Risk='Low'; Path='HKCU:\Control Panel\Accessibility\ToggleKeys'; NameValue='Flags'; Kind='String'; Value='58' },
    @{ Id='DisableMenuAnimations'; Name='Disable menu animations'; Category='Performance'; Description='Smanjuje animacije menija; vizuelni prelazi mogu biti manje glatki.'; Risk='Low'; Path='HKCU:\Control Panel\Desktop'; NameValue='UserPreferencesMask'; Kind='Binary'; Value=[byte[]](0x90,0x12,0x03,0x80,0x10,0x00,0x00,0x00) },
    @{ Id='DisableAutoPlay'; Name='Disable AutoPlay for removable media'; Category='Security'; Description='Sprečava automatsko pokretanje sadržaja sa prenosivih medija.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers'; NameValue='DisableAutoplay'; Kind='DWord'; Value=1 },
    @{ Id='DisableLockScreenCamera'; Name='Disable lock screen camera'; Category='Privacy'; Description='Uklanja pristup kameri sa zaključanog ekrana za trenutnog korisnika.'; Risk='Low'; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'; NameValue='NoLockScreenCamera'; Kind='DWord'; Value=1 },
    @{ Id='DisableLockScreenSlideshow'; Name='Disable lock screen slideshow'; Category='Appearance'; Description='Isključuje slideshow na zaključanom ekranu gde je podržano.'; Risk='Low'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Lock Screen'; NameValue='SlideshowEnabled'; Kind='DWord'; Value=0 }
)
$script:TweakBackupFile = Join-Path $script:LogDir 'tweak-backups.json'
$script:TweakBackups = @{}
if (Test-Path $script:TweakBackupFile) {
    try {
        $rawBackup = Get-Content $script:TweakBackupFile -Raw -ErrorAction Stop
        if ($rawBackup) {
            $loaded = ConvertFrom-Json $rawBackup
            foreach ($property in $loaded.PSObject.Properties) { $script:TweakBackups[$property.Name] = $property.Value }
        }
    } catch { Write-Log "WARNING: Could not load tweak backups - $($_.Exception.Message)" }
}
$script:TweakCheckboxes = @()
function Get-TweakCurrentState {
    param($Tweak)
    try {
        if (-not (Test-Path $Tweak.Path)) { return 'Not configured' }
        $item = Get-ItemProperty -Path $Tweak.Path -Name $Tweak.NameValue -ErrorAction Stop
        $current = $item.($Tweak.NameValue)
        if ([string]$current -eq [string]$Tweak.Value) { return 'Applied' }
        return "Different ($current)"
    } catch { return 'Not configured' }
}
function Save-TweakBackups {
    $script:TweakBackups | ConvertTo-Json -Depth 6 | Set-Content -Path $script:TweakBackupFile -Encoding UTF8
}
function Refresh-TweakCatalog {
    $script:TweaksPanel.Children.Clear()
    $category = [string]$script:TweakCategory.SelectedItem
    $visible = @($script:TweakCatalog | Where-Object { $category -eq 'All categories' -or $_.Category -eq $category })
    $script:TweakCheckboxes = @()
    foreach ($tweak in $visible) {
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Margin = '4,5,4,8'
        $check = New-Object System.Windows.Controls.CheckBox
        $check.Content = "$($tweak.Name)  [$($tweak.Risk)]"
        $check.Tag = $tweak.Id
        $check.Foreground = [System.Windows.Media.Brushes]::White
        $check.FontSize = 14
        $desc = New-Object System.Windows.Controls.TextBlock
        $desc.Text = "$($tweak.Description)  |  Status: $(Get-TweakCurrentState $tweak)"
        $desc.Foreground = [System.Windows.Media.Brushes]::LightSteelBlue
        $desc.TextWrapping = 'Wrap'
        $desc.Margin = '22,2,4,2'
        $row.Children.Add($check) | Out-Null
        $row.Children.Add($desc) | Out-Null
        $script:TweaksPanel.Children.Add($row) | Out-Null
        $script:TweakCheckboxes += $check
    }
    $script:TweakStatus.Text = "$($visible.Count) podešavanja • Backup lokacija: $script:TweakBackupFile"
}
function New-WorexAutomaticBackup {
    param([string]$Reason = 'Before applying tweak')
    $id = 'AUTO_' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff')
    $data = [pscustomobject]@{ Product='WOREX TWEAKS'; SchemaVersion=1; BackupId=$id; CreatedAt=(Get-Date).ToString('o'); Description=$Reason; RegistryValues=@(Get-WorexBackupSnapshot) }
    $path = Join-Path $script:WorexBackupDir ($id + '.json')
    $data | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $path -Encoding UTF8
    Write-Log ('AUTOMATIC BACKUP created: ' + $path)
    return $path
}
function Set-WorexTweak {
    param($Tweak)
    $null = New-WorexAutomaticBackup -Reason ('Before applying: ' + $Tweak.Name)
    if (-not $script:TweakBackups.ContainsKey($Tweak.Id)) {
        $exists = $false
        $oldValue = $null
        if (Test-Path $Tweak.Path) {
            try {
                $oldValue = (Get-ItemProperty -Path $Tweak.Path -Name $Tweak.NameValue -ErrorAction Stop).($Tweak.NameValue)
                $exists = $true
            } catch {}
        }
        $script:TweakBackups[$Tweak.Id] = @{ Path=$Tweak.Path; NameValue=$Tweak.NameValue; Kind=$Tweak.Kind; Exists=$exists; Value=$oldValue }
        Save-TweakBackups
    }
    if (-not (Test-Path $Tweak.Path)) { New-Item -Path $Tweak.Path -Force | Out-Null }
    New-ItemProperty -Path $Tweak.Path -Name $Tweak.NameValue -PropertyType $Tweak.Kind -Value $Tweak.Value -Force | Out-Null
    Write-Log "SUCCESS: Applied tweak $($Tweak.Name)"
}
function Undo-WorexTweak {
    param($Tweak)
    if (-not $script:TweakBackups.ContainsKey($Tweak.Id)) { throw "Nema sačuvanog backup-a za $($Tweak.Name)." }
    $backup = $script:TweakBackups[$Tweak.Id]
    if ($backup.Exists) {
        if (-not (Test-Path $backup.Path)) { New-Item -Path $backup.Path -Force | Out-Null }
        New-ItemProperty -Path $backup.Path -Name $backup.NameValue -PropertyType $backup.Kind -Value $backup.Value -Force | Out-Null
    } else {
        if (Test-Path $backup.Path) { Remove-ItemProperty -Path $backup.Path -Name $backup.NameValue -ErrorAction SilentlyContinue }
    }
    [void]$script:TweakBackups.Remove($Tweak.Id)
    Save-TweakBackups
    Write-Log "SUCCESS: Reverted tweak $($Tweak.Name)"
}
$script:TweakCategory.Items.Add('All categories') | Out-Null
@('Gaming','Appearance','Explorer','Windows','Privacy','Performance','Security') | ForEach-Object { $script:TweakCategory.Items.Add($_) | Out-Null }
$script:TweakCategory.SelectedIndex = 0
@('Custom','Recommended','Minimal','Standard','Gaming','Privacy','Performance','Advanced') | ForEach-Object { $script:TweakPreset.Items.Add($_) | Out-Null }
$script:TweakPreset.SelectedIndex = 0
$script:TweakCategory.Add_SelectionChanged({ Refresh-TweakCatalog })
$script:TweakRefresh.Add_Click({ Refresh-TweakCatalog })
$script:TweakPreset.Add_SelectionChanged({
    $preset = [string]$script:TweakPreset.SelectedItem
    $recommended = @('GameMode','ShowExtensions','TransparencyOff','DarkApps','DisableSearchHighlights','DisableAppSuggestions','DisableSoftLanding','DisableLockScreenTips')
    $gaming = @('GameMode','GameDvrOff','GameDvrCaptureOff','MouseAccelOff','MouseTrailsOff')
    $privacy = @('DisableLockScreenTips','DisableSoftLanding','DisableSubscribedContent','DisableAppSuggestions','DisableActivityHistory','DisableAppLaunchTracking','DisableFileSearchCloud','DisableClipboardHistory','DisableSearchHighlights')
    $performance = @('DisableTaskbarAnimations','DisableWindowAnimations','MenuShowDelay','GameMode')
    $minimal = @('GameMode','ShowExtensions','DarkApps')
    $standard = @('GameMode','GameDvrOff','ShowExtensions','DarkApps','TransparencyOff','DisableSearchHighlights','DisableAppSuggestions','DisableSoftLanding','DisableLockScreenTips')
    foreach ($cb in $script:TweakCheckboxes) {
        $item = $script:TweakCatalog | Where-Object { $_.Id -eq $cb.Tag } | Select-Object -First 1
        $cb.IsChecked = $false
        switch ($preset) {
            'Recommended' { $cb.IsChecked = $item.Id -in $recommended }
            'Minimal'     { $cb.IsChecked = $item.Id -in $minimal }
            'Standard'    { $cb.IsChecked = $item.Id -in $standard }
            'Gaming'      { $cb.IsChecked = $item.Id -in $gaming }
            'Privacy'     { $cb.IsChecked = $item.Category -eq 'Privacy' }
            'Performance' { $cb.IsChecked = $item.Id -in $performance }
            'Advanced'    { $cb.IsChecked = ($item.Risk -eq 'Low' -and $item.Category -in @('Gaming','Appearance','Explorer','Windows','Privacy','Performance')) }
        }
    }
    if ($preset -ne 'Custom') { Write-Log "Tweak preset selected: $preset (review selections before applying)." }
})
$script:ApplyTweaks.Add_Click({
    $ids = @($script:TweakCheckboxes | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    if ($ids.Count -eq 0) { [System.Windows.MessageBox]::Show('Izaberi podešavanja koja želiš da primeniš.', 'WOREX TWEAKS') | Out-Null; return }
    $answer = [System.Windows.MessageBox]::Show("Primeni $($ids.Count) izabranih podešavanja? Prethodne vrednosti biće sačuvane za Undo.", 'Potvrda', 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    foreach ($id in $ids) {
        $tweak = $script:TweakCatalog | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        try { Set-WorexTweak $tweak } catch { Write-Log "ERROR: $($tweak.Name) - $($_.Exception.Message)" }
    }
    Refresh-TweakCatalog
})
$script:UndoTweaks.Add_Click({
    $ids = @($script:TweakCheckboxes | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    if ($ids.Count -eq 0) { [System.Windows.MessageBox]::Show('Izaberi podešavanja koja želiš da vratiš.', 'WOREX TWEAKS') | Out-Null; return }
    $answer = [System.Windows.MessageBox]::Show("Vrati prethodno stanje za $($ids.Count) izabranih podešavanja?", 'Potvrda vraćanja', 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    foreach ($id in $ids) {
        $tweak = $script:TweakCatalog | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        try { Undo-WorexTweak $tweak } catch { Write-Log "ERROR: $($tweak.Name) - $($_.Exception.Message)" }
    }
    Refresh-TweakCatalog
})
Refresh-TweakCatalog

# Debloat: conservative allow-list; removes only selected apps for the current user.
$script:DebloatSafeApps = @(
    @{ Name='Clipchamp'; Pattern='*Clipchamp*'; Category='Media' },
    @{ Name='Microsoft News'; Pattern='*BingNews*'; Category='News & Weather' },
    @{ Name='Microsoft Weather'; Pattern='*BingWeather*'; Category='News & Weather' },
    @{ Name='Get Help'; Pattern='*GetHelp*'; Category='Support' },
    @{ Name='Get Started'; Pattern='*Getstarted*'; Category='Support' },
    @{ Name='Microsoft Solitaire Collection'; Pattern='*SolitaireCollection*'; Category='Games' },
    @{ Name='Feedback Hub'; Pattern='*WindowsFeedbackHub*'; Category='Support' },
    @{ Name='Microsoft Teams (personal)'; Pattern='*MSTeams*'; Category='Communication' }
)
$script:DebloatChecks = @()
function Refresh-DebloatApps {
    if (-not $script:DebloatPanel) { Write-Log 'Debloat panel missing; scan skipped.'; return }
    $script:DebloatPanel.Children.Clear()
    $script:DebloatChecks = @()
    try {
        $packages = @(Get-AppxPackage -ErrorAction Stop)
        $query = if ($script:DebloatSearch) { [string]$script:DebloatSearch.Text } else { '' }
        $category = if ($script:DebloatCategory -and $script:DebloatCategory.SelectedItem) { [string]$script:DebloatCategory.SelectedItem } else { 'All categories' }
        foreach ($safe in $script:DebloatSafeApps) {
            if ($category -ne 'All categories' -and $safe.Category -ne $category) { continue }
            $matches = @($packages | Where-Object { $_.Name -like $safe.Pattern })
            foreach ($pkg in $matches) {
                if ($query -and $safe.Name -notlike "*$query*" -and $pkg.Name -notlike "*$query*" -and $safe.Category -notlike "*$query*") { continue }
                $cb = New-Object System.Windows.Controls.CheckBox
                $cb.Content = "$($safe.Name)  [$($safe.Category)]  —  $($pkg.Name)"
                $cb.Tag = $pkg.PackageFullName
                $cb.Foreground = [System.Windows.Media.Brushes]::White
                $cb.Margin = '6,7,6,7'
                $cb.FontSize = 13
                $script:DebloatPanel.Children.Add($cb) | Out-Null
                $script:DebloatChecks += $cb
            }
        }
        if ($script:DebloatStatus) { $script:DebloatStatus.Text = "$($script:DebloatChecks.Count) opcionalnih aplikacija prikazano • samo trenutni korisnik • sistemske komponente su isključene." }
        Write-Log "Debloat scan completed. Candidates: $($script:DebloatChecks.Count)"
    } catch {
        if ($script:DebloatStatus) { $script:DebloatStatus.Text = "Skeniranje nije uspelo: $($_.Exception.Message)" }
        Write-Log "ERROR: Debloat scan - $($_.Exception.Message)"
    }
}
$script:DebloatCategory.Items.Add('All categories') | Out-Null
@('Media','News & Weather','Support','Games','Communication') | ForEach-Object { $script:DebloatCategory.Items.Add($_) | Out-Null }
$script:DebloatCategory.SelectedIndex = 0
$script:DebloatCategory.Add_SelectionChanged({ Refresh-DebloatApps })
$script:DebloatClearSelection.Add_Click({
    foreach ($cb in $script:DebloatChecks) { $cb.IsChecked = $false }
    $script:DebloatStatus.Text = 'Izbor je očišćen. Nijedna aplikacija nije uklonjena.'
})
if ($script:DebloatRefresh) { $script:DebloatRefresh.Add_Click({ Refresh-DebloatApps }) }
if ($script:DebloatSearch) { $script:DebloatSearch.Add_TextChanged({ Refresh-DebloatApps }) }
if ($script:DebloatSelectSafe) { $script:DebloatSelectSafe.Add_Click({ foreach ($cb in $script:DebloatChecks) { $cb.IsChecked = $true } }) }
if ($script:DebloatOpenSettings) { $script:DebloatOpenSettings.Add_Click({ Start-Process 'ms-settings:appsfeatures' }) }
if ($script:DebloatRemove) { $script:DebloatRemove.Add_Click({
    $selected = @($script:DebloatChecks | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    if ($selected.Count -eq 0) {
        [System.Windows.MessageBox]::Show('Izaberi aplikacije koje želiš da ukloniš.', 'WOREX TWEAKS', 'OK', 'Information') | Out-Null
        return
    }
    $answer = [System.Windows.MessageBox]::Show("Ukloniti $($selected.Count) izabranih aplikacija samo za trenutnog korisnika? Sistemski i framework paketi nisu deo ove liste.", 'Potvrda Debloat', 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    $backupPath = Join-Path $script:LogDir ('debloat-inventory-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
    Get-AppxPackage | Select-Object Name,PackageFullName,PackageFamilyName,Version | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $backupPath -Encoding UTF8
    Write-Log "Debloat inventory saved: $backupPath"
    foreach ($fullName in $selected) {
        try {
            $pkg = Get-AppxPackage | Where-Object { $_.PackageFullName -eq $fullName } | Select-Object -First 1
            if ($pkg) {
                Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
                Write-Log "SUCCESS: Removed Appx package $($pkg.Name) for current user"
            }
        } catch { Write-Log "ERROR: Debloat remove $fullName - $($_.Exception.Message)" }
    }
    Refresh-DebloatApps
    [System.Windows.MessageBox]::Show("Debloat je završen. Inventar pre uklanjanja sačuvan je: $backupPath", 'WOREX TWEAKS', 'OK', 'Information') | Out-Null
}) }
$script:AppCatalog = @(
    @{ Name='Google Chrome'; Id='Google.Chrome'; Category='Browsers' },
    @{ Name='Mozilla Firefox'; Id='Mozilla.Firefox'; Category='Browsers' },
    @{ Name='Brave'; Id='Brave.Brave'; Category='Browsers' },
    @{ Name='Opera'; Id='Opera.Opera'; Category='Browsers' },
    @{ Name='Discord'; Id='Discord.Discord'; Category='Communication' },
    @{ Name='Zoom'; Id='Zoom.Zoom'; Category='Communication' },
    @{ Name='Telegram'; Id='Telegram.TelegramDesktop'; Category='Communication' },
    @{ Name='WhatsApp'; Id='WhatsApp.WhatsApp'; Category='Communication' },
    @{ Name='Steam'; Id='Valve.Steam'; Category='Gaming' },
    @{ Name='Epic Games Launcher'; Id='EpicGames.EpicGamesLauncher'; Category='Gaming' },
    @{ Name='EA app'; Id='ElectronicArts.EADesktop'; Category='Gaming' },
    @{ Name='Ubisoft Connect'; Id='Ubisoft.Connect'; Category='Gaming' },
    @{ Name='GOG Galaxy'; Id='GOG.Galaxy'; Category='Gaming' },
    @{ Name='7-Zip'; Id='7zip.7zip'; Category='Utilities' },
    @{ Name='Everything'; Id='voidtools.Everything'; Category='Utilities' },
    @{ Name='PowerToys'; Id='Microsoft.PowerToys'; Category='Utilities' },
    @{ Name='VLC'; Id='VideoLAN.VLC'; Category='Utilities' },
    @{ Name='ShareX'; Id='ShareX.ShareX'; Category='Utilities' },
    @{ Name='Visual Studio Code'; Id='Microsoft.VisualStudioCode'; Category='Development' },
    @{ Name='Git'; Id='Git.Git'; Category='Development' },
    @{ Name='Python 3.12'; Id='Python.Python.3.12'; Category='Development' },
    @{ Name='Node.js LTS'; Id='OpenJS.NodeJS.LTS'; Category='Development' },
    @{ Name='Docker Desktop'; Id='Docker.DockerDesktop'; Category='Development' },
    @{ Name='OBS Studio'; Id='OBSProject.OBSStudio'; Category='Media & Design' },
    @{ Name='GIMP'; Id='GIMP.GIMP'; Category='Media & Design' },
    @{ Name='Blender'; Id='BlenderFoundation.Blender'; Category='Media & Design' },
    @{ Name='Audacity'; Id='Audacity.Audacity'; Category='Media & Design' }
)
$script:AppCheckboxes = @()

function Refresh-AppCatalog {
    $script:AppsPanel.Children.Clear()
    $query = [string]$script:InstallSearch.Text
    $category = [string]$script:InstallCategory.SelectedItem
    $visible = @($script:AppCatalog | Where-Object {
        ($category -eq 'All categories' -or $_.Category -eq $category) -and
        ($_.Name -like "*$query*" -or $_.Id -like "*$query*")
    })
    $script:AppCheckboxes = @()
    foreach ($app in $visible) {
        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Content = "$($app.Name)  ($($app.Category))"
        $cb.Tag = $app.Id
        $cb.Foreground = [System.Windows.Media.Brushes]::White
        $cb.Margin = '6,5,6,5'
        $cb.FontSize = 13
        $script:AppsPanel.Children.Add($cb) | Out-Null
        $script:AppCheckboxes += $cb
    }
    $script:InstallStatus.Text = "$($visible.Count) aplikacija prikazano • Izaberi programe za instalaciju."
}
$script:InstallCategory.Items.Add('All categories') | Out-Null
@('Browsers','Communication','Gaming','Utilities','Development','Media & Design') | ForEach-Object { $script:InstallCategory.Items.Add($_) | Out-Null }
$script:InstallCategory.SelectedIndex = 0
$script:InstallSearch.Add_TextChanged({ Refresh-AppCatalog })
$script:SelectVisibleApps.Add_Click({
    foreach ($cb in $script:AppCheckboxes) { $cb.IsChecked = $true }
    $script:InstallStatus.Text = "$($script:AppCheckboxes.Count) prikazanih aplikacija označeno."
})
$script:ClearAppSelection.Add_Click({
    foreach ($cb in $script:AppCheckboxes) { $cb.IsChecked = $false }
    $script:InstallStatus.Text = "Izbor je očišćen."
})
$script:InstallCategory.Add_SelectionChanged({ Refresh-AppCatalog })
$script:InstallSelected.Add_Click({
    $selected = @($script:AppCheckboxes | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    if ($selected.Count -eq 0) {
        [System.Windows.MessageBox]::Show('Prvo izaberi bar jednu aplikaciju.', 'WOREX TWEAKS', 'OK', 'Information') | Out-Null
        return
    }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        [System.Windows.MessageBox]::Show('winget nije pronađen. Ažuriraj App Installer iz Microsoft Store-a.', 'WOREX TWEAKS', 'OK', 'Error') | Out-Null
        return
    }
    $answer = [System.Windows.MessageBox]::Show("Instalirati $($selected.Count) izabranih aplikacija?", 'Potvrda instalacije', 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }
    foreach ($packageId in $selected) {
        $script:InstallStatus.Text = "Instaliranje: $packageId"
        Write-Log "START: Install $packageId"
        & winget install --id $packageId --exact --source winget --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -eq 0) { Write-Log "SUCCESS: Install $packageId" }
        else { Write-Log "ERROR: Install $packageId - exit code $LASTEXITCODE" }
    }
    $script:InstallStatus.Text = 'Završeno. Proveri Activity Log za rezultate.'
    [System.Windows.MessageBox]::Show('Instalacioni red je završen. Pogledaj Activity Log za detalje.', 'WOREX TWEAKS', 'OK', 'Information') | Out-Null
})
$script:UpgradeAll.Add_Click({
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw 'winget nije pronađen. Ažuriraj App Installer.' }
    $answer = [System.Windows.MessageBox]::Show('Pokrenuti winget upgrade --all? Pojedine aplikacije mogu zahtevati dodatnu potvrdu.', 'Potvrda ažuriranja', 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }
    Invoke-LoggedAction 'Upgrade all apps' {
        & winget upgrade --all --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0) { throw "winget je završio sa kodom $LASTEXITCODE" }
    }
})
$script:UpgradeSelected.Add_Click({
    $selected = @($script:AppCheckboxes | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    if ($selected.Count -eq 0) { [System.Windows.MessageBox]::Show('Prvo izaberi aplikacije za ažuriranje.','WOREX TWEAKS','OK','Information') | Out-Null; return }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { [System.Windows.MessageBox]::Show('winget nije pronađen.','WOREX TWEAKS','OK','Error') | Out-Null; return }
    $answer = [System.Windows.MessageBox]::Show("Pokušati ažuriranje $($selected.Count) izabranih aplikacija? Winget će preskočiti pakete bez dostupnog update-a.",'Potvrda ažuriranja','YesNo','Question')
    if ($answer -ne 'Yes') { return }
    foreach ($id in $selected) {
        $script:InstallStatus.Text = "Ažuriranje: $id"
        Write-Log "START: Upgrade $id"
        & winget upgrade --id $id --exact --accept-package-agreements --accept-source-agreements --disable-interactivity
        if ($LASTEXITCODE -eq 0) { Write-Log "SUCCESS: Upgrade $id" } else { Write-Log "INFO: Upgrade $id returned $LASTEXITCODE (possibly no update available)" }
    }
    $script:InstallStatus.Text = 'Ažuriranje izabranih aplikacija završeno. Pogledaj Activity Log.'
})
$script:UninstallSelected.Add_Click({
    $selected = @($script:AppCheckboxes | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    if ($selected.Count -eq 0) { [System.Windows.MessageBox]::Show('Prvo izaberi aplikacije za uklanjanje.','WOREX TWEAKS','OK','Information') | Out-Null; return }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { [System.Windows.MessageBox]::Show('winget nije pronađen.','WOREX TWEAKS','OK','Error') | Out-Null; return }
    $answer = [System.Windows.MessageBox]::Show("Ukloniti $($selected.Count) izabranih paketa? Ova radnja će pokrenuti deinstalaciju.",'Potvrda deinstalacije','YesNo','Warning')
    if ($answer -ne 'Yes') { return }
    foreach ($id in $selected) {
        $script:InstallStatus.Text = "Uklanjanje: $id"
        Write-Log "START: Uninstall $id"
        & winget uninstall --id $id --exact --accept-source-agreements --disable-interactivity
        if ($LASTEXITCODE -eq 0) { Write-Log "SUCCESS: Uninstall $id" } else { Write-Log "ERROR: Uninstall $id - exit code $LASTEXITCODE" }
    }
    $script:InstallStatus.Text = 'Deinstalacija završena. Pogledaj Activity Log.'
})
$script:RefreshInstalledApps.Add_Click({
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { $script:InstallStatus.Text = 'winget nije pronađen.'; return }
    $script:InstallStatus.Text = 'Osvežavam listu instaliranih aplikacija...'
    & winget list --disable-interactivity
    $script:InstallStatus.Text = 'Lista instaliranih aplikacija prikazana u PowerShell/Activity Log izlazu.'
})
$script:OpenWingetApps.Add_Click({ Start-Process 'ms-settings:appsfeatures' })
Refresh-AppCatalog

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
$GamingScan.Add_Click({
    try {
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $gpu = @(Get-CimInstance Win32_VideoController)
        $os = Get-CimInstance Win32_OperatingSystem
        $ramTotal = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        $ramFree = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
        $nl = [Environment]::NewLine
        $activePlan = (powercfg /getactivescheme 2>&1 | Out-String).Trim()
        $gpuLines = foreach ($g in $gpu) {
            $driver = if ($g.DriverVersion) { $g.DriverVersion } else { 'N/A' }
            ("GPU: " + $g.Name + $nl + "Driver: " + $driver + $nl + "Resolution: " + $g.CurrentHorizontalResolution + "x" + $g.CurrentVerticalResolution)
        }
        $script:GamingOutput.Text = @(
            "CPU: $($cpu.Name)"
            "Logical processors: $($cpu.NumberOfLogicalProcessors)"
            "RAM: $ramFree GB free / $ramTotal GB total"
            ($gpuLines -join ($nl + $nl))
            "Active power plan: $activePlan"
            "Windows: $($os.Caption) (Build $($os.BuildNumber))"
            ""
            "This scan is read-only. It does not change settings or guarantee FPS gains."
        ) -join $nl
        Write-Log 'Gaming readiness scan completed.'
    } catch {
        $script:GamingOutput.Text = "Scan failed: $($_.Exception.Message)"
        Write-Log "ERROR: Gaming readiness scan - $($_.Exception.Message)"
    }
})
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

function Refresh-StartupInventory {
    if (-not $script:StartupPanel) { return }
    $script:StartupPanel.Children.Clear()
    $items = @()
    $runPaths = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
    )
    foreach ($path in $runPaths) {
        if (Test-Path $path) {
            $props = Get-ItemProperty -Path $path -ErrorAction SilentlyContinue
            foreach ($prop in $props.PSObject.Properties) {
                if ($prop.Name -notlike 'PS*') {
                    $items += [pscustomobject]@{ Name=$prop.Name; Command=[string]$prop.Value; Source=$path }
                }
            }
        }
    }
    $startupFolders = @([Environment]::GetFolderPath('Startup'),[Environment]::GetFolderPath('CommonStartup')) | Select-Object -Unique
    foreach ($folder in $startupFolders) {
        if (Test-Path $folder) {
            Get-ChildItem -LiteralPath $folder -Force -ErrorAction SilentlyContinue | ForEach-Object {
                $items += [pscustomobject]@{ Name=$_.Name; Command=$_.FullName; Source='Startup folder' }
            }
        }
    }
    foreach ($item in ($items | Sort-Object Name -Unique)) {
        $card = New-Object System.Windows.Controls.Border
        $card.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#101C2D')
        $card.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#263F5D')
        $card.BorderThickness = '1'
        $card.CornerRadius = '7'
        $card.Padding = '10'
        $card.Margin = '3,3,3,6'
        $stack = New-Object System.Windows.Controls.StackPanel
        $name = New-Object System.Windows.Controls.TextBlock
        $name.Text = [string]$item.Name
        $name.FontWeight = 'SemiBold'
        $name.Foreground = [System.Windows.Media.Brushes]::White
        $detail = New-Object System.Windows.Controls.TextBlock
        $detail.Text = [string]$item.Command + [Environment]::NewLine + 'Source: ' + [string]$item.Source
        $detail.TextWrapping = 'Wrap'
        $detail.Foreground = [System.Windows.Media.Brushes]::LightSteelBlue
        $detail.FontSize = 11
        $detail.Margin = '0,4,0,0'
        $stack.Children.Add($name) | Out-Null
        $stack.Children.Add($detail) | Out-Null
        $card.Child = $stack
        $script:StartupPanel.Children.Add($card) | Out-Null
    }
    if ($script:StartupStatus) { $script:StartupStatus.Text = "$($items.Count) startup stavki pronađeno • Run registri i Startup folderi." }
    Write-Log "Startup inventory refreshed. Entries: $($items.Count)"
}
if ($script:RefreshStartup) { $script:RefreshStartup.Add_Click({ Refresh-StartupInventory }) }
if ($script:OpenStartupSettings) { $script:OpenStartupSettings.Add_Click({ Start-Process 'ms-settings:startupapps' }) }





# WOREX CLOUD AUTH (Supabase)
$script:WorexSupabaseUrl = 'https://qilfmhkbdplujiaavxvkz.supabase.co'
$script:WorexSupabaseKey = 'sb_publishable_XSTdch4j0ruHjrQoQJAusg_mS7qz_4d'
$script:WorexAuthDir = Join-Path $env:LOCALAPPDATA 'WorexTweaks'
$script:WorexRefreshFile = Join-Path $script:WorexAuthDir 'session.dat'
$script:WorexAuthSession = $null

function Save-WorexRefreshToken {
    param([string]$Token)
    if ([string]::IsNullOrWhiteSpace($Token)) { return }
    $secure = ConvertTo-SecureString $Token -AsPlainText -Force
    $encrypted = ConvertFrom-SecureString $secure
    Set-Content -LiteralPath $script:WorexRefreshFile -Value $encrypted -Encoding UTF8
}

function Remove-WorexSavedSession {
    if (Test-Path -LiteralPath $script:WorexRefreshFile) {
        Remove-Item -LiteralPath $script:WorexRefreshFile -Force -ErrorAction SilentlyContinue
    }
}

function Get-WorexSavedRefreshToken {
    if (-not (Test-Path -LiteralPath $script:WorexRefreshFile)) { return $null }
    try {
        $encrypted = (Get-Content -LiteralPath $script:WorexRefreshFile -Raw).Trim()
        $secure = ConvertTo-SecureString $encrypted
        $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
    } catch {
        Remove-WorexSavedSession
        return $null
    }
}

function Invoke-WorexAuthRequest {
    param([string]$Path, [hashtable]$Body)
    $headers = @{ apikey = $script:WorexSupabaseKey }
    $json = $Body | ConvertTo-Json -Depth 8
    return Invoke-RestMethod -Uri ($script:WorexSupabaseUrl + $Path) -Method Post -Headers $headers -ContentType 'application/json' -Body $json -ErrorAction Stop
}

function Test-WorexSavedSession {
    $refresh = Get-WorexSavedRefreshToken
    if ([string]::IsNullOrWhiteSpace($refresh)) { return $false }
    try {
        $session = Invoke-WorexAuthRequest -Path '/auth/v1/token?grant_type=refresh_token' -Body @{ refresh_token = $refresh }
        if ($session.access_token) {
            $script:WorexAuthSession = $session
            & $saveRefreshToken -Token ([string]$session.refresh_token)
            return $true
        }
    } catch {
        Write-Log "Saved cloud session could not be refreshed: $($_.Exception.Message)"
        Remove-WorexSavedSession
    }
    return $false
}

function Show-WorexLogin {
    if (Test-WorexSavedSession) { return $true }

    [xml]$authXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="WOREX TWEAKS | Account" Height="700" Width="560"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        Background="#080B12" Foreground="#EAF2FF">
  <Grid Margin="0">
   <Grid x:Name="LoginView" Margin="28">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
    <StackPanel Grid.Row="0" HorizontalAlignment="Center" Margin="0,10,0,28">
      <TextBlock Text="WOREX" Foreground="#168BFF" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center"/>
      <TextBlock Text="TWEAKS" Foreground="#EAF2FF" FontSize="19" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,-3,0,0"/>
      <TextBlock Text="YOUR PC. YOUR PERFORMANCE." Foreground="#7895B8" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,8,0,0"/>
    </StackPanel>
    <TextBlock Grid.Row="1" Text="Email address" Foreground="#AFC4DF" FontSize="12" Margin="2,0,0,7"/>
    <TextBox x:Name="AuthEmail" Grid.Row="2" Height="43" FontSize="14" VerticalContentAlignment="Center" Padding="12" Background="#101827" Foreground="#EAF2FF" BorderBrush="#2B4260"/>
    <TextBlock Grid.Row="3" Text="Password" Foreground="#AFC4DF" FontSize="12" Margin="2,17,0,7"/>
    <Grid Grid.Row="4" Height="43">
      <PasswordBox x:Name="AuthPassword" Height="43" FontSize="14" Padding="12,12,78,12" Background="#101827" Foreground="#EAF2FF" BorderBrush="#2B4260"/>
      <TextBox x:Name="AuthPasswordVisible" Height="43" FontSize="14" Padding="12,12,78,12" Background="#101827" Foreground="#EAF2FF" BorderBrush="#2B4260" Visibility="Collapsed" VerticalContentAlignment="Center"/>
      <Button x:Name="TogglePassword" Content="SHOW" Width="66" Height="35" HorizontalAlignment="Right" VerticalAlignment="Center" Panel.ZIndex="20" FontSize="10" Margin="0,0,5,0" Padding="2" Background="#087CFF" Foreground="White" ToolTip="Prikaži/sakrij lozinku"/>
    </Grid>
    <StackPanel Grid.Row="5" Margin="0,15,0,0">
      <CheckBox x:Name="RememberMe" Content="Remember me on this PC" IsChecked="True" Foreground="#AFC4DF" Margin="2,0,0,13"/>
      <Button x:Name="LoginButton" Content="LOG IN" Height="43" FontSize="13" Margin="0,0,0,8"/>
      <Button x:Name="RegisterButton" Content="CREATE ACCOUNT" Height="40" FontSize="12" Background="#17263A" Foreground="#D8E8FF"/>
      <TextBlock x:Name="AuthStatus" Text="Sign in to continue to WOREX TWEAKS." Foreground="#7895B8" TextWrapping="Wrap" TextAlignment="Center" Margin="0,13,0,0" MinHeight="36"/>
    </StackPanel>
    <TextBlock Grid.Row="6" Text="SECURE CLOUD ACCOUNT  •  SUPABASE AUTH" Foreground="#536D8D" FontSize="9" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,14,0,0"/>
  </Grid>
   <Grid x:Name="RegistrationView" Visibility="Collapsed" Margin="42">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
    <StackPanel Grid.Row="0" HorizontalAlignment="Center" Margin="0,10,0,28">
      <TextBlock Text="WOREX" Foreground="#168BFF" FontSize="36" FontWeight="Bold" HorizontalAlignment="Center"/>
      <TextBlock Text="CREATE YOUR ACCOUNT" Foreground="#EAF2FF" FontSize="17" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,0"/>
      <TextBlock Text="Join the WOREX community" Foreground="#7895B8" FontSize="11" HorizontalAlignment="Center" Margin="0,8,0,0"/>
    </StackPanel>
    <TextBlock Grid.Row="1" Text="Full name" Foreground="#AFC4DF" FontSize="12" Margin="2,0,0,7"/>
    <TextBox x:Name="RegFullName" Grid.Row="2" Height="44" FontSize="14" Padding="12" Background="#101827" Foreground="#EAF2FF" BorderBrush="#2B4260" VerticalContentAlignment="Center" ToolTip="Enter your full name"/>
    <TextBlock Grid.Row="3" Text="Email address" Foreground="#AFC4DF" FontSize="12" Margin="2,15,0,7"/>
    <TextBox x:Name="RegEmail" Grid.Row="4" Height="44" FontSize="14" Padding="12" Background="#101827" Foreground="#EAF2FF" BorderBrush="#2B4260" VerticalContentAlignment="Center" ToolTip="Enter your email address"/>
    <StackPanel Grid.Row="5" Margin="0,15,0,0">
      <TextBlock Text="Password (minimum 8 characters)" Foreground="#AFC4DF" FontSize="12" Margin="2,0,0,7"/>
      <Grid Height="44">
        <PasswordBox x:Name="RegPassword" Height="44" FontSize="14" Padding="12,12,78,12" Background="#101827" Foreground="#EAF2FF" BorderBrush="#2B4260"/>
        <TextBox x:Name="RegPasswordVisible" Height="44" FontSize="14" Padding="12,12,78,12" Background="#101827" Foreground="#EAF2FF" BorderBrush="#2B4260" Visibility="Collapsed" VerticalContentAlignment="Center"/>
        <Button x:Name="RegTogglePassword" Content="SHOW" Width="66" Height="35" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,5,0" Background="#087CFF" Foreground="White" FontSize="10"/>
      </Grid>
    </StackPanel>
    <StackPanel Grid.Row="6" Margin="0,18,0,0">
      <Button x:Name="CreateAccountNow" Content="CREATE FREE ACCOUNT" Height="46" FontSize="13" Background="#087CFF" Foreground="White" FontWeight="Bold"/>
      <Button x:Name="BackToLogin" Content="Already have an account?  SIGN IN" Height="40" Margin="0,9,0,0" Background="#17263A" Foreground="#D8E8FF"/>
      <TextBlock x:Name="RegStatus" Text="Enter your details to create a WOREX account." Foreground="#7895B8" TextWrapping="Wrap" TextAlignment="Center" Margin="0,12,0,0" MinHeight="42"/>
    </StackPanel>
    <TextBlock Grid.Row="7" Text="SECURE CLOUD ACCOUNT  •  SUPABASE AUTH" Foreground="#536D8D" FontSize="9" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,12,0,0"/>
   </Grid>
  </Grid>
</Window>
'@
    $reader = New-Object System.Xml.XmlNodeReader $authXaml
    $authWindow = [Windows.Markup.XamlReader]::Load($reader)
    $emailBox = $authWindow.FindName('AuthEmail')
    $passwordBox = $authWindow.FindName('AuthPassword')
    $passwordVisibleBox = $authWindow.FindName('AuthPasswordVisible')
    $togglePasswordButton = $authWindow.FindName('TogglePassword')
    $script:WorexPasswordVisible = $false
    $passwordVisibleBox.Add_TextChanged({
        $passwordBox.Password = $passwordVisibleBox.Text
    }.GetNewClosure())
    $togglePasswordButton.Add_Click({
        if ($script:WorexPasswordVisible) {
            $passwordBox.Password = $passwordVisibleBox.Text
            $passwordVisibleBox.Visibility = 'Collapsed'
            $passwordBox.Visibility = 'Visible'
            $togglePasswordButton.Content = 'SHOW'
            $script:WorexPasswordVisible = $false
        } else {
            $passwordVisibleBox.Text = $passwordBox.Password
            $passwordBox.Visibility = 'Collapsed'
            $passwordVisibleBox.Visibility = 'Visible'
            $togglePasswordButton.Content = 'HIDE'
            $script:WorexPasswordVisible = $true
            $passwordVisibleBox.Focus()
            $passwordVisibleBox.CaretIndex = $passwordVisibleBox.Text.Length
        }
    }.GetNewClosure())
    $rememberBox = $authWindow.FindName('RememberMe')
    $loginButton = $authWindow.FindName('LoginButton')
    $registerButton = $authWindow.FindName('RegisterButton')
    $statusText = $authWindow.FindName('AuthStatus')
    # Capture helper functions before creating event-handler closures.
    $authRequest = ${function:Invoke-WorexAuthRequest}
    $saveRefreshToken = ${function:Save-WorexRefreshToken}
    $removeSavedSession = ${function:Remove-WorexSavedSession}

    $loginButton.Add_Click({
        $email = $emailBox.Text.Trim()
        $password = $passwordBox.Password
        if ([string]::IsNullOrWhiteSpace($email) -or [string]::IsNullOrWhiteSpace($password)) {
            $statusText.Text = 'Unesi email adresu i lozinku.'
            return
        }
        $loginButton.IsEnabled = $false
        $registerButton.IsEnabled = $false
        $statusText.Text = 'Prijavljivanje...'
        try {
            $session = & $authRequest -Path '/auth/v1/token?grant_type=password' -Body @{ email = $email; password = $password }
            if (-not $session.access_token) { throw 'Supabase nije vratio aktivnu sesiju.' }
            $script:WorexAuthSession = $session
            if ($rememberBox.IsChecked) { & $saveRefreshToken -Token ([string]$session.refresh_token) }
            else { & $removeSavedSession }
            $authWindow.DialogResult = $true
        } catch {
            $message = $_.Exception.Message
            if ($_.ErrorDetails.Message) {
                try {
                    $detail = $_.ErrorDetails.Message | ConvertFrom-Json
                    if ($detail.msg) { $message = [string]$detail.msg }
                    elseif ($detail.message) { $message = [string]$detail.message }
                } catch {}
            }
            $statusText.Text = "Login nije uspeo: $message"
            $loginButton.IsEnabled = $true
            $registerButton.IsEnabled = $true
        }
    }.GetNewClosure())

    $loginView = $authWindow.FindName('LoginView')
    $registrationView = $authWindow.FindName('RegistrationView')
    $regFullName = $authWindow.FindName('RegFullName')
    $regEmail = $authWindow.FindName('RegEmail')
    $regPassword = $authWindow.FindName('RegPassword')
    $regPasswordVisible = $authWindow.FindName('RegPasswordVisible')
    $regToggle = $authWindow.FindName('RegTogglePassword')
    $createAccountNow = $authWindow.FindName('CreateAccountNow')
    $backToLogin = $authWindow.FindName('BackToLogin')
    $regStatus = $authWindow.FindName('RegStatus')
    $regPassword.Add_PasswordChanged({ $regPasswordVisible.Text = $regPassword.Password }.GetNewClosure())
    $regPasswordVisible.Add_TextChanged({ $regPassword.Password = $regPasswordVisible.Text }.GetNewClosure())
    $script:WorexRegPasswordVisible = $false
    $registerButton.Add_Click({
        $regEmail.Text = $emailBox.Text.Trim()
        $loginView.Visibility = 'Collapsed'
        $registrationView.Visibility = 'Visible'
        $regStatus.Text = 'Enter your details to create a WOREX account.'
        $regFullName.Focus()
    }.GetNewClosure())
    $backToLogin.Add_Click({
        $registrationView.Visibility = 'Collapsed'
        $loginView.Visibility = 'Visible'
        $statusText.Text = 'Sign in to continue to WOREX TWEAKS.'
        $emailBox.Focus()
    }.GetNewClosure())
    $regToggle.Add_Click({
        if ($script:WorexRegPasswordVisible) {
            $regPassword.Password = $regPasswordVisible.Text
            $regPasswordVisible.Visibility = 'Collapsed'
            $regPassword.Visibility = 'Visible'
            $regToggle.Content = 'SHOW'
            $script:WorexRegPasswordVisible = $false
        } else {
            $regPasswordVisible.Text = $regPassword.Password
            $regPassword.Visibility = 'Collapsed'
            $regPasswordVisible.Visibility = 'Visible'
            $regToggle.Content = 'HIDE'
            $script:WorexRegPasswordVisible = $true
            $regPasswordVisible.Focus()
            $regPasswordVisible.CaretIndex = $regPasswordVisible.Text.Length
        }
    }.GetNewClosure())
    $createAccountNow.Add_Click({
        $name = $regFullName.Text.Trim()
        $mail = $regEmail.Text.Trim()
        $pass = $regPassword.Password
        if ([string]::IsNullOrWhiteSpace($name) -or [string]::IsNullOrWhiteSpace($mail) -or [string]::IsNullOrWhiteSpace($pass)) {
            $regStatus.Text = 'Please fill in your full name, email address and password.'
            return
        }
        if ($pass.Length -lt 8) {
            $regStatus.Text = 'Password must contain at least 8 characters.'
            return
        }
        $createAccountNow.IsEnabled = $false
        $regStatus.Text = 'Creating your WOREX account...'
        try {
            $result = & $authRequest -Path '/auth/v1/signup' -Body @{ email = $mail; password = $pass; data = @{ full_name = $name; name = $name } }
            if ($result.session.access_token) {
                $script:WorexAuthSession = $result.session
                if ($rememberBox.IsChecked) { & $saveRefreshToken -Token ([string]$result.session.refresh_token) }
                $regStatus.Text = 'Account created successfully. Signing you in...'
                $authWindow.DialogResult = $true
            } else {
                $regStatus.Text = 'Account created! Check your email and confirm your address, then return here to sign in.'
            }
        } catch {
            $message = $_.Exception.Message
            if ($_.ErrorDetails.Message) {
                try { $detail = $_.ErrorDetails.Message | ConvertFrom-Json; if ($detail.msg) { $message = [string]$detail.msg } elseif ($detail.message) { $message = [string]$detail.message } } catch {}
            }
            $regStatus.Text = "Registration failed: $message"
        } finally {
            $createAccountNow.IsEnabled = $true
        }
    }.GetNewClosure())

    $null = $authWindow.ShowDialog()
    return ($null -ne $script:WorexAuthSession -and $script:WorexAuthSession.access_token)
}

if (-not (Show-WorexLogin)) {
    Write-Log 'Cloud authentication was not completed; application closed.'
    return
}


Refresh-SystemInfo
Refresh-StartupInventory
Update-WorexPerformance
$script:WorexPerfTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:WorexPerfTimer.Interval = [TimeSpan]::FromSeconds(2)
$script:WorexPerfTimer.Add_Tick({ Update-WorexPerformance })
$script:WorexPerfTimer.Start()
$window.Add_Closed({ if ($script:WorexPerfTimer) { $script:WorexPerfTimer.Stop() } })
Write-Log 'WOREX TWEAKS started.'
$null = $window.ShowDialog()
