# =====================================================================
#  src\Arayuz.ps1 - Esports / Gaming HUD WPF Arayuzu (v3.0)
#  Ozel baslik cubugu (WindowChrome), 4 canli neon HUD temasi (Kizil, Siyan,
#  Zumrut, Amber), sol durum seritli ve vektor ikonlu kartlar, arama/filtre,
#  akilli yedek secici, yeniden baslatma bandi, Benim ayarlarim ve Araclar.
# =====================================================================

try {
    if (-not [OyunAyarlari.Win32]::SetProcessDpiAwarenessContext([IntPtr](-4))) {
        [void][OyunAyarlari.Win32]::SetProcessDPIAware()
    }
} catch {
    try { [void][OyunAyarlari.Win32]::SetProcessDPIAware() } catch {}
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

if (-not $ArayuzTesti -and -not (Test-Yonetici)) {
    [void][System.Windows.MessageBox]::Show('Bu araç yönetici olarak çalışmalı. Lütfen Baslat.cmd ile aç.', 'Oyun Ayarları', 'OK', 'Warning')
    return
}

if (-not $ArayuzTesti) { [void][OyunAyarlari.Win32]::ShowWindow([OyunAyarlari.Win32]::GetConsoleWindow(), 0) }
if (-not $ScriptYolu) { $ScriptYolu = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1' }

[xml]$PencereXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        xmlns:shell="clr-namespace:System.Windows.Shell;assembly=PresentationFramework"
        Title="Oyun ve Gizlilik Ayarları" Width="1180" Height="760" MinWidth="880" MinHeight="560"
        WindowStyle="None" ResizeMode="CanResize" AllowsTransparency="False"
        WindowStartupLocation="CenterScreen" Background="#08090C" Foreground="#F1F5F9"
        FontFamily="Segoe UI" FontSize="13" UseLayoutRounding="True" SnapsToDevicePixels="True">

  <shell:WindowChrome.WindowChrome>
    <shell:WindowChrome CaptionHeight="42" ResizeBorderThickness="6" GlassFrameThickness="0" CornerRadius="0"/>
  </shell:WindowChrome.WindowChrome>

  <Window.Resources>
    <!-- Canli degisen HUD vurgu kaynaklari (varsayilan: Kizil Esports) -->
    <SolidColorBrush x:Key="VurguFirca" Color="#FF4655"/>
    <SolidColorBrush x:Key="VurguHoverFirca" Color="#E03140"/>
    <SolidColorBrush x:Key="VurguParlakFirca" Color="#FF8A94"/>
    <SolidColorBrush x:Key="VurguKoyuFirca" Color="#281116"/>
    <SolidColorBrush x:Key="VurguKenarFirca" Color="#7F1D2B"/>
    <SolidColorBrush x:Key="VurguYaziFirca" Color="#FFFFFF"/>

    <Style x:Key="Dugme" TargetType="Button">
      <Setter Property="Background" Value="#151821"/>
      <Setter Property="BorderBrush" Value="#252B3B"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Foreground" Value="#DCE3EE"/>
      <Setter Property="Padding" Value="13,7"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Kutu" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="#1D2230"/>
                <Setter TargetName="Kutu" Property="BorderBrush" Value="{DynamicResource VurguKenarFirca}"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Kutu" Property="Opacity" Value="0.78"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Kutu" Property="Opacity" Value="0.38"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="BirincilDugme" TargetType="Button">
      <Setter Property="Background" Value="{DynamicResource VurguFirca}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource VurguParlakFirca}"/>
      <Setter Property="Foreground" Value="{DynamicResource VurguYaziFirca}"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Padding" Value="16,7"/>
      <Setter Property="Margin" Value="0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Kutu" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="4" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="{DynamicResource VurguHoverFirca}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Kutu" Property="Opacity" Value="0.82"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Kutu" Property="Opacity" Value="0.38"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="PencereKontrolDugme" TargetType="Button">
      <Setter Property="Width" Value="42"/>
      <Setter Property="Height" Value="38"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="#8E98AB"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Kutu" Background="{TemplateBinding Background}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="#1B202C"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="PencereKapatDugme" TargetType="Button" BasedOn="{StaticResource PencereKontrolDugme}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Kutu" Background="{TemplateBinding Background}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="#DC2626"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="TemaNoktaDugme" TargetType="Button">
      <Setter Property="Width" Value="18"/>
      <Setter Property="Height" Value="18"/>
      <Setter Property="Margin" Value="5,0,0,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Halka" CornerRadius="3" BorderThickness="1.5" BorderBrush="{TemplateBinding BorderBrush}" Padding="2" Background="#0D0F14">
              <Border CornerRadius="2" Background="{TemplateBinding Background}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Halka" Property="BorderBrush" Value="#FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="FiltreDugme" TargetType="Button">
      <Setter Property="Background" Value="#11141B"/>
      <Setter Property="BorderBrush" Value="#212633"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Foreground" Value="#8E98AB"/>
      <Setter Property="FontSize" Value="11.5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="10,5"/>
      <Setter Property="Margin" Value="4,0,0,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Kutu" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Kutu" Property="BorderBrush" Value="{DynamicResource VurguFirca}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Kutu" Property="Opacity" Value="0.38"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="UyariDugme" TargetType="Button" BasedOn="{StaticResource Dugme}">
      <Setter Property="Background" Value="#B45309"/>
      <Setter Property="BorderBrush" Value="#F59E0B"/>
      <Setter Property="Foreground" Value="#FFFBEB"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Padding" Value="12,5"/>
      <Setter Property="Margin" Value="12,0,0,0"/>
    </Style>

    <!-- Taktiksel HUD Anahtar -->
    <Style x:Key="Anahtar" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="VerticalAlignment" Value="Top"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="Yol" Width="38" Height="19" CornerRadius="4" Background="#1D222E" BorderBrush="#2E3648" BorderThickness="1">
              <Border x:Name="Top" Width="13" Height="13" CornerRadius="2.5" Background="#6C768A" HorizontalAlignment="Left" Margin="2,0,0,0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Yol" Property="Background" Value="{DynamicResource VurguKoyuFirca}"/>
                <Setter TargetName="Yol" Property="BorderBrush" Value="{DynamicResource VurguFirca}"/>
                <Setter TargetName="Top" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="Top" Property="Margin" Value="0,0,2,0"/>
                <Setter TargetName="Top" Property="Background" Value="{DynamicResource VurguFirca}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Yol" Property="Opacity" Value="0.38"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="OnayKutusu" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#8E98AB"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
              <Border x:Name="Kutu" Width="16" Height="16" CornerRadius="3" Background="#11141B" BorderBrush="#30384B" BorderThickness="1.2" Margin="0,0,8,0">
                <TextBlock x:Name="Isaret" Text="✓" Foreground="{DynamicResource VurguYaziFirca}" FontSize="11" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
              </Border>
              <ContentPresenter VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="{DynamicResource VurguFirca}"/>
                <Setter TargetName="Kutu" Property="BorderBrush" Value="{DynamicResource VurguParlakFirca}"/>
                <Setter TargetName="Isaret" Property="Visibility" Value="Visible"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Kutu" Property="BorderBrush" Value="{DynamicResource VurguFirca}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.38"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="KartStili" TargetType="Border">
      <Setter Property="Background" Value="#11141C"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="Background" Value="#171B26"/>
        </Trigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="MenuOgesi" TargetType="ListBoxItem">
      <Setter Property="Foreground" Value="#8E98AB"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="Kutu" Background="Transparent" CornerRadius="4" Padding="8,9" Margin="0,1.5">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="4"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border x:Name="Cubuk" Grid.Column="0" Width="3" Height="16" CornerRadius="1.5"
                        Background="{DynamicResource VurguFirca}" Visibility="Collapsed" HorizontalAlignment="Left" VerticalAlignment="Center"/>
                <ContentPresenter Grid.Column="1" Margin="8,0,0,0" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="#151923"/>
                <Setter Property="Foreground" Value="#E2E8F0"/>
              </Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="{DynamicResource VurguKoyuFirca}"/>
                <Setter TargetName="Cubuk" Property="Visibility" Value="Visible"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="BolumBasligi" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#5C667A"/>
      <Setter Property="FontSize" Value="10"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Margin" Value="10,0,0,7"/>
    </Style>

    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="7"/>
      <Setter Property="MinWidth" Value="7"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb"><Border Background="#2A3142" CornerRadius="3" Margin="1,2"/></ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Border x:Name="PencereCerceve" Background="#08090C" BorderBrush="#232836" BorderThickness="1">
    <Grid>
      <Grid.RowDefinitions>
        <RowDefinition Height="2"/>
        <RowDefinition Height="40"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>

      <!-- 2px Neon HUD Ust Vurgu Cizgisi -->
      <Border Grid.Row="0" Background="{DynamicResource VurguFirca}"/>

      <!-- Ozel Modern HUD Baslik Cubugu (PowerShell ikonu yok) -->
      <Border Grid.Row="1" Background="#0D0F14" BorderBrush="#1B1F2B" BorderThickness="0,0,0,1">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center" Margin="14,0,0,0">
            <!-- Ozel Vektor HUD Amblemi -->
            <Border Width="24" Height="24" CornerRadius="4" Background="{DynamicResource VurguKoyuFirca}" BorderBrush="{DynamicResource VurguKenarFirca}" BorderThickness="1" Margin="0,0,10,0">
              <Viewbox Width="15" Height="15">
                <Canvas Width="24" Height="24">
                  <Path Data="M 13,2 L 5,13.5 H 11.5 L 10.5,22 L 19,10.5 H 12.5 Z" Fill="{DynamicResource VurguFirca}"/>
                </Canvas>
              </Viewbox>
            </Border>
            <TextBlock Text="OYUN &amp; GİZLİLİK" FontSize="13.5" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center"/>
            <Border x:Name="SurumRozeti" Background="{DynamicResource VurguKoyuFirca}" BorderBrush="{DynamicResource VurguKenarFirca}" BorderThickness="1"
                    CornerRadius="3" Padding="6,1" Margin="9,0,0,0" VerticalAlignment="Center">
              <TextBlock x:Name="SurumMetni" Text="v3.0" Foreground="{DynamicResource VurguParlakFirca}" FontFamily="Consolas" FontSize="11" FontWeight="Bold"/>
            </Border>
            <Border Width="1" Height="14" Background="#232836" Margin="12,0,12,0" VerticalAlignment="Center"/>
            <Ellipse Width="6" Height="6" Fill="#00E676" VerticalAlignment="Center" Margin="0,0,6,0"/>
            <TextBlock x:Name="HudSistemEtiketi" Foreground="#6C768A" FontFamily="Consolas" FontSize="11" VerticalAlignment="Center"/>
          </StackPanel>

          <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock Text="TEMA" Foreground="#525B6E" FontSize="10" FontWeight="Bold" VerticalAlignment="Center" Margin="0,0,4,0"/>
            <Button x:Name="BtnTemaKizil"  Style="{StaticResource TemaNoktaDugme}" shell:WindowChrome.IsHitTestVisibleInChrome="True" Background="#FF4655" BorderBrush="#2A3040" ToolTip="Esports Kızıl"/>
            <Button x:Name="BtnTemaSiyan"  Style="{StaticResource TemaNoktaDugme}" shell:WindowChrome.IsHitTestVisibleInChrome="True" Background="#00E5FF" BorderBrush="#2A3040" ToolTip="Siber Siyan"/>
            <Button x:Name="BtnTemaZumrut" Style="{StaticResource TemaNoktaDugme}" shell:WindowChrome.IsHitTestVisibleInChrome="True" Background="#00E676" BorderBrush="#2A3040" ToolTip="Taktik Zümrüt"/>
            <Button x:Name="BtnTemaAmber"  Style="{StaticResource TemaNoktaDugme}" shell:WindowChrome.IsHitTestVisibleInChrome="True" Background="#FFB800" BorderBrush="#2A3040" ToolTip="Apex Amber"/>
            <Border Width="1" Height="16" Background="#212633" Margin="12,0,4,0" VerticalAlignment="Center"/>
            <Button x:Name="BtnKucult" Style="{StaticResource PencereKontrolDugme}" shell:WindowChrome.IsHitTestVisibleInChrome="True" Content="─" ToolTip="Küçült"/>
            <Button x:Name="BtnBuyut"  Style="{StaticResource PencereKontrolDugme}" shell:WindowChrome.IsHitTestVisibleInChrome="True" Content="☐" ToolTip="Büyüt / Küçült"/>
            <Button x:Name="BtnKapat"  Style="{StaticResource PencereKapatDugme}"   shell:WindowChrome.IsHitTestVisibleInChrome="True" Content="✕" ToolTip="Kapat"/>
          </StackPanel>
        </Grid>
      </Border>

      <!-- Telemetri & Ozet Seridi -->
      <Border Grid.Row="2" Background="#0A0C10" BorderBrush="#1B1F2B" BorderThickness="0,0,0,1" Padding="18,10">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0" VerticalAlignment="Center">
            <TextBlock x:Name="AltBaslik" Foreground="#7C879B" FontSize="11.5"/>
          </StackPanel>
          <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="0,0,16,0" HorizontalAlignment="Right">
            <TextBlock x:Name="OzetMetni" FontFamily="Consolas" FontSize="12.5" FontWeight="Bold" Foreground="#F1F5F9" HorizontalAlignment="Right" Text="Durum kontrol ediliyor…"/>
            <ProgressBar x:Name="OzetCubugu" Width="180" Height="4" Minimum="0" Maximum="100" Value="0" Margin="0,5,0,0"
                         Foreground="#00E676" Background="#191D28" BorderThickness="0"/>
          </StackPanel>
          <Button x:Name="BtnKontrol" Grid.Column="2" Style="{StaticResource Dugme}" Margin="0" VerticalAlignment="Center" Content="↻  Kontrol et"/>
        </Grid>
      </Border>

      <!-- Orta: Kenar menu, Arama+Kartlar / Sayfalar, Sag Ayrinti -->
      <Grid Grid.Row="3">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="192"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="320"/>
        </Grid.ColumnDefinitions>

        <!-- Sol kenar menu -->
        <Border Grid.Column="0" Background="#0D0F14" BorderBrush="#1B1F2B" BorderThickness="0,0,1,0" Padding="10,14">
          <DockPanel>
            <TextBlock DockPanel.Dock="Top" Style="{StaticResource BolumBasligi}" Text="HIZLI ERİŞİM"/>
            <ListBox x:Name="ProfilGirisi" DockPanel.Dock="Top" Background="Transparent" BorderThickness="0"
                     ItemContainerStyle="{StaticResource MenuOgesi}" Margin="0,0,0,12"
                     ScrollViewer.HorizontalScrollBarVisibility="Disabled">
              <ListBoxItem>
                <StackPanel Orientation="Horizontal">
                  <TextBlock Text="★" Foreground="#FFB800" Margin="0,0,8,0"/>
                  <TextBlock Text="Benim ayarlarım"/>
                </StackPanel>
              </ListBoxItem>
              <ListBoxItem x:Name="AraclarGirisi">
                <StackPanel Orientation="Horizontal">
                  <TextBlock Text="⚙" Foreground="{DynamicResource VurguParlakFirca}" Margin="0,0,8,0"/>
                  <TextBlock Text="Araçlar"/>
                </StackPanel>
              </ListBoxItem>
            </ListBox>
            <Border DockPanel.Dock="Top" Height="1" Background="#1A1F2B" Margin="6,0,6,12"/>
            <TextBlock DockPanel.Dock="Top" Style="{StaticResource BolumBasligi}" Text="KATEGORİLER"/>
            <Border DockPanel.Dock="Bottom" Background="#0A0C10" BorderBrush="#1B1F2B" BorderThickness="1" CornerRadius="4" Padding="10,7" Margin="2,10,2,0">
              <StackPanel Orientation="Horizontal">
                <Ellipse Width="6" Height="6" Fill="{DynamicResource VurguFirca}" VerticalAlignment="Center" Margin="0,0,7,0"/>
                <TextBlock x:Name="YedekSayacMetni" Text="Yedekleme aktif" Foreground="#6C768A" FontFamily="Consolas" FontSize="10.5"/>
              </StackPanel>
            </Border>
            <ListBox x:Name="KategoriListesi" Background="Transparent" BorderThickness="0"
                     ItemContainerStyle="{StaticResource MenuOgesi}"
                     ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
          </DockPanel>
        </Border>

        <!-- Orta sutun: Arama/Filtre cubugu + Kart alani -->
        <Grid Grid.Column="1" Background="#08090C">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>

          <Border x:Name="AramaCubugu" Grid.Row="0" Background="#0B0D12" BorderBrush="#1B1F2B" BorderThickness="0,0,0,1" Padding="14,9">
            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
              </Grid.ColumnDefinitions>
              <Border Grid.Column="0" Background="#06070A" BorderBrush="#212633" BorderThickness="1" CornerRadius="4" Padding="10,0,6,0" Height="30">
                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                  </Grid.ColumnDefinitions>
                  <TextBlock Grid.Column="0" Text="⌕" Foreground="#5C667A" FontSize="14" VerticalAlignment="Center" Margin="0,0,7,0"/>
                  <TextBlock x:Name="AramaYerTutucu" Grid.Column="1" Text="Grup veya ayar ara…" Foreground="#495264" FontSize="12"
                             VerticalAlignment="Center" IsHitTestVisible="False"/>
                  <TextBox x:Name="AramaKutusu" Grid.Column="1" Background="Transparent" Foreground="#F1F5F9" CaretBrush="{DynamicResource VurguFirca}"
                           BorderThickness="0" VerticalContentAlignment="Center" FontSize="12"/>
                  <Button x:Name="BtnAramaTemizle" Grid.Column="2" Content="✕" Visibility="Collapsed" Cursor="Hand"
                          Background="Transparent" BorderThickness="0" Foreground="#64748B" FontSize="11" Padding="6,2"/>
                </Grid>
              </Border>
              <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center" Margin="8,0,0,0">
                <Button x:Name="FiltreTumu" Style="{StaticResource FiltreDugme}" Content="Tümü"/>
                <Button x:Name="FiltreEksik" Style="{StaticResource FiltreDugme}" Content="Eksikler"/>
                <Button x:Name="FiltreSecili" Style="{StaticResource FiltreDugme}" Content="Seçililer"/>
                <Button x:Name="BtnGorunumModu" Style="{StaticResource FiltreDugme}" Margin="8,0,0,0" Content="☰ Liste" ToolTip="Kart / Kompakt Liste görünümünü değiştir"/>
                <TextBlock x:Name="KartSayacMetni" Foreground="#5C667A" FontFamily="Consolas" FontSize="11" VerticalAlignment="Center" Margin="10,0,2,0"/>
              </StackPanel>
            </Grid>
          </Border>

          <ScrollViewer x:Name="KartKaydirici" Grid.Row="1" HorizontalScrollBarVisibility="Disabled"
                        VerticalScrollBarVisibility="Auto" Padding="14,14,6,4">
            <WrapPanel x:Name="KartKabi"/>
          </ScrollViewer>
        </Grid>

        <!-- Benim ayarlarim sayfasi -->
        <ScrollViewer x:Name="ProfilSayfasi" Grid.Column="1" Grid.ColumnSpan="2" Visibility="Collapsed" Background="#08090C"
                      VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="34,26,24,20">
          <StackPanel MaxWidth="780" HorizontalAlignment="Left">
            <TextBlock Text="Benim ayarlarım" FontSize="22" FontWeight="Bold" Foreground="#F8FAFC"/>
            <TextBlock Foreground="#8E98AB" TextWrapping="Wrap" Margin="0,6,0,20" LineHeight="19"
                       Text="Kendi bilgisayarında uygulanmış her ayar tek tek bu profile kaydedilir. Başka bir bilgisayarda tek tuşla yalnız bunlar uygulanır; profilde olmayan ayarlara (ör. bilerek kapalı tuttukların) dokunulmaz. Uygulamadan önce yedek alınır, Geri al ile dönülebilir."/>
            <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="0">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="4"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border Grid.Column="0" Background="{DynamicResource VurguFirca}" CornerRadius="5,0,0,5"/>
                <StackPanel Grid.Column="1" Margin="20,18">
                  <TextBlock x:Name="ProfilBilgi" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                  <TextBlock x:Name="ProfilDurum" Foreground="#8E98AB" FontFamily="Consolas" FontSize="12" Margin="0,5,0,0"/>
                  <TextBlock x:Name="ProfilEksikler" Foreground="#FFB800" FontSize="12.5" LineHeight="19" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/>
                  <WrapPanel Margin="0,16,0,0">
                    <Button x:Name="BtnProfilUygula" Style="{StaticResource BirincilDugme}" Padding="20,10" FontSize="13.5" Margin="0,0,10,6" Content="Benim ayarlarımı uygula"/>
                    <Button x:Name="BtnProfilYenile" Style="{StaticResource Dugme}" Padding="16,10" Margin="0,0,0,6" Content="Bu bilgisayardan profili yenile"/>
                  </WrapPanel>
                </StackPanel>
              </Grid>
            </Border>
            <TextBlock Style="{StaticResource BolumBasligi}" Margin="0,24,0,8" Text="PROFİLDEKİ AYARLAR"/>
            <Border Background="#0D0F14" BorderBrush="#1E2330" BorderThickness="1" CornerRadius="5" Padding="18,14">
              <TextBlock x:Name="ProfilGrupOzeti" Foreground="#CBD5E1" LineHeight="22" TextWrapping="Wrap"/>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- Araclar sayfasi -->
        <ScrollViewer x:Name="AraclarSayfasi" Grid.Column="1" Grid.ColumnSpan="2" Visibility="Collapsed" Background="#08090C"
                      VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="34,26,24,20">
          <StackPanel MaxWidth="860" HorizontalAlignment="Left">
            <TextBlock Text="Araçlar &amp; Sağlık Denetimi" FontSize="22" FontWeight="Bold" Foreground="#F8FAFC"/>
            <TextBlock Foreground="#8E98AB" TextWrapping="Wrap" Margin="0,6,0,20" LineHeight="19"
                       Text="Sistemi değiştirmeden gecikme ve donanım darboğazlarını tarayan tanılama araçları, DNS/Ping ölçümleri ve tek tuşla bakım işlemleri."/>

            <!-- 1. Sistem & Gecikme Saglik Denetimi -->
            <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Margin="0,0,0,14">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="4"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border Grid.Column="0" Background="{DynamicResource VurguFirca}" CornerRadius="5,0,0,5"/>
                <StackPanel Grid.Column="1" Margin="20,16">
                  <DockPanel>
                    <Button x:Name="BtnSaglikTara" DockPanel.Dock="Right" Style="{StaticResource BirincilDugme}" Padding="18,9" VerticalAlignment="Top" Content="Sistemi tara"/>
                    <StackPanel Margin="0,0,16,0">
                      <TextBlock Text="Sistem &amp; gecikme sağlık denetimi" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                      <TextBlock x:Name="SaglikOzetMetni" Foreground="#8E98AB" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="18"
                                 Text="11 noktalı salt okunur denetim: Monitör Hz/VRR tavanı, GPU PCIe/ReBAR, RAM, SSD doluluk &amp; SMART, CPU/zamanlayıcı, ağ RSC/IRQ, son 7 gün WHEA/TDR, PCI MSI, GameInput/SysMain, Pagefile ve HVCI."/>
                    </StackPanel>
                  </DockPanel>
                  <StackPanel x:Name="SaglikSonucListesi" Margin="0,12,0,0"/>
                </StackPanel>
              </Grid>
            </Border>

            <!-- 2. DNS Hiz Testi -->
            <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="20,16" Margin="0,0,0,14">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnDnsOlc" DockPanel.Dock="Right" Style="{StaticResource BirincilDugme}" Padding="20,9" VerticalAlignment="Top" Content="Ölç"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="DNS hız testi" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                    <TextBlock x:Name="DnsModMetni" Foreground="#8E98AB" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="18"/>
                  </StackPanel>
                </DockPanel>
                <StackPanel x:Name="DnsSonucListesi" Margin="0,12,0,0"/>
                <TextBlock x:Name="DnsOneriMetni" TextWrapping="Wrap" Margin="0,10,0,0" Foreground="#CBD5E1" LineHeight="19"/>
                <DockPanel Margin="0,10,0,0">
                  <Button x:Name="BtnDnsUygula" DockPanel.Dock="Right" Style="{StaticResource BirincilDugme}" Margin="8,0,0,0" VerticalAlignment="Top" Visibility="Collapsed" Content="Uygula"/>
                  <Button x:Name="BtnDnsKopyala" DockPanel.Dock="Right" Style="{StaticResource Dugme}" Margin="8,0,0,0" VerticalAlignment="Top" Visibility="Collapsed" Content="Kopyala"/>
                  <TextBox x:Name="DnsOneriKomutu" IsReadOnly="True" Background="#06070A" Foreground="Gainsboro" BorderBrush="#212633" BorderThickness="1"
                           FontFamily="Consolas" FontSize="12" Padding="8,6" TextWrapping="Wrap" Visibility="Collapsed"/>
                </DockPanel>
              </StackPanel>
            </Border>

            <!-- 3. Ping & Jitter Testi -->
            <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="20,16" Margin="0,0,0,14">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnPingOlc" DockPanel.Dock="Right" Style="{StaticResource Dugme}" Margin="0" Padding="18,9" VerticalAlignment="Top" Content="Ping ölç"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Ping &amp; Jitter kararlılık testi" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                    <TextBlock x:Name="PingOzetMetni" Foreground="#8E98AB" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="18"
                               Text="Cloudflare (1.1.1.1) ve Google (8.8.8.8) sunucularına 15'er ICMP paketi göndererek min/ort/maks gecikme, jitter ve paket kaybını ölçer."/>
                  </StackPanel>
                </DockPanel>
                <StackPanel x:Name="PingSonucListesi" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>

            <!-- 4. Disk Alani Rontgeni (v3.2, salt okunur) -->
            <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="20,16" Margin="0,0,0,14">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnDiskAnaliz" DockPanel.Dock="Right" Style="{StaticResource Dugme}" Margin="0" Padding="18,9" VerticalAlignment="Top" Content="Diski tara"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Disk alanı röntgeni (salt okunur)" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                    <TextBlock x:Name="DiskOzetMetni" Foreground="#8E98AB" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="18"
                               Text="Sistem diskindeki temizlenebilir önbellekleri (Temp, Windows Update, Shader Cache, NVIDIA paketleri) ve en çok yer kaplayan büyük klasörleri analiz eder."/>
                  </StackPanel>
                </DockPanel>
                <StackPanel x:Name="DiskSonucListesi" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>

            <!-- 5. Surucu Deposu (DriverStore) Temizleyici (v3.3) -->
            <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="20,16">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Top">
                    <Button x:Name="BtnSurucuTara" Style="{StaticResource Dugme}" Margin="0" Padding="16,9" Content="Sürücüleri tara"/>
                    <Button x:Name="BtnSurucuTemizle" Style="{StaticResource BirincilDugme}" Margin="8,0,0,0" Padding="16,9" Visibility="Collapsed" Content="Eskileri temizle"/>
                  </StackPanel>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Sürücü deposu (DriverStore) temizleyici" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                    <TextBlock x:Name="SurucuOzetMetni" Foreground="#8E98AB" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="18"
                               Text="Windows DriverStore içindeki eski/kopya üçüncü parti sürücüleri (özellikle biriken eski NVIDIA/AMD/Intel paketlerini) tarar. Yalnız aktif donanıma bağlı olmayan ve daha yeni sürümü kurulu eski kopyaları zorlamasız (pnputil) temizler."/>
                  </StackPanel>
                </DockPanel>
                <StackPanel x:Name="SurucuSonucListesi" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>

            <TextBlock Style="{StaticResource BolumBasligi}" Margin="0,24,0,10" Text="BAKIM İŞLEMLERİ"/>
            <UniformGrid Columns="2">
              <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="18,14" Margin="0,0,12,12">
                <DockPanel>
                  <Button x:Name="BtnOnarSistem" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,12,0,0" Content="Sistem dosyalarını onar"/>
                  <StackPanel>
                    <TextBlock Text="Sistem dosyası onarımı" FontWeight="SemiBold" Foreground="#F8FAFC"/>
                    <TextBlock Foreground="#8E98AB" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="DISM bileşen deposunu, ardından SFC sistem dosyalarını denetleyip onarır. 10-30 dakika sürer."/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="18,14" Margin="0,0,12,12">
                <DockPanel>
                  <Button x:Name="BtnOnarPerf" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,12,0,0" Content="Performans sayacı ve WMI onarımı"/>
                  <StackPanel>
                    <TextBlock Text="Performans sayaçları ve WMI" FontWeight="SemiBold" Foreground="#F8FAFC"/>
                    <TextBlock Foreground="#8E98AB" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Görev Yöneticisi'nde boş görünen CPU / disk grafikleri ve izleme araçlarının hataları için sayaçları yeniden oluşturur."/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="18,14" Margin="0,0,12,12">
                <DockPanel>
                  <Button x:Name="BtnSaat" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,12,0,0" Content="Saati eşitle"/>
                  <StackPanel>
                    <TextBlock Text="Saat eşitleme" FontWeight="SemiBold" Foreground="#F8FAFC"/>
                    <TextBlock Foreground="#8E98AB" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Zaman servisini geçici olarak başlatıp saati eşitler, sonra servisi eski haline bırakır. Zaman sunucusu ayarı değişmez."/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="18,14" Margin="0,0,12,12">
                <DockPanel>
                  <Button x:Name="BtnTemizleGecici" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,12,0,0" Content="Geçici dosyaları temizle"/>
                  <StackPanel>
                    <TextBlock Text="Geçici dosya temizliği" FontWeight="SemiBold" Foreground="#F8FAFC"/>
                    <TextBlock Foreground="#8E98AB" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Temp, Windows\Temp ve çökme dökümleri silinir; kullanımdaki dosyalar atlanır. Geri alınamaz."/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="18,14" Margin="0,0,12,12">
                <DockPanel>
                  <Button x:Name="BtnTemizleShader" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,12,0,0" Content="Shader önbelleğini temizle"/>
                  <StackPanel>
                    <TextBlock Text="Shader önbelleği temizliği" FontWeight="SemiBold" Foreground="#F8FAFC"/>
                    <TextBlock Foreground="#8E98AB" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="DirectX (D3DSCache), NVIDIA (DXCache/GLCache) ve AMD shader önbelleklerini temizler. Oyun güncellemesi sonrası takılmalara iyi gelir."/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Background="#11141C" BorderBrush="#212633" BorderThickness="1" CornerRadius="5" Padding="18,14" Margin="0,0,12,12">
                <DockPanel>
                  <Button x:Name="BtnDnsOnbellek" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,12,0,0" Content="DNS önbelleğini temizle"/>
                  <StackPanel>
                    <TextBlock Text="DNS önbelleği" FontWeight="SemiBold" Foreground="#F8FAFC"/>
                    <TextBlock Foreground="#8E98AB" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Bir site eski adrese gidiyor ya da açılmıyorsa Windows'un DNS önbelleğini temizler."/>
                  </StackPanel>
                </DockPanel>
              </Border>
            </UniformGrid>
          </StackPanel>
        </ScrollViewer>

        <!-- Sag ayrinti paneli -->
        <Border x:Name="AyrintiPaneli" Grid.Column="2" Background="#0D0F14" BorderBrush="#1B1F2B" BorderThickness="1,0,0,0" Padding="18,16">
          <DockPanel>
            <StackPanel DockPanel.Dock="Top">
              <TextBlock x:Name="AyrintiBaslik" FontSize="15.5" FontWeight="Bold" Foreground="#F8FAFC" TextWrapping="Wrap" Text="Bir kart seç"/>
              <StackPanel x:Name="AyrintiMetaSatiri" Orientation="Horizontal" Margin="0,7,0,0" Visibility="Collapsed">
                <Border x:Name="AyrintiRozetKutu" CornerRadius="3" Padding="7,1.5" Margin="0,0,8,0" Visibility="Collapsed">
                  <TextBlock x:Name="AyrintiRozetMetni" FontSize="10.5" FontWeight="Bold"/>
                </Border>
                <TextBlock x:Name="AyrintiSayac" Foreground="#7C879B" FontFamily="Consolas" FontSize="11.5" VerticalAlignment="Center"/>
              </StackPanel>
              <TextBlock x:Name="AyrintiAciklama" Foreground="#8E98AB" FontSize="12.2" TextWrapping="Wrap" Margin="0,10,0,14" LineHeight="18.5"
                         Text="Bir karta tıklayınca grubun ne yaptığı ve içindeki ayarların durumu burada görünür."/>
              <Border Height="1" Background="#1B1F2B" Margin="0,0,0,12"/>
              <TextBlock Style="{StaticResource BolumBasligi}" Margin="0,0,0,8" Text="AYARLAR"/>
            </StackPanel>
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel x:Name="AyrintiOgeler"/>
            </ScrollViewer>
          </DockPanel>
        </Border>
      </Grid>

      <!-- Yeniden baslatma gerekli bandi -->
      <Border x:Name="YenidenBaslatBand" Grid.Row="4" Visibility="Collapsed" Background="#251A0A" BorderBrush="#854D0E" BorderThickness="0,1,0,0" Padding="18,9">
        <DockPanel>
          <Button x:Name="BtnYenidenBaslatKapat" DockPanel.Dock="Right" Content="✕" Cursor="Hand" Margin="10,0,0,0"
                  Background="Transparent" BorderThickness="0" Foreground="#FCD34D" FontSize="12" Padding="6,2"/>
          <Button x:Name="BtnYenidenBaslat" DockPanel.Dock="Right" Style="{StaticResource UyariDugme}" Content="Şimdi yeniden başlat"/>
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock Text="⚠" Foreground="#FFB800" FontSize="14" Margin="0,0,9,0" VerticalAlignment="Center"/>
            <TextBlock x:Name="YenidenBaslatMetni" Foreground="#FEF3C7" FontSize="12.5" VerticalAlignment="Center" TextWrapping="Wrap"
                       Text="Uygulanan bazı ayarların tam geçerli olması için bilgisayarı yeniden başlatman gerekiyor."/>
          </StackPanel>
        </DockPanel>
      </Border>

      <!-- Alt arac cubugu -->
      <Border Grid.Row="5" Background="#0D0F14" BorderBrush="#1B1F2B" BorderThickness="0,1,0,0" Padding="18,11">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel x:Name="SecimDugmeleri" Orientation="Horizontal">
            <Button x:Name="BtnVarsayilan" Style="{StaticResource Dugme}" Content="Varsayılan"/>
            <Button x:Name="BtnTumu" Style="{StaticResource Dugme}" Content="Tümü"/>
            <Button x:Name="BtnTemizle" Style="{StaticResource Dugme}" Content="Temizle"/>
          </StackPanel>
          <StackPanel Grid.Column="2" Orientation="Horizontal">
            <CheckBox x:Name="ChkGeriYukleme" Style="{StaticResource OnayKutusu}" IsChecked="True" Margin="0,0,16,0"
                      Content="Önce geri yükleme noktası oluştur"/>
            <Button x:Name="BtnGeriAl" Style="{StaticResource Dugme}" Content="Geri al"/>
            <Button x:Name="BtnUygula" Style="{StaticResource BirincilDugme}" Content="Seçilenleri uygula"/>
          </StackPanel>
        </Grid>
      </Border>

      <!-- Kayit ve ilerleme -->
      <Grid Grid.Row="6" Background="#06070A">
        <Expander x:Name="LogAlani" Header="Kayıt" IsExpanded="False" Foreground="#7C879B" Margin="18,5,18,5">
          <RichTextBox x:Name="LogKutusu" Height="170" IsReadOnly="True" Background="#040507" Foreground="Gainsboro"
                       BorderBrush="#1B1F2B" BorderThickness="1" FontFamily="Consolas" FontSize="12" Margin="0,6,0,2" Padding="8"
                       VerticalScrollBarVisibility="Auto"/>
        </Expander>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,8,18,0">
          <TextBlock x:Name="DurumMetni" Foreground="#6C768A" FontFamily="Consolas" FontSize="11.5" Margin="0,0,10,0" Text="Hazır."/>
          <ProgressBar x:Name="Ilerleme" Width="150" Height="4" IsIndeterminate="True" Visibility="Collapsed"
                       Foreground="{DynamicResource VurguFirca}" Background="#191D28" BorderThickness="0" VerticalAlignment="Center"/>
        </StackPanel>
      </Grid>
    </Grid>
  </Border>
</Window>
'@

$pencere = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $PencereXaml))
$pencere.Title = "Oyun ve Gizlilik Ayarları  v$($script:Surum)"

foreach ($ad in 'PencereCerceve','SurumMetni','HudSistemEtiketi','AltBaslik','OzetMetni','OzetCubugu','BtnKontrol',
                'BtnTemaKizil','BtnTemaSiyan','BtnTemaZumrut','BtnTemaAmber','BtnKucult','BtnBuyut','BtnKapat','YedekSayacMetni',
                'KategoriListesi','KartKaydirici','KartKabi',
                'AramaCubugu','AramaKutusu','AramaYerTutucu','BtnAramaTemizle','FiltreTumu','FiltreEksik','FiltreSecili','BtnGorunumModu','KartSayacMetni',
                'AyrintiBaslik','AyrintiAciklama','AyrintiOgeler','AyrintiMetaSatiri','AyrintiRozetKutu','AyrintiRozetMetni','AyrintiSayac',
                'YenidenBaslatBand','YenidenBaslatMetni','BtnYenidenBaslat','BtnYenidenBaslatKapat',
                'BtnVarsayilan','BtnTumu','BtnTemizle','ChkGeriYukleme','BtnGeriAl','BtnUygula',
                'LogAlani','LogKutusu','DurumMetni','Ilerleme','ProfilGirisi','ProfilSayfasi','ProfilBilgi','ProfilDurum',
                'ProfilGrupOzeti','ProfilEksikler','BtnProfilUygula','BtnProfilYenile','SecimDugmeleri','AyrintiPaneli',
                'AraclarGirisi','AraclarSayfasi','DnsModMetni','DnsSonucListesi','DnsOneriMetni','DnsOneriKomutu','BtnDnsOlc',
                'BtnDnsKopyala','BtnDnsUygula','BtnSaglikTara','SaglikOzetMetni','SaglikSonucListesi',
                'BtnPingOlc','PingOzetMetni','PingSonucListesi','BtnDiskAnaliz','DiskOzetMetni','DiskSonucListesi',
                'BtnSurucuTara','BtnSurucuTemizle','SurucuOzetMetni','SurucuSonucListesi',
                'BtnOnarSistem','BtnOnarPerf','BtnSaat','BtnTemizleGecici','BtnTemizleShader','BtnDnsOnbellek') {
    Set-Variable -Name $ad -Value $pencere.FindName($ad)
}
$SurumMetni.Text = "v$($script:Surum)"
$HudSistemEtiketi.Text = "$env:COMPUTERNAME"
$AltBaslik.Text = "Her uygulamadan önce eski değerler Yedekler klasörüne JSON olarak kaydedilir"

# Pencere buyutuldugunde cerceve tasmasi olmasin
$pencere.Add_StateChanged({
    if ($pencere.WindowState -eq 'Maximized') {
        $PencereCerceve.Padding = New-Object Windows.Thickness(7)
        $PencereCerceve.BorderThickness = New-Object Windows.Thickness(0)
        $BtnBuyut.Content = '❐'
    } else {
        $PencereCerceve.Padding = New-Object Windows.Thickness(0)
        $PencereCerceve.BorderThickness = New-Object Windows.Thickness(1)
        $BtnBuyut.Content = '☐'
    }
})
$BtnKucult.Add_Click({ $pencere.WindowState = 'Minimized' })
$BtnBuyut.Add_Click({ $pencere.WindowState = $(if ($pencere.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' }) })
$BtnKapat.Add_Click({ $pencere.Close() })

# ---------------------------------------------------------------------
#  4 Canli Neon HUD Temasi (Kizil, Siyan, Zumrut, Amber)
# ---------------------------------------------------------------------
$script:Firca = New-Object Windows.Media.BrushConverter
$script:TemaDosyasi = Join-Path $env:LOCALAPPDATA 'OyunAyarlari\tema.txt'
$script:HudTemalari = @{
    'Kizil'  = @{ Vurgu = '#FF4655'; Hover = '#E03140'; Parlak = '#FF8A94'; Koyu = '#281116'; Kenar = '#7F1D2B'; Yazi = '#FFFFFF' }
    'Siyan'  = @{ Vurgu = '#00E5FF'; Hover = '#00B8D4'; Parlak = '#80F2FF'; Koyu = '#0C242C'; Kenar = '#0E6B7D'; Yazi = '#07090D' }
    'Zumrut' = @{ Vurgu = '#00E676'; Hover = '#00C853'; Parlak = '#69F0AE'; Koyu = '#0C2419'; Kenar = '#146B43'; Yazi = '#07090D' }
    'Amber'  = @{ Vurgu = '#FFB800'; Hover = '#E0A100'; Parlak = '#FFD566'; Koyu = '#29200A'; Kenar = '#7A5908'; Yazi = '#07090D' }
}
$script:AktifTema = 'Kizil'

function Uygula-Tema([string]$Ad, [bool]$Kaydet = $true) {
    if (-not $script:HudTemalari.ContainsKey($Ad)) { $Ad = 'Kizil' }
    $script:AktifTema = $Ad
    $t = $script:HudTemalari[$Ad]
    $pencere.Resources['VurguFirca']       = $script:Firca.ConvertFromString($t.Vurgu)
    $pencere.Resources['VurguHoverFirca']  = $script:Firca.ConvertFromString($t.Hover)
    $pencere.Resources['VurguParlakFirca'] = $script:Firca.ConvertFromString($t.Parlak)
    $pencere.Resources['VurguKoyuFirca']   = $script:Firca.ConvertFromString($t.Koyu)
    $pencere.Resources['VurguKenarFirca']  = $script:Firca.ConvertFromString($t.Kenar)
    $pencere.Resources['VurguYaziFirca']   = $script:Firca.ConvertFromString($t.Yazi)

    $noktalar = @{ Kizil = $BtnTemaKizil; Siyan = $BtnTemaSiyan; Zumrut = $BtnTemaZumrut; Amber = $BtnTemaAmber }
    foreach ($kv in $noktalar.GetEnumerator()) {
        $kv.Value.BorderBrush = $script:Firca.ConvertFromString($(if ($kv.Key -eq $Ad) { '#FFFFFF' } else { '#262C3B' }))
    }
    if (Get-Command Guncelle-FiltreStili -ErrorAction SilentlyContinue) { Guncelle-FiltreStili }
    if ($KartKabi) {
        foreach ($c in $KartKabi.Children) {
            if ($c -is [Windows.Controls.Border] -and $c.Tag -and $c.Tag -eq $script:SeciliKart) {
                $c.BorderBrush = $pencere.Resources['VurguFirca']
            }
        }
    }
    if ($Kaydet -and -not $ArayuzTesti) {
        try {
            $dir = Split-Path -Parent $script:TemaDosyasi
            if (-not (Test-Path -LiteralPath $dir)) { New-Item $dir -ItemType Directory -Force | Out-Null }
            Set-Content -LiteralPath $script:TemaDosyasi -Value $Ad -Encoding ASCII
        } catch {}
    }
}

$BtnTemaKizil.Add_Click({ Uygula-Tema 'Kizil' })
$BtnTemaSiyan.Add_Click({ Uygula-Tema 'Siyan' })
$BtnTemaZumrut.Add_Click({ Uygula-Tema 'Zumrut' })
$BtnTemaAmber.Add_Click({ Uygula-Tema 'Amber' })

# ---------------------------------------------------------------------
#  Durum, kategori ikonlari, filtre, cizim ve log
# ---------------------------------------------------------------------
$script:Secili = @{}
foreach ($g in $Gruplar) { $script:Secili[$g.Id] = [bool]$g.Varsayilan }
$script:SonDurum = @{}
$script:SeciliKart = $null
$script:Kilitli = $false
$script:AramaMetni = ''
$script:AktifFiltre = 'Tumu'
$script:GorunumModu = 'Kart'
$script:GrupHaritasi = @{}
foreach ($g in $Gruplar) { $script:GrupHaritasi[$g.Id] = $g }

$script:GrupKategorisi = @{}
foreach ($kat in $Kategoriler) {
    foreach ($id in $kat.Idler) { $script:GrupKategorisi[$id] = $kat.Ad }
}

# Kategoriye ozel vektor ikonlar (24x24 Viewbox)
$KategoriIkonlari = @{
    'Gizlilik'           = @{ Path = 'M 12,3 L 5,6 V 11.5 C 5,16.2 8,19.9 12,21 C 16,19.9 19,16.2 19,11.5 V 6 Z'; Renk = '#A78BFA' }
    'Oyun ve gecikme'    = @{ Path = 'M 13,2.5 L 5.5,13 H 12 L 11,21.5 L 18.5,11 H 12 Z'; Renk = '#FF6B78' }
    'Ağ'                 = @{ Path = 'M 2.5,12 H 6.5 L 9.5,5 L 14,19 L 17,12 H 21.5'; Renk = '#38BDF8' }
    'Sistem'             = @{ Path = 'M 7,7 H 17 V 17 H 7 Z M 10,10 H 14 V 14 H 10 Z M 9,3 V 7 M 15,3 V 7 M 9,17 V 21 M 15,17 V 21 M 3,9 H 7 M 3,15 H 7 M 17,9 H 21 M 17,15 H 21'; Renk = '#34D399' }
    'İleri ve tercihler' = @{ Path = 'M 4,7 H 20 M 4,12 H 20 M 4,17 H 20 M 9,5 V 9 M 15,10 V 14 M 11,15 V 19'; Renk = '#FBBF24' }
}

$Renkler = @{ Yesil = '#00E676'; Sari = '#FFB800'; Kirmizi = '#FF4655'; Gri = '#6C768A'; SeritBos = '#262D3D'; KartKenar = '#1F2432' }

$LogKutusu.Document.Blocks.Clear()
$script:LogParagraf = New-Object Windows.Documents.Paragraph
$script:LogParagraf.Margin = New-Object Windows.Thickness(0)
$LogKutusu.Document.Blocks.Add($script:LogParagraf)
$LogKutusu.Document.PagePadding = New-Object Windows.Thickness(0)
$script:LogYazici = {
    param($Metin, $RenkAdi)
    $run = New-Object Windows.Documents.Run($Metin)
    try { $run.Foreground = $script:Firca.ConvertFromString($RenkAdi) } catch {}
    $script:LogParagraf.Inlines.Add($run)
    $script:LogParagraf.Inlines.Add((New-Object Windows.Documents.LineBreak))
    $LogKutusu.ScrollToEnd()
}

[void]$KategoriListesi.Items.Add('Tümü')
foreach ($kat in $Kategoriler) { [void]$KategoriListesi.Items.Add($kat.Ad) }

function Kac([string]$s) { [Security.SecurityElement]::Escape($s) }

function Kisa-Ozet([string]$Aciklama) {
    $ilk = ($Aciklama -split '(?<=\.)\s', 2)[0].Trim()
    if ($ilk.Length -gt 88) { $ilk = $ilk.Substring(0, 87).TrimEnd() + '…' }
    return $ilk
}

function Kart-DurumBilgisi([string]$Id) {
    $d = $script:SonDurum[$Id]
    if ($null -eq $d)          { return @{ Metin = 'Kontrol edilmedi';     Renk = $Renkler.Gri;   Serit = $Renkler.SeritBos } }
    if ($d.Toplam -eq 0)       { return @{ Metin = 'bu bilgisayarda yok';  Renk = $Renkler.Gri;   Serit = $Renkler.SeritBos } }
    if ($d.Tamam -eq $d.Toplam){ return @{ Metin = "$($d.Tamam)/$($d.Toplam) uygulanmış"; Renk = $Renkler.Yesil; Serit = $Renkler.Yesil } }
    return @{ Metin = "$($d.Tamam)/$($d.Toplam) uygulanmış"; Renk = $Renkler.Sari; Serit = $Renkler.Sari }
}

$RozetRenkleri = @{
    'riskli'     = @{ Yazi = '#FF8A94'; Zemin = '#2B1217'; Kenar = '#7F1D2B' }
    'ölçülmemiş' = @{ Yazi = '#FFD566'; Zemin = '#29200A'; Kenar = '#7A5908' }
    'tercih'     = @{ Yazi = '#93C5FD'; Zemin = '#121F33'; Kenar = '#1E3A5F' }
}

function Guncelle-YedekSayaci {
    try {
        $n = @(Al-YedekListesi $YedekKlasoru).Count
        $YedekSayacMetni.Text = if ($n -gt 0) { "$n yedek kayıtlı" } else { 'Yedekleme aktif' }
    } catch { $YedekSayacMetni.Text = 'Yedekleme aktif' }
}

function Guncelle-FiltreStili {
    $t = $script:HudTemalari[$script:AktifTema]
    $harita = @{ Tumu = $FiltreTumu; Eksik = $FiltreEksik; Secili = $FiltreSecili }
    foreach ($kv in $harita.GetEnumerator()) {
        $aktif = ($kv.Key -eq $script:AktifFiltre)
        $kv.Value.Background  = $script:Firca.ConvertFromString($(if ($aktif) { $t.Koyu } else { '#11141B' }))
        $kv.Value.BorderBrush = $script:Firca.ConvertFromString($(if ($aktif) { $t.Vurgu } else { '#212633' }))
        $kv.Value.Foreground  = $script:Firca.ConvertFromString($(if ($aktif) { '#FFFFFF' } else { '#8E98AB' }))
    }
}

function Grup-AramaEslesir($Grup, [string]$Sorgu) {
    if ([string]::IsNullOrWhiteSpace($Sorgu)) { return $true }
    $cmp = [StringComparison]::CurrentCultureIgnoreCase
    if ($Grup.Ad.IndexOf($Sorgu, $cmp) -ge 0) { return $true }
    if ($Grup.Aciklama.IndexOf($Sorgu, $cmp) -ge 0) { return $true }
    foreach ($o in $Grup.Ogeler) {
        if ((Oge-Etiketi $o).IndexOf($Sorgu, $cmp) -ge 0) { return $true }
    }
    return $false
}

function Yeni-Kart($Grup) {
    $db = Kart-DurumBilgisi $Grup.Id
    $rozet = Al-Rozet $Grup.Id
    $rozetXaml = ''
    if ($rozet) {
        $rr = $RozetRenkleri[$rozet]
        $rozetXaml = "<Border DockPanel.Dock='Right' Background='$($rr.Zemin)' BorderBrush='$($rr.Kenar)' BorderThickness='1' CornerRadius='3' Padding='6,1' VerticalAlignment='Center'><TextBlock Text='$(Kac $rozet)' Foreground='$($rr.Yazi)' FontSize='10' FontWeight='Bold'/></Border>"
    }
    $katAdi = $script:GrupKategorisi[$Grup.Id]
    $ikon = if ($katAdi -and $KategoriIkonlari.ContainsKey($katAdi)) { $KategoriIkonlari[$katAdi] } else { $KategoriIkonlari['Sistem'] }
    $seciliMi = ($script:SeciliKart -eq $Grup.Id)
    $t = $script:HudTemalari[$script:AktifTema]
    $kenar = if ($seciliMi) { $t.Vurgu } else { $Renkler.KartKenar }
    $kalin = if ($seciliMi) { '1.5' } else { '1' }

    if ($script:GorunumModu -eq 'Liste') {
        $satirGen = if ($KartKaydirici -and $KartKaydirici.ActualWidth -gt 320) { [Math]::Max(300, [int]($KartKaydirici.ActualWidth - 32)) } else { 596 }
        $xaml = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="$satirGen" MinHeight="42" Margin="0,0,0,6"
        CornerRadius="4" BorderBrush="$kenar" BorderThickness="$kalin" Cursor="Hand" ClipToBounds="True">
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="4"/>
      <ColumnDefinition Width="Auto"/>
      <ColumnDefinition Width="*"/>
      <ColumnDefinition Width="Auto"/>
      <ColumnDefinition Width="Auto"/>
      <ColumnDefinition Width="Auto"/>
    </Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="$($db.Serit)" CornerRadius="3,0,0,3"/>
    <Border Grid.Column="1" Width="22" Height="22" CornerRadius="4" Background="#191D28" BorderBrush="#252B3B" BorderThickness="1" VerticalAlignment="Center" Margin="10,0,9,0">
      <Viewbox Width="12" Height="12">
        <Canvas Width="24" Height="24">
          <Path Data="$($ikon.Path)" Stroke="$($ikon.Renk)" StrokeThickness="2.1" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
      </Viewbox>
    </Border>
    <TextBlock Grid.Column="2" Text="$(Kac $Grup.Ad)" FontSize="12.8" FontWeight="SemiBold" Foreground="#F1F5F9" TextTrimming="CharacterEllipsis" VerticalAlignment="Center" Margin="0,0,10,0"/>
    <StackPanel Grid.Column="3" Orientation="Horizontal" VerticalAlignment="Center" Margin="0,0,10,0">
      <Ellipse Width="6" Height="6" Fill="$($db.Renk)" VerticalAlignment="Center" Margin="0,0,6,0"/>
      <TextBlock Name="KartDurum" Text="$(Kac $db.Metin)" Foreground="$($db.Renk)" FontFamily="Consolas" FontSize="11" FontWeight="Bold" VerticalAlignment="Center"/>
    </StackPanel>
    <DockPanel Grid.Column="4" VerticalAlignment="Center" Margin="0,0,10,0">$rozetXaml</DockPanel>
    <CheckBox Name="KartAnahtar" Grid.Column="5" VerticalAlignment="Center" Margin="0,0,12,0"/>
  </Grid>
</Border>
"@
    } else {
        $xaml = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="292" MinHeight="134" Margin="0,0,12,12"
        CornerRadius="5" BorderBrush="$kenar" BorderThickness="$kalin" Cursor="Hand" ClipToBounds="True">
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="4"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <!-- Sol durum renk seridi -->
    <Border Grid.Column="0" Background="$($db.Serit)" CornerRadius="4,0,0,4"/>
    <Grid Grid.Column="1" Margin="13,12,13,11">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <!-- Kategori vektor ikonu -->
      <Border Grid.Column="0" Width="24" Height="24" CornerRadius="4" Background="#191D28" BorderBrush="#252B3B" BorderThickness="1" VerticalAlignment="Top" Margin="0,0,9,0">
        <Viewbox Width="13" Height="13">
          <Canvas Width="24" Height="24">
            <Path Data="$($ikon.Path)" Stroke="$($ikon.Renk)" StrokeThickness="2.1" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
          </Canvas>
        </Viewbox>
      </Border>
      <TextBlock Grid.Column="1" Text="$(Kac $Grup.Ad)" FontSize="13.2" FontWeight="SemiBold" Foreground="#F1F5F9" TextWrapping="Wrap" VerticalAlignment="Center" Margin="0,0,8,0"/>
      <CheckBox Name="KartAnahtar" Grid.Column="2"/>
      <TextBlock Grid.Row="1" Grid.ColumnSpan="3" Text="$(Kac (Kisa-Ozet $Grup.Aciklama))" Foreground="#818B9E" FontSize="11.5"
                 TextWrapping="Wrap" MaxHeight="34" VerticalAlignment="Top" TextTrimming="CharacterEllipsis" LineHeight="16.5" Margin="0,8,0,0"/>
      <Border Grid.Row="2" Grid.ColumnSpan="3" Height="1" Background="#1D2230" Margin="0,9,0,8"/>
      <DockPanel Grid.Row="3" Grid.ColumnSpan="3">
        $rozetXaml
        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
          <Ellipse Width="6" Height="6" Fill="$($db.Renk)" VerticalAlignment="Center" Margin="0,0,7,0"/>
          <TextBlock Name="KartDurum" Text="$(Kac $db.Metin)" Foreground="$($db.Renk)" FontFamily="Consolas" FontSize="11.5" FontWeight="Bold" VerticalAlignment="Center"/>
        </StackPanel>
      </DockPanel>
    </Grid>
  </Grid>
</Border>
"@
    }
    $kart = [Windows.Markup.XamlReader]::Parse($xaml)
    $kart.Style = $pencere.Resources['KartStili']
    $kart.Tag = $Grup.Id
    $anahtar = $kart.FindName('KartAnahtar')
    $anahtar.Style = $pencere.Resources['Anahtar']
    $anahtar.Tag = $Grup.Id
    $anahtar.IsChecked = [bool]$script:Secili[$Grup.Id]
    $anahtar.IsEnabled = -not $script:Kilitli
    $anahtar.ToolTip = 'Uygulanacaklara ekle / çıkar'
    $anahtar.Add_Click({
        $script:Secili[$this.Tag] = [bool]$this.IsChecked
        if ($script:AktifFiltre -eq 'Secili') { Ciz-Kartlar ([string]$KategoriListesi.SelectedItem) }
    })
    $kart.Add_MouseLeftButtonUp({ Goster-Ayrinti $this.Tag })
    return $kart
}

function Ciz-Kartlar([string]$KategoriAdi) {
    $KartKabi.Children.Clear()
    $idler = if ($KategoriAdi -eq 'Tümü' -or -not $KategoriAdi) { @($Kategoriler | ForEach-Object { $_.Idler }) }
             else { @(($Kategoriler | Where-Object { $_.Ad -eq $KategoriAdi }).Idler) }
    $toplamKat = 0; $gorunen = 0
    $sorgu = $script:AramaMetni.Trim()
    foreach ($id in $idler) {
        if (-not $script:GrupHaritasi.ContainsKey($id)) { continue }
        $toplamKat++
        $g = $script:GrupHaritasi[$id]
        if ($sorgu -and -not (Grup-AramaEslesir $g $sorgu)) { continue }
        if ($script:AktifFiltre -eq 'Eksik') {
            $d = $script:SonDurum[$id]
            if ($null -eq $d -or $d.Toplam -eq 0 -or $d.Tamam -ge $d.Toplam) { continue }
        } elseif ($script:AktifFiltre -eq 'Secili') {
            if (-not [bool]$script:Secili[$id]) { continue }
        }
        [void]$KartKabi.Children.Add((Yeni-Kart $g))
        $gorunen++
    }
    $KartSayacMetni.Text = if ($gorunen -eq $toplamKat) { "$toplamKat kart" } else { "$gorunen / $toplamKat" }
    if ($gorunen -eq 0 -and ($sorgu -or $script:AktifFiltre -ne 'Tumu')) {
        $bos = New-Object Windows.Controls.TextBlock
        $bos.Text = 'Bu arama veya filtreyle eşleşen ayar kartı bulunamadı.'
        $bos.Foreground = $script:Firca.ConvertFromString('#5C667A')
        $bos.Margin = New-Object Windows.Thickness(6, 18, 6, 6)
        $bos.FontSize = 13
        [void]$KartKabi.Children.Add($bos)
    }
}

function Goster-Ayrinti([string]$Id) {
    $g = $script:GrupHaritasi[$Id]
    if (-not $g) { return }
    $script:SeciliKart = $Id
    $t = $script:HudTemalari[$script:AktifTema]
    foreach ($c in $KartKabi.Children) {
        if (-not $c.Tag) { continue }
        $sec = ($c.Tag -eq $Id)
        $c.BorderBrush = $script:Firca.ConvertFromString($(if ($sec) { $t.Vurgu } else { $Renkler.KartKenar }))
        $c.BorderThickness = New-Object Windows.Thickness($(if ($sec) { 1.5 } else { 1 }))
    }
    $AyrintiBaslik.Text = $g.Ad
    $rozet = Al-Rozet $Id
    $d = $script:SonDurum[$Id]
    $AyrintiMetaSatiri.Visibility = 'Visible'
    if ($rozet) {
        $rr = $RozetRenkleri[$rozet]
        $AyrintiRozetKutu.Background = $script:Firca.ConvertFromString($rr.Zemin)
        $AyrintiRozetKutu.BorderBrush = $script:Firca.ConvertFromString($rr.Kenar)
        $AyrintiRozetKutu.BorderThickness = New-Object Windows.Thickness(1)
        $AyrintiRozetMetni.Text = $rozet
        $AyrintiRozetMetni.Foreground = $script:Firca.ConvertFromString($rr.Yazi)
        $AyrintiRozetKutu.Visibility = 'Visible'
    } else {
        $AyrintiRozetKutu.Visibility = 'Collapsed'
    }
    $AyrintiSayac.Text = if ($null -eq $d) { 'Kontrol edilmedi' } elseif ($d.Toplam -eq 0) { 'Bu bilgisayarda yok' } else { "$($d.Tamam)/$($d.Toplam) uygulanmış" }
    $ek = if ($g.Varsayilan) { 'Varsayılan olarak seçili.' } else { 'İsteğe bağlı: varsayılan olarak seçili değil.' }
    $AyrintiAciklama.Text = "$($g.Aciklama)`n`n$ek"
    $AyrintiOgeler.Children.Clear()
    if ($null -eq $d -or $d.Toplam -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock
        $tb.Text = if ($null -eq $d) { 'Kontrol edilmedi' } else { 'Bu bilgisayarda uygulanacak bir ayar yok.' }
        $tb.Foreground = $script:Firca.ConvertFromString($Renkler.Gri)
        [void]$AyrintiOgeler.Children.Add($tb)
        return
    }
    foreach ($o in $d.Ogeler) {
        $tb = New-Object Windows.Controls.TextBlock
        $detayEk = ''
        if (($o.PSObject.Properties.Name -contains 'Detay') -and -not [string]::IsNullOrWhiteSpace($o.Detay)) {
            $detayEk = "  · $($o.Detay)"
        }
        $tb.Text = $(if ($o.Durum) { '✓  ' } else { '○  ' }) + $o.Etiket + $detayEk
        $tb.TextWrapping = 'Wrap'; $tb.FontSize = 12.2; $tb.Margin = New-Object Windows.Thickness(0, 3, 0, 3)
        $tb.Foreground = $script:Firca.ConvertFromString($(if ($o.Durum) { '#69F0AE' } else { $Renkler.Sari }))
        [void]$AyrintiOgeler.Children.Add($tb)
    }
}

function Guncelle-Ozet {
    $gecerli = @($script:SonDurum.Values | Where-Object { $_.Toplam -gt 0 })
    if ($script:SonDurum.Count -eq 0) { $OzetMetni.Text = 'Durum kontrol ediliyor…'; $OzetCubugu.Value = 0; return }
    $tamam = ($gecerli | Measure-Object Tamam -Sum).Sum
    $toplam = ($gecerli | Measure-Object Toplam -Sum).Sum
    if (-not $toplam) { $OzetMetni.Text = 'Uygulanacak ayar yok'; $OzetCubugu.Value = 0; return }
    $yuzde = [int][Math]::Round(100.0 * $tamam / $toplam)
    $OzetMetni.Text = "%$yuzde uygulanmış · $($toplam - $tamam) eksik"
    $OzetCubugu.Value = $yuzde
    $OzetCubugu.Foreground = $script:Firca.ConvertFromString($(if ($yuzde -ge 80) { '#00E676' } elseif ($yuzde -ge 45) { '#00E5FF' } else { '#FFB800' }))
}

# Kayitli tema tercihini yukle
$kayitliTema = 'Kizil'
if (-not $ArayuzTesti -and (Test-Path -LiteralPath $script:TemaDosyasi)) {
    try {
        $okunan = (Get-Content -LiteralPath $script:TemaDosyasi -Raw -ErrorAction Stop).Trim()
        if ($script:HudTemalari.ContainsKey($okunan)) { $kayitliTema = $okunan }
    } catch {}
}
Uygula-Tema $kayitliTema $false
Guncelle-YedekSayaci
$KategoriListesi.SelectedIndex = 0
Ciz-Kartlar 'Tümü'

# ---------------------------------------------------------------------
#  Arka plan calistirici (UI is parcacigini kilitlemeden calisir)
# ---------------------------------------------------------------------
$script:AktifIslem = $null
$script:Zamanlayici = New-Object Windows.Threading.DispatcherTimer
$script:Zamanlayici.Interval = [TimeSpan]::FromMilliseconds(50)

function Kilitle([bool]$k, [string]$Durum = 'Hazır.') {
    $script:Kilitli = $k
    foreach ($b in $BtnUygula, $BtnKontrol, $BtnGeriAl, $BtnVarsayilan, $BtnTumu, $BtnTemizle, $ChkGeriYukleme,
                   $BtnProfilUygula, $BtnProfilYenile, $BtnDnsOlc, $BtnDnsUygula, $BtnSaglikTara, $BtnPingOlc, $BtnDiskAnaliz,
                   $BtnSurucuTara, $BtnSurucuTemizle,
                   $BtnOnarSistem, $BtnOnarPerf, $BtnSaat, $BtnTemizleGecici, $BtnTemizleShader, $BtnDnsOnbellek,
                   $AramaKutusu, $FiltreTumu, $FiltreEksik, $FiltreSecili, $BtnGorunumModu) {
        if ($b) { $b.IsEnabled = -not $k }
    }
    foreach ($c in $KartKabi.Children) {
        $an = if ($c -is [Windows.FrameworkElement]) { $c.FindName('KartAnahtar') } else { $null }
        if ($an) { $an.IsEnabled = -not $k }
    }
    $Ilerleme.Visibility = if ($k) { 'Visible' } else { 'Collapsed' }
    $DurumMetni.Text = $Durum
}

function Kuyrugu-Bosalt($Kuyruk) {
    $oge = $null
    while ($Kuyruk.TryDequeue([ref]$oge)) { Yaz-Log $oge.Metin $oge.Renk }
}

$script:Zamanlayici.Add_Tick({
    $is = $script:AktifIslem
    if (-not $is) { $script:Zamanlayici.Stop(); return }
    Kuyrugu-Bosalt $is.Kuyruk
    if (-not $is.Handle.IsCompleted) { return }
    $script:Zamanlayici.Stop()
    $sonuc = $null
    try {
        $null = $is.PS.EndInvoke($is.Handle)
        foreach ($err in $is.PS.Streams.Error) { Yaz-Log "Hata: $($err.Exception.Message)" 'Salmon' }
        $sonuc = $is.Runspace.SessionStateProxy.GetVariable('ArkaPlanSonuc')
    } catch {
        Yaz-Log "Beklenmeyen hata: $($_.Exception.Message)" 'Salmon'
    } finally {
        Kuyrugu-Bosalt $is.Kuyruk
        try { $is.PS.Dispose() } catch {}
        try { $is.Runspace.Close(); $is.Runspace.Dispose() } catch {}
        $script:AktifIslem = $null
        Kilitle $false 'Hazır.'
    }
    if ($is.Bitince) {
        try { & $is.Bitince $sonuc } catch { Yaz-Log "Arayüz güncellenemedi: $($_.Exception.Message)" 'Salmon' }
    }
})

function Calistir-ArkaPlan([string]$IsMetni, [bool]$KapatmaEngelle, [hashtable]$Parametreler, [string]$Kod, [scriptblock]$Bitince) {
    if ($script:AktifIslem) { return }
    Kilitle $true $IsMetni
    $rs = $null; $ps = $null
    try {
        $kuyruk = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
        $rs = [RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = 'STA'
        $rs.Open()
        $rs.SessionStateProxy.SetVariable('ArkaPlanLogKuyrugu', $kuyruk)
        $rs.SessionStateProxy.SetVariable('ScriptYolu', $ScriptYolu)
        foreach ($kv in $Parametreler.GetEnumerator()) { $rs.SessionStateProxy.SetVariable($kv.Key, $kv.Value) }
        $ps = [powershell]::Create()
        $ps.Runspace = $rs
        [void]$ps.AddScript(". `$ScriptYolu -SadeceFonksiyonlar`n$Kod")
        $handle = $ps.BeginInvoke()
        $script:AktifIslem = @{ PS = $ps; Runspace = $rs; Handle = $handle; Kuyruk = $kuyruk; Kritik = $KapatmaEngelle; Bitince = $Bitince }
        $script:Zamanlayici.Start()
    } catch {
        try { if ($ps) { $ps.Dispose() } } catch {}
        try { if ($rs) { $rs.Dispose() } } catch {}
        $script:AktifIslem = $null
        Kilitle $false 'Hazır.'
        $LogAlani.IsExpanded = $true
        Yaz-Log "İşlem başlatılamadı: $($_.Exception.Message)" 'Salmon'
    }
}

$script:DurumuIsle = {
    param($sonuc)
    if (-not $sonuc) { return }
    $durumDizisi = $sonuc
    if ($sonuc -is [hashtable] -and $sonuc.ContainsKey('Durum')) {
        $durumDizisi = $sonuc.Durum
        if ($sonuc.YenidenBaslat) { $YenidenBaslatBand.Visibility = 'Visible' }
    }
    if (-not $durumDizisi) { return }
    $script:SonDurum = @{}
    foreach ($d in $durumDizisi) { $script:SonDurum[$d.Id] = $d }
    Ciz-Kartlar ([string]$KategoriListesi.SelectedItem)
    Guncelle-Ozet
    Guncelle-YedekSayaci
    if ($script:SeciliKart) {
        Goster-Ayrinti $script:SeciliKart
    } elseif (-not $ArayuzTesti -and $KartKabi.Children.Count -gt 0 -and $KartKabi.Children[0].Tag) {
        Goster-Ayrinti ([string]$KartKabi.Children[0].Tag)
    }
    Guncelle-ProfilSayfasi
}

function Baslat-Kontrol([string]$OnKod = '') {
    Calistir-ArkaPlan 'Mevcut durum kontrol ediliyor…' $false @{} "$OnKod`n`$ArkaPlanSonuc = Kontrol-HepsiDurum" $script:DurumuIsle
}

# ---------------------------------------------------------------------
#  Akilli yedek gecmisi secici pencere (HUD temali)
# ---------------------------------------------------------------------
function Sec-YedekDosyaDiyalog {
    $ac = New-Object Microsoft.Win32.OpenFileDialog
    $ac.Title = 'Geri alınacak yedeği seç'; $ac.Filter = 'Yedek (*.json)|*.json'
    $ac.InitialDirectory = $(if (Test-Path $YedekKlasoru) { $YedekKlasoru } else { $Kok })
    if ($ac.ShowDialog($pencere)) { return $ac.FileName }
    return $null
}

function Goster-YedekSecici([string]$Klasor = $YedekKlasoru) {
    $yedekler = @(Al-YedekListesi $Klasor)
    if ($yedekler.Count -eq 0) { return (Sec-YedekDosyaDiyalog) }
    $t = $script:HudTemalari[$script:AktifTema]

    [xml]$mx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Yedek Geçmişinden Geri Al" Width="640" Height="460" MinWidth="520" MinHeight="340"
        WindowStartupLocation="CenterOwner" Background="#08090C" Foreground="#F1F5F9"
        FontFamily="Segoe UI" FontSize="13" ResizeMode="CanResizeWithGrip">
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="2"/>
      <RowDefinition Height="*"/>
    </Grid.RowDefinitions>
    <Border Grid.Row="0" Background="$($t.Vurgu)"/>
    <Grid Grid.Row="1" Margin="18">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Grid.Row="0" Margin="0,0,0,12">
        <TextBlock Text="Yedek geçmişi" FontSize="18" FontWeight="Bold" Foreground="#F8FAFC"/>
        <TextBlock Foreground="#8E98AB" FontSize="12" Margin="0,3,0,0"
                   Text="Geri almak istediğin yedeği seç. En eski kayıt 'İlk yedek' olarak işaretlenmiştir."/>
      </StackPanel>
      <ListBox x:Name="YedekListesi" Grid.Row="1" Background="#0D0F14" BorderBrush="#212633" BorderThickness="1"
               ScrollViewer.HorizontalScrollBarVisibility="Disabled" Padding="6"/>
      <DockPanel Grid.Row="2" Margin="0,14,0,0">
        <Button x:Name="BtnBaskaDosya" DockPanel.Dock="Left" Content="Başka dosya seç…" Padding="12,7" Cursor="Hand"
                Background="#151821" Foreground="#DCE3EE" BorderBrush="#252B3B" BorderThickness="1"/>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
          <Button x:Name="BtnIptal" Content="İptal" Padding="14,7" Margin="0,0,8,0" Cursor="Hand"
                  Background="#151821" Foreground="#DCE3EE" BorderBrush="#252B3B" BorderThickness="1"/>
          <Button x:Name="BtnSecGeriAl" Content="Seçili yedeği geri al" Padding="16,7" Cursor="Hand"
                  Background="$($t.Vurgu)" Foreground="$($t.Yazi)" BorderBrush="$($t.Parlak)" BorderThickness="1" FontWeight="Bold"/>
        </StackPanel>
      </DockPanel>
    </Grid>
  </Grid>
</Window>
"@
    $m = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $mx))
    $m.Owner = $pencere
    $m.Add_SourceInitialized({
        try {
            $hwnd = (New-Object Windows.Interop.WindowInteropHelper($m)).Handle
            $koyu = 1
            [void][OyunAyarlari.Win32]::DwmSetWindowAttribute($hwnd, 20, [ref]$koyu, 4)
            [void][OyunAyarlari.Win32]::DwmSetWindowAttribute($hwnd, 19, [ref]$koyu, 4)
        } catch {}
    })
    $lb = $m.FindName('YedekListesi')
    $btnSec = $m.FindName('BtnSecGeriAl')
    $btnBaska = $m.FindName('BtnBaskaDosya')
    $btnIptal = $m.FindName('BtnIptal')

    foreach ($y in $yedekler) {
        $ilkRozet = if ($y.IlkYedek) { "<Border Background='#29200A' BorderBrush='#7A5908' BorderThickness='1' CornerRadius='3' Padding='6,1' Margin='8,0,0,0'><TextBlock Text='İlk yedek' Foreground='#FFD566' FontSize='10' FontWeight='Bold'/></Border>" } else { '' }
        $ozet = if ($y.Gruplar.Length -gt 95) { $y.Gruplar.Substring(0, 94) + '…' } else { $y.Gruplar }
        $ix = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="#11141C" BorderBrush="#212633" BorderThickness="1"
        CornerRadius="4" Padding="12,9" Margin="0,0,0,6">
  <StackPanel>
    <DockPanel>
      <TextBlock DockPanel.Dock="Right" Text="$($y.KayitSayisi) kayıt" Foreground="$($t.Parlak)" FontFamily="Consolas" FontSize="12" FontWeight="Bold"/>
      <StackPanel Orientation="Horizontal">
        <TextBlock Text="$(Kac $y.Tarih)" Foreground="#F8FAFC" FontFamily="Consolas" FontWeight="Bold" FontSize="12.5"/>
        <TextBlock Text="  ·  $(Kac $y.Bilgisayar)" Foreground="#8E98AB" FontSize="12" VerticalAlignment="Center"/>
        $ilkRozet
      </StackPanel>
    </DockPanel>
    <TextBlock Text="$(Kac $ozet)" Foreground="#7C879B" FontSize="11.5" Margin="0,4,0,0" TextWrapping="Wrap"/>
  </StackPanel>
</Border>
"@
        $item = New-Object Windows.Controls.ListBoxItem
        $item.Content = [Windows.Markup.XamlReader]::Parse($ix)
        $item.Tag = $y.Dosya
        $item.HorizontalContentAlignment = 'Stretch'
        $item.Padding = New-Object Windows.Thickness(0)
        [void]$lb.Items.Add($item)
    }
    if ($lb.Items.Count -gt 0) { $lb.SelectedIndex = 0 }

    $secim = @{ Dosya = $null; Gozat = $false }
    $btnSec.Add_Click({ if ($lb.SelectedItem) { $secim.Dosya = [string]$lb.SelectedItem.Tag; $m.DialogResult = $true } })
    $lb.Add_MouseDoubleClick({ if ($lb.SelectedItem) { $secim.Dosya = [string]$lb.SelectedItem.Tag; $m.DialogResult = $true } })
    $btnBaska.Add_Click({ $secim.Gozat = $true; $m.DialogResult = $false })
    $btnIptal.Add_Click({ $m.DialogResult = $false })

    [void]$m.ShowDialog()
    if ($secim.Gozat) { return (Sec-YedekDosyaDiyalog) }
    return $secim.Dosya
}

# ---------------------------------------------------------------------
#  Olaylar: kategori, arama, filtre, secim, uygula, geri al, yeniden baslat
# ---------------------------------------------------------------------
$KategoriListesi.Add_SelectionChanged({ if ($KategoriListesi.SelectedItem) { Goster-Kartlar; Ciz-Kartlar ([string]$KategoriListesi.SelectedItem) } })
$ProfilGirisi.Add_SelectionChanged({ switch ($ProfilGirisi.SelectedIndex) { 0 { Goster-ProfilSayfasi } 1 { Goster-AraclarSayfasi } } })

$AramaKutusu.Add_TextChanged({
    $script:AramaMetni = [string]$AramaKutusu.Text
    $bos = [string]::IsNullOrEmpty($script:AramaMetni)
    $AramaYerTutucu.Visibility = if ($bos) { 'Visible' } else { 'Collapsed' }
    $BtnAramaTemizle.Visibility = if ($bos) { 'Collapsed' } else { 'Visible' }
    Ciz-Kartlar ([string]$KategoriListesi.SelectedItem)
})
$BtnAramaTemizle.Add_Click({ $AramaKutusu.Text = ''; [void]$AramaKutusu.Focus() })

function Ayarla-Filtre([string]$Ad) {
    $script:AktifFiltre = $Ad
    Guncelle-FiltreStili
    Ciz-Kartlar ([string]$KategoriListesi.SelectedItem)
}
$FiltreTumu.Add_Click({ Ayarla-Filtre 'Tumu' })
$FiltreEksik.Add_Click({ Ayarla-Filtre 'Eksik' })
$FiltreSecili.Add_Click({ Ayarla-Filtre 'Secili' })

function Ayarla-GorunumModu([string]$Mod) {
    $script:GorunumModu = if ($Mod -eq 'Liste') { 'Liste' } else { 'Kart' }
    $BtnGorunumModu.Content = if ($script:GorunumModu -eq 'Liste') { '⊞ Kart' } else { '☰ Liste' }
    Ciz-Kartlar ([string]$KategoriListesi.SelectedItem)
}
$BtnGorunumModu.Add_Click({ Ayarla-GorunumModu $(if ($script:GorunumModu -eq 'Kart') { 'Liste' } else { 'Kart' }) })
$KartKaydirici.Add_SizeChanged({ if ($script:GorunumModu -eq 'Liste') { Ciz-Kartlar ([string]$KategoriListesi.SelectedItem) } })

function Ayarla-Secim([scriptblock]$Kural) {
    foreach ($g in $Gruplar) { $script:Secili[$g.Id] = [bool](& $Kural $g) }
    Ciz-Kartlar ([string]$KategoriListesi.SelectedItem)
}
$BtnVarsayilan.Add_Click({ Ayarla-Secim { param($g) $g.Varsayilan } })
$BtnTumu.Add_Click({ Ayarla-Secim { param($g) $true } })
$BtnTemizle.Add_Click({ Ayarla-Secim { param($g) $false } })
$BtnKontrol.Add_Click({ Baslat-Kontrol })

$BtnYenidenBaslat.Add_Click({
    if ([System.Windows.MessageBox]::Show($pencere, "Açık uygulamalarını kaydettiysen bilgisayar şimdi yeniden başlatılacak.`n`nYeniden başlatılsın mı?", 'Yeniden başlat', 'YesNo', 'Warning') -eq 'Yes') {
        Start-Process 'shutdown.exe' -ArgumentList '/r /t 0' -WindowStyle Hidden
    }
})
$BtnYenidenBaslatKapat.Add_Click({ $YenidenBaslatBand.Visibility = 'Collapsed' })

$BtnUygula.Add_Click({
    $secilen = @($Gruplar | Where-Object { $script:Secili[$_.Id] })
    if (-not $secilen) { [void][System.Windows.MessageBox]::Show($pencere, 'Hiçbir grup seçilmedi.', 'Oyun Ayarları'); return }
    $riskliler = @($secilen | Where-Object { (Al-Rozet $_.Id) -eq 'riskli' })
    $uyari = ''
    if ($riskliler.Count -gt 0) {
        $uyari = "`n`n⚠ DİKKAT — Riskli kart(lar) dahil:`n• " + (($riskliler | ForEach-Object { $_.Ad }) -join "`n• ") + "`nDonanım kesmesi/MSI değişiklikleri yeniden başlatma ister; sorun olursa Güvenli Mod'dan Geri Al ile dönülebilir."
    }
    $metin = "Şu ayarlar uygulanacak:`n`n- " + (($secilen | ForEach-Object { $_.Ad }) -join "`n- ") + $uyari + "`n`nDevam edilsin mi?"
    $ikon = if ($riskliler.Count -gt 0) { 'Warning' } else { 'Question' }
    if ([System.Windows.MessageBox]::Show($pencere, $metin, 'Oyun Ayarları', 'YesNo', $ikon) -ne 'Yes') { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Seçilen ayarlar uygulanıyor…' $true @{ SecilenIdler = @($secilen | ForEach-Object { $_.Id }); Grn = [bool]$ChkGeriYukleme.IsChecked } @'
$sec = @($Gruplar | Where-Object { $_.Id -in $SecilenIdler })
Uygula-Gruplar $sec $Grn
$ArkaPlanSonuc = @{ Durum = (Kontrol-HepsiDurum); YenidenBaslat = [bool]$script:SonUygulamaYenidenBaslat }
'@ $script:DurumuIsle
})

$BtnGeriAl.Add_Click({
    $dosya = Goster-YedekSecici $YedekKlasoru
    if (-not $dosya) { return }
    $metin = "Bu yedekteki tüm değerler eski haline döndürülecek:`n$dosya`n`nDevam edilsin mi?"
    if ([System.Windows.MessageBox]::Show($pencere, $metin, 'Oyun Ayarları', 'YesNo', 'Warning') -ne 'Yes') { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Yedekten geri alınıyor…' $true @{ YedekDosyasi = $dosya } @'
GeriAl-Yedek $YedekDosyasi
$ArkaPlanSonuc = @{ Durum = (Kontrol-HepsiDurum); YenidenBaslat = [bool]$script:SonUygulamaYenidenBaslat }
'@ $script:DurumuIsle
})

# ---------------------------------------------------------------------
#  Benim ayarlarim sayfasi
# ---------------------------------------------------------------------
function Uyar([string]$Metin) {
    if ($ArayuzTesti) { Yaz-Log $Metin 'Gold'; return }
    [void][System.Windows.MessageBox]::Show($pencere, $Metin, 'Oyun Ayarları', 'OK', 'Information')
}

function Goster-ProfilSayfasi {
    if ($ProfilGirisi.SelectedIndex -ne 0) { $ProfilGirisi.SelectedIndex = 0 }
    if ($KategoriListesi.SelectedIndex -ne -1) { $KategoriListesi.SelectedIndex = -1 }
    $AramaCubugu.Visibility = 'Collapsed'; $KartKaydirici.Visibility = 'Collapsed'; $AyrintiPaneli.Visibility = 'Collapsed'
    $SecimDugmeleri.Visibility = 'Collapsed'; $BtnUygula.Visibility = 'Collapsed'
    $AraclarSayfasi.Visibility = 'Collapsed'
    $ProfilSayfasi.Visibility = 'Visible'
    Guncelle-ProfilSayfasi
}

function Goster-Kartlar {
    if ($ProfilGirisi.SelectedIndex -ne -1) { $ProfilGirisi.SelectedIndex = -1 }
    if ($KategoriListesi.SelectedIndex -lt 0) { $KategoriListesi.SelectedIndex = 0 }
    $ProfilSayfasi.Visibility = 'Collapsed'; $AraclarSayfasi.Visibility = 'Collapsed'
    $AramaCubugu.Visibility = 'Visible'; $KartKaydirici.Visibility = 'Visible'; $AyrintiPaneli.Visibility = 'Visible'
    $SecimDugmeleri.Visibility = 'Visible'; $BtnUygula.Visibility = 'Visible'
}

function Guncelle-ProfilSayfasi {
    $p = Oku-Profil $ProfilDosyasi
    $ProfilEksikler.Visibility = 'Collapsed'
    if ($null -eq $p) {
        $ProfilBilgi.Text = if (Test-Path -LiteralPath $ProfilDosyasi) { 'Profil okunamadı' } else { 'Profil bulunamadı' }
        $ProfilDurum.Text = 'Bu bilgisayardaki uygulanmış ayarlardan bir profil oluşturabilirsin.'
        $ProfilGrupOzeti.Text = ''
        $BtnProfilUygula.Visibility = 'Collapsed'
        $BtnProfilYenile.Content = 'Bu bilgisayardan profil oluştur'
        return
    }
    $ogeler = @($p.Ogeler)
    $ProfilBilgi.Text = "$($p.Bilgisayar) · $($p.Tarih) · $($ogeler.Count) ayar"
    $BtnProfilUygula.Visibility = 'Visible'
    $BtnProfilYenile.Content = 'Bu bilgisayardan profili yenile'
    $sayilar = @{}
    foreach ($e in $ogeler) { $sayilar[$e.Grup] = 1 + [int]$sayilar[$e.Grup] }
    $satirlar = foreach ($g in $Gruplar) { if ($sayilar[$g.Id]) { "$($g.Ad)  ·  $($sayilar[$g.Id])" } }
    $ProfilGrupOzeti.Text = if ($satirlar) { $satirlar -join "`n" } else { 'Profilde ayar yok.' }
    if ($script:SonDurum.Count -eq 0) { $ProfilDurum.Text = 'Bu bilgisayarda: durum kontrol ediliyor…'; return }
    $tamam = 0; $toplam = 0
    foreach ($e in $ogeler) {
        $d = $script:SonDurum[$e.Grup]
        if (-not $d) { continue }
        $o = @($d.Ogeler | Where-Object { $_.Anahtar -eq $e.Anahtar }) | Select-Object -First 1
        if (-not $o) { continue }
        $toplam++; if ($o.Durum) { $tamam++ }
    }
    $ProfilDurum.Text = if ($toplam -and $tamam -eq $toplam) { "Bu bilgisayarda: $tamam/$toplam uygulanmış · hepsi tamam" }
                        else { "Bu bilgisayarda: $tamam/$toplam uygulanmış · $($toplam - $tamam) eksik" }
    $eksik = @(Profil-Eksikleri $p $script:SonDurum)
    if ($eksik.Count) {
        $fazla = if ($eksik.Count -gt 8) { "`n… ve $($eksik.Count - 8) ayar daha" } else { '' }
        $ProfilEksikler.Text = "Profilde olup burada uygulanmamış ya da geri dönmüş:`n○  " + (@($eksik | Select-Object -First 8) -join "`n○  ") + $fazla
        $ProfilEksikler.Visibility = 'Visible'
    }
}

$BtnProfilUygula.Add_Click({
    $p = Oku-Profil $ProfilDosyasi
    if ($null -eq $p) { Uyar 'Profil bulunamadı.'; return }
    $adet = @($p.Ogeler).Count
    if ($adet -eq 0) { Uyar 'Profilde ayar yok.'; return }
    $grupIdleri = @($p.Ogeler | ForEach-Object { $_.Grup } | Select-Object -Unique)
    $riskliAdlar = @($grupIdleri | Where-Object { (Al-Rozet $_) -eq 'riskli' } | ForEach-Object { if ($script:GrupHaritasi.ContainsKey($_)) { $script:GrupHaritasi[$_].Ad } else { $_ } })
    $uyari = if ($riskliAdlar.Count -gt 0) { "`n`n⚠ DİKKAT — Profil riskli kart(lar) içeriyor: $($riskliAdlar -join ', ')." } else { '' }
    $metin = "Profildeki $adet ayar ($($grupIdleri.Count) grup) bu bilgisayara uygulanacak.`nProfilde olmayan ayarlara dokunulmaz; önce yedek alınır.$uyari`n`nDevam edilsin mi?"
    $ikon = if ($riskliAdlar.Count -gt 0) { 'Warning' } else { 'Question' }
    if ([System.Windows.MessageBox]::Show($pencere, $metin, 'Benim ayarlarım', 'YesNo', $ikon) -ne 'Yes') { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Benim ayarlarım uygulanıyor…' $true @{ ProfilYolu = $ProfilDosyasi; Grn = [bool]$ChkGeriYukleme.IsChecked } @'
$pr = Oku-Profil $ProfilYolu
$r = Profil-Gruplari $pr
if ($r.Atlanan -gt 0) {
    Yaz-Log "Profildeki $($r.Atlanan) ayar bu sürümde bulunamadı, atlandı:" 'Gold'
    foreach ($a in $r.AtlananAdlar) { Yaz-Log "    $a" 'Gray' }
}
Uygula-Gruplar $r.Gruplar $Grn
$ArkaPlanSonuc = @{ Durum = (Kontrol-HepsiDurum); YenidenBaslat = [bool]$script:SonUygulamaYenidenBaslat }
'@ $script:DurumuIsle
})

$BtnProfilYenile.Add_Click({
    if (Test-Path -LiteralPath $ProfilDosyasi) {
        $metin = "Mevcut profil, bu bilgisayarda şu an uygulanmış ayarlarla değiştirilecek.`n`nDevam edilsin mi?"
        if ([System.Windows.MessageBox]::Show($pencere, $metin, 'Benim ayarlarım', 'YesNo', 'Question') -ne 'Yes') { return }
    }
    Calistir-ArkaPlan 'Profil oluşturuluyor…' $true @{ ProfilYolu = $ProfilDosyasi } @'
[void](Yenile-Profil $ProfilYolu)
$ArkaPlanSonuc = Kontrol-HepsiDurum
'@ $script:DurumuIsle
})

# ---------------------------------------------------------------------
#  Araclar sayfasi: Saglik Denetimi, DNS Hiz Testi, Ping & Jitter, Bakim
# ---------------------------------------------------------------------
function Goster-AraclarSayfasi {
    if ($ProfilGirisi.SelectedIndex -ne 1) { $ProfilGirisi.SelectedIndex = 1 }
    if ($KategoriListesi.SelectedIndex -ne -1) { $KategoriListesi.SelectedIndex = -1 }
    $AramaCubugu.Visibility = 'Collapsed'; $KartKaydirici.Visibility = 'Collapsed'; $AyrintiPaneli.Visibility = 'Collapsed'
    $SecimDugmeleri.Visibility = 'Collapsed'; $BtnUygula.Visibility = 'Collapsed'
    $ProfilSayfasi.Visibility = 'Collapsed'
    $AraclarSayfasi.Visibility = 'Visible'
    if (-not $DnsModMetni.Text) {
        try { $DnsModMetni.Text = Dns-ModMetni (Al-DnsDurumu) } catch { $DnsModMetni.Text = 'DNS durumu okunamadı.' }
    }
}

function Guncelle-DnsKopyala {
    $var = -not [string]::IsNullOrWhiteSpace($DnsOneriKomutu.Text)
    $DnsOneriKomutu.Visibility = if ($var) { 'Visible' } else { 'Collapsed' }
    $BtnDnsKopyala.Visibility = if ($var) { 'Visible' } else { 'Collapsed' }
    $BtnDnsUygula.Visibility = if ($script:DnsSonuc -and $script:DnsSonuc.Oneri.Mod) { 'Visible' } else { 'Collapsed' }
}

function Yeni-Metin([string]$Metin, [string]$Renk = '#E2E8F0', [double]$Boyut = 13, [string]$Kalin = 'Normal') {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Metin; $t.FontSize = $Boyut; $t.FontWeight = $Kalin; $t.VerticalAlignment = 'Center'
    $t.Foreground = $script:Firca.ConvertFromString($Renk)
    return $t
}

function Ciz-SaglikSonuclari($Maddeler) {
    $SaglikSonucListesi.Children.Clear()
    $stiller = @{
        'Iyi'    = @{ Zemin = '#0C1E17'; Kenar = '#14532D'; Serit = '#00E676'; Rozet = '#00E676'; Etiket = 'İYİ' }
        'Uyari'  = @{ Zemin = '#241B0A'; Kenar = '#78350F'; Serit = '#FFB800'; Rozet = '#FFB800'; Etiket = 'UYARI' }
        'Kritik' = @{ Zemin = '#281116'; Kenar = '#7F1D2B'; Serit = '#FF4655'; Rozet = '#FF4655'; Etiket = 'KRİTİK' }
    }
    $kritik = @($Maddeler | Where-Object { $_.Durum -eq 'Kritik' }).Count
    $uyari  = @($Maddeler | Where-Object { $_.Durum -eq 'Uyari' }).Count
    $SaglikOzetMetni.Text = "Tarama tamamlandı: $($Maddeler.Count) denetim · $kritik kritik · $uyari uyarı."
    foreach ($m in @($Maddeler)) {
        $st = if ($stiller.ContainsKey($m.Durum)) { $stiller[$m.Durum] } else { $stiller['Iyi'] }
        $oneriXaml = if ($m.Oneri) { "<TextBlock Text='$(Kac $m.Oneri)' Foreground='#8E98AB' FontSize='11.5' TextWrapping='Wrap' Margin='0,4,0,0'/>" } else { '' }
        $sx = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="$($st.Zemin)" BorderBrush="$($st.Kenar)"
        BorderThickness="1" CornerRadius="4" Margin="0,0,0,6" ClipToBounds="True">
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="3.5"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="$($st.Serit)"/>
    <StackPanel Grid.Column="1" Margin="12,9">
      <DockPanel>
        <Border DockPanel.Dock="Right" Background="#08090C" BorderBrush="$($st.Kenar)" BorderThickness="1" CornerRadius="3" Padding="7,1.5" Margin="10,0,0,0" VerticalAlignment="Top">
          <TextBlock Text="$($st.Etiket)" Foreground="$($st.Rozet)" FontFamily="Consolas" FontSize="10" FontWeight="Bold"/>
        </Border>
        <TextBlock TextWrapping="Wrap" VerticalAlignment="Center" LineHeight="18">
          <Run Text="$(Kac $m.Baslik)" Foreground="#F8FAFC" FontWeight="SemiBold" FontSize="13"/>
          <Run Text="  ·  $(Kac $m.Ozet)" Foreground="#CBD5E1" FontSize="12.5"/>
        </TextBlock>
      </DockPanel>
      $oneriXaml
    </StackPanel>
  </Grid>
</Border>
"@
        [void]$SaglikSonucListesi.Children.Add([Windows.Markup.XamlReader]::Parse($sx))
    }
}

function Ciz-PingSonuclari($Sonuclar) {
    $PingSonucListesi.Children.Clear()
    $stiller = @{
        'Iyi'    = @{ Renk = '#00E676'; Zemin = '#0C1E17'; Kenar = '#14532D'; Etiket = 'STABİL' }
        'Uyari'  = @{ Renk = '#FFB800'; Zemin = '#241B0A'; Kenar = '#78350F'; Etiket = 'DALGALI' }
        'Kritik' = @{ Renk = '#FF4655'; Zemin = '#281116'; Kenar = '#7F1D2B'; Etiket = 'SORUNLU' }
    }
    foreach ($p in @($Sonuclar)) {
        $st = if ($stiller.ContainsKey($p.Durum)) { $stiller[$p.Durum] } else { $stiller['Uyari'] }
        $metrik = if ($null -eq $p.OrtMs) { 'Yanıt yok (kayıp %100)' }
                  else { "Min $($p.MinMs) ms  ·  Ort $($p.OrtMs) ms  ·  Maks $($p.MaksMs) ms  ·  Jitter $($p.JitterMs) ms  ·  Kayıp %$($p.KayipYuzde)" }
        $px = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="$($st.Zemin)" BorderBrush="$($st.Kenar)"
        BorderThickness="1" CornerRadius="4" Padding="12,9" Margin="0,0,0,6">
  <DockPanel>
    <Border DockPanel.Dock="Right" Background="#08090C" BorderBrush="$($st.Kenar)" BorderThickness="1" CornerRadius="3" Padding="7,1.5" VerticalAlignment="Center">
      <TextBlock Text="$($st.Etiket)" Foreground="$($st.Renk)" FontFamily="Consolas" FontSize="10" FontWeight="Bold"/>
    </Border>
    <StackPanel>
      <StackPanel Orientation="Horizontal">
        <TextBlock Text="$(Kac $p.Ad)" Foreground="#F8FAFC" FontWeight="SemiBold" FontSize="13"/>
        <TextBlock Text="  ($($p.Adres))" Foreground="#6C768A" FontFamily="Consolas" FontSize="11.5" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock Text="$(Kac $metrik)" Foreground="$($st.Renk)" FontFamily="Consolas" FontSize="12" FontWeight="Bold" Margin="0,3,0,0"/>
    </StackPanel>
  </DockPanel>
</Border>
"@
        [void]$PingSonucListesi.Children.Add([Windows.Markup.XamlReader]::Parse($px))
    }
}

function Ciz-DnsSonuclari($Sonuclar, [string]$Mevcut) {
    $DnsSonucListesi.Children.Clear()
    $enHizli = Sec-EnHizli $Sonuclar
    foreach ($s in @($Sonuclar)) {
        $satir = New-Object Windows.Controls.Border
        $satir.Padding = New-Object Windows.Thickness(12, 8, 12, 8); $satir.CornerRadius = New-Object Windows.CornerRadius(4)
        $satir.Margin = New-Object Windows.Thickness(0, 0, 0, 5)
        $enMi = ($enHizli -and $s.Adres -eq $enHizli.Adres -and $s.Port -eq $enHizli.Port)
        $satir.Background = $script:Firca.ConvertFromString($(if ($enMi) { '#0C1E17' } else { '#0D0F14' }))
        $satir.BorderBrush = $script:Firca.ConvertFromString($(if ($enMi) { '#14532D' } else { '#1E2330' }))
        $satir.BorderThickness = New-Object Windows.Thickness(1)
        $g = New-Object Windows.Controls.Grid
        foreach ($w in '*', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = (New-Object Windows.GridLengthConverter).ConvertFromString($w); $g.ColumnDefinitions.Add($cd) }
        $sol = New-Object Windows.Controls.StackPanel; $sol.Orientation = 'Horizontal'
        [void]$sol.Children.Add((Yeni-Metin $s.Ad '#F8FAFC' 13 'SemiBold'))
        [void]$sol.Children.Add((Yeni-Metin ("   {0}:{1}{2}" -f $s.Adres, $s.Port, $(if ($s.Yontem -eq 'TCP') { ' (TCP)' } else { '' })) '#6C768A' 12))
        if ($s.Adres -eq $Mevcut) { [void]$sol.Children.Add((Yeni-Metin '   · şu an kullanılan' '#FFB800' 12)) }
        if ($s.Not) { [void]$sol.Children.Add((Yeni-Metin "   · $($s.Not)" '#93C5FD' 12)) }
        $ms = if ($null -eq $s.Ms) { Yeni-Metin 'yanıt yok' '#FF4655' 13 } else { Yeni-Metin "$($s.Ms) ms" $(if ($s.Ms -le 20) { '#00E676' } elseif ($s.Ms -le 60) { '#FFB800' } else { '#FF4655' }) 13 'Bold' }
        [Windows.Controls.Grid]::SetColumn($ms, 1)
        [void]$g.Children.Add($sol); [void]$g.Children.Add($ms)
        $satir.Child = $g
        [void]$DnsSonucListesi.Children.Add($satir)
    }
}

function Onayla([string]$Metin, [string]$Baslik = 'Araçlar') {
    return ([System.Windows.MessageBox]::Show($pencere, $Metin, $Baslik, 'YesNo', 'Question') -eq 'Yes')
}

function Ciz-DiskSonuclari($Rapor) {
    $DiskSonucListesi.Children.Clear()
    if (-not $Rapor) { return }
    $renk = if ($Rapor.Yuzde -ge 90) { '#FF4655' } elseif ($Rapor.Yuzde -ge 80) { '#FFB800' } else { '#00E676' }
    $DiskOzetMetni.Text = "$($Rapor.Surucu) %$($Rapor.Yuzde) dolu ($($Rapor.DoluGb) / $($Rapor.ToplamGb) GB · $($Rapor.BosGb) GB boş)."

    if (@($Rapor.Onbellekler).Count -gt 0) {
        [void]$DiskSonucListesi.Children.Add((Yeni-Metin 'TEMİZLENEBİLİR ÖNBELLEKLER' '#6C768A' 10.5 'Bold'))
        foreach ($o in @($Rapor.Onbellekler)) {
            $boy = if ($o.Mb -ge 1024) { "{0:N2} GB" -f ($o.Mb / 1024.0) } else { "{0:N0} MB" -f $o.Mb }
            $ox = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="#0D0F14" BorderBrush="#1E2330" BorderThickness="1" CornerRadius="4" Padding="11,7" Margin="0,4,0,0">
  <DockPanel>
    <TextBlock DockPanel.Dock="Right" Text="$boy" Foreground="#FFB800" FontFamily="Consolas" FontSize="12" FontWeight="Bold" VerticalAlignment="Center"/>
    <TextBlock Text="$(Kac $o.Ad)" Foreground="#E2E8F0" FontSize="12.2" VerticalAlignment="Center"/>
  </DockPanel>
</Border>
"@
            [void]$DiskSonucListesi.Children.Add([Windows.Markup.XamlReader]::Parse($ox))
        }
    }

    if (@($Rapor.Buyukler).Count -gt 0) {
        $bBaslik = Yeni-Metin 'EN BÜYÜK KLASÖRLER (İLK 8)' '#6C768A' 10.5 'Bold'
        $bBaslik.Margin = New-Object Windows.Thickness(0, 12, 0, 0)
        [void]$DiskSonucListesi.Children.Add($bBaslik)
        foreach ($b in @($Rapor.Buyukler)) {
            $bx = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="#0D0F14" BorderBrush="#1E2330" BorderThickness="1" CornerRadius="4" Padding="11,7" Margin="0,4,0,0">
  <DockPanel>
    <TextBlock DockPanel.Dock="Right" Text="$($b.Gb) GB" Foreground="$renk" FontFamily="Consolas" FontSize="12" FontWeight="Bold" VerticalAlignment="Center"/>
    <TextBlock Text="$(Kac $b.Yol)" Foreground="#CBD5E1" FontFamily="Consolas" FontSize="11.5" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
  </DockPanel>
</Border>
"@
            [void]$DiskSonucListesi.Children.Add([Windows.Markup.XamlReader]::Parse($bx))
        }
    }
}

$BtnDiskAnaliz.Add_Click({
    $DiskSonucListesi.Children.Clear()
    $DiskOzetMetni.Text = 'Sistem diski taranıyor (birkaç saniye sürebilir)…'
    Calistir-ArkaPlan 'Disk alanı analiz ediliyor…' $false @{} '$ArkaPlanSonuc = Analiz-DiskAlani' {
        param($r)
        if (-not $r) { $DiskOzetMetni.Text = 'Disk analizi tamamlanamadı.'; return }
        Ciz-DiskSonuclari $r
        Yaz-Log ("> Disk Röntgeni ($($r.Surucu)): %$($r.Yuzde) dolu, $($r.BosGb) GB boş." ) 'DeepSkyBlue'
    }
})

$script:SurucuRaporu = $null

function Bicimle-Mb([double]$Mb) {
    if ($Mb -ge 1024) { return ("{0:N2} GB" -f ($Mb / 1024.0)) }
    return ("{0:N1} MB" -f $Mb)
}

function Ciz-SurucuSonuclari($Rapor) {
    $SurucuSonucListesi.Children.Clear()
    $script:SurucuRaporu = $Rapor
    if (-not $Rapor) { $BtnSurucuTemizle.Visibility = 'Collapsed'; return }

    $eskiSayi = @($Rapor.Eskiler).Count
    $eskiMetin = if ($eskiSayi -gt 0) { "$eskiSayi eski kopya (" + (Bicimle-Mb $Rapor.EskiMb) + " temizlenebilir)" } else { '0 eski kopya (temiz)' }
    $SurucuOzetMetni.Text = "FileRepository: $($Rapor.ToplamGb) GB · $($Rapor.PaketSayisi) üçüncü parti paket ($($Rapor.AktifSayisi) aktif) · $eskiMetin."
    $BtnSurucuTemizle.Visibility = if ($eskiSayi -gt 0) { 'Visible' } else { 'Collapsed' }

    if ($eskiSayi -gt 0) {
        [void]$SurucuSonucListesi.Children.Add((Yeni-Metin ("SİLİNEBİLİR ESKİ SÜRÜCÜ KOPYALARI ($eskiSayi PAKET · " + (Bicimle-Mb $Rapor.EskiMb) + ')') '#FFB800' 10.5 'Bold'))
        foreach ($e in @($Rapor.Eskiler)) {
            $boy = Bicimle-Mb $e.Mb
            $tarihEk = if ($e.Tarih) { " · $($e.Tarih)" } else { '' }
            $ex = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="#241B0A" BorderBrush="#78350F" BorderThickness="1" CornerRadius="4" Padding="11,8" Margin="0,4,0,0">
  <DockPanel>
    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="10,0,0,0">
      <TextBlock Text="$(Kac $boy)" Foreground="#FFB800" FontFamily="Consolas" FontSize="12" FontWeight="Bold" VerticalAlignment="Center" Margin="0,0,8,0"/>
      <Border Background="#08090C" BorderBrush="#78350F" BorderThickness="1" CornerRadius="3" Padding="6,1">
        <TextBlock Text="ESKİ" Foreground="#FFB800" FontFamily="Consolas" FontSize="10" FontWeight="Bold"/>
      </Border>
    </StackPanel>
    <StackPanel>
      <TextBlock TextWrapping="Wrap">
        <Run Text="$(Kac $e.OrigInf)" Foreground="#F8FAFC" FontFamily="Consolas" FontWeight="SemiBold" FontSize="12.2"/>
        <Run Text="  ($(Kac $e.Oem))  ·  $(Kac $e.Saglayici)" Foreground="#94A3B8" FontSize="11.5"/>
      </TextBlock>
      <TextBlock Text="v$(Kac $e.Surum) → yeni: v$(Kac $e.YeniSurum)$(Kac $tarihEk)" Foreground="#CBD5E1" FontFamily="Consolas" FontSize="11" Margin="0,2,0,0"/>
    </StackPanel>
  </DockPanel>
</Border>
"@
            [void]$SurucuSonucListesi.Children.Add([Windows.Markup.XamlReader]::Parse($ex))
        }
    } else {
        $temizX = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="#0C1E17" BorderBrush="#14532D" BorderThickness="1" CornerRadius="4" Padding="12,8" Margin="0,2,0,0">
  <TextBlock Text="✓  Eski veya çakışan kopya sürücü bulunmadı — sürücü depon temiz." Foreground="#69F0AE" FontSize="12.2" FontWeight="SemiBold"/>
</Border>
"@
        [void]$SurucuSonucListesi.Children.Add([Windows.Markup.XamlReader]::Parse($temizX))
    }

    if (@($Rapor.EnBuyukler).Count -gt 0) {
        $bBaslik = Yeni-Metin 'EN BÜYÜK KURULU SÜRÜCÜ PAKETLERİ (İLK 5)' '#6C768A' 10.5 'Bold'
        $bBaslik.Margin = New-Object Windows.Thickness(0, 12, 0, 0)
        [void]$SurucuSonucListesi.Children.Add($bBaslik)
        foreach ($b in @($Rapor.EnBuyukler)) {
            $boy = Bicimle-Mb $b.Mb
            $etiket = if ($b.Aktif) { 'AKTİF' } else { 'PASİF' }
            $etiketRenk = if ($b.Aktif) { '#00E676' } else { '#7C879B' }
            $etiketKenar = if ($b.Aktif) { '#14532D' } else { '#262D3D' }
            $bx = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Background="#0D0F14" BorderBrush="#1E2330" BorderThickness="1" CornerRadius="4" Padding="11,7" Margin="0,4,0,0">
  <DockPanel>
    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="10,0,0,0">
      <TextBlock Text="$(Kac $boy)" Foreground="#CBD5E1" FontFamily="Consolas" FontSize="12" FontWeight="Bold" VerticalAlignment="Center" Margin="0,0,8,0"/>
      <Border Background="#08090C" BorderBrush="$etiketKenar" BorderThickness="1" CornerRadius="3" Padding="6,1">
        <TextBlock Text="$etiket" Foreground="$etiketRenk" FontFamily="Consolas" FontSize="10" FontWeight="Bold"/>
      </Border>
    </StackPanel>
    <TextBlock TextTrimming="CharacterEllipsis" VerticalAlignment="Center">
      <Run Text="$(Kac $b.OrigInf)" Foreground="#E2E8F0" FontFamily="Consolas" FontSize="12"/>
      <Run Text="  ($(Kac $b.Oem))  ·  $(Kac $b.Saglayici)  ·  v$(Kac $b.Surum)" Foreground="#7C879B" FontSize="11.5"/>
    </TextBlock>
  </DockPanel>
</Border>
"@
            [void]$SurucuSonucListesi.Children.Add([Windows.Markup.XamlReader]::Parse($bx))
        }
    }
}

$BtnSurucuTara.Add_Click({
    $SurucuSonucListesi.Children.Clear()
    $BtnSurucuTemizle.Visibility = 'Collapsed'
    $SurucuOzetMetni.Text = 'DriverStore taranıyor (üçüncü parti paketler ve eski kopyalar kontrol ediliyor)…'
    Calistir-ArkaPlan 'Sürücü deposu taranıyor…' $false @{} '$ArkaPlanSonuc = Tara-SurucuDeposu' {
        param($r)
        if (-not $r) { $SurucuOzetMetni.Text = 'Sürücü deposu taraması tamamlanamadı.'; return }
        Ciz-SurucuSonuclari $r
        Yaz-Log ("> Sürücü deposu: $($r.ToplamGb) GB, $($r.PaketSayisi) paket, $($r.EskiSayisi) eski kopya (" + (Bicimle-Mb $r.EskiMb) + ").") 'DeepSkyBlue'
    }
})

$BtnSurucuTemizle.Add_Click({
    $r = $script:SurucuRaporu
    if (-not $r -or @($r.Eskiler).Count -eq 0) { return }
    $oemler = @($r.Eskiler | ForEach-Object { $_.Oem })
    $boyutMetin = Bicimle-Mb $r.EskiMb
    $soru = "$($oemler.Count) adet eski sürücü kopyası (yaklaşık $boyutMetin) DriverStore'dan temizlenecek.`nAktif donanımların sürücülerine dokunulmaz; pnputil zorlamasız (/force olmadan) çalışır.`n`nDevam edilsin mi?"
    if (-not (Onayla $soru 'Sürücü deposu temizliği')) { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Eski sürücüler temizleniyor…' $true @{ HedefOemler = $oemler } @'
Yaz-Log "> Eski sürücü kopyaları temizleniyor ($($HedefOemler.Count) paket)..." 'DeepSkyBlue'
$son = Temizle-EskiSuruculer $HedefOemler
Yaz-Log ("    Tamamlandı: $($son.Silinen) silindi, $($son.Atlanan) atlandı, $($son.Basarisiz) başarısız (~$($son.AcilanMb) MB açıldı).") $(if ($son.Basarisiz -eq 0) { 'LightGreen' } else { 'Gold' })
$ArkaPlanSonuc = @{ Sonuc = $son; Rapor = (Tara-SurucuDeposu) }
'@ {
        param($x)
        if ($x -and $x.Rapor) { Ciz-SurucuSonuclari $x.Rapor }
    }
})

$BtnSaglikTara.Add_Click({
    $SaglikSonucListesi.Children.Clear()
    $SaglikOzetMetni.Text = 'Sistem bileşenleri taranıyor…'
    Calistir-ArkaPlan 'Sistem sağlık denetimi çalışıyor…' $false @{} '$ArkaPlanSonuc = Olc-SistemSagligi' {
        param($r)
        if (-not $r) { $SaglikOzetMetni.Text = 'Tarama tamamlanamadı; ayrıntı Kayıt bölümünde.'; return }
        Ciz-SaglikSonuclari $r
        Yaz-Log "> Sağlık denetimi tamamlandı ($(@($r).Count) başlık)." 'DeepSkyBlue'
    }
})

$BtnPingOlc.Add_Click({
    $PingSonucListesi.Children.Clear()
    $PingOzetMetni.Text = 'ICMP paketleri gönderiliyor (yaklaşık 2-3 saniye)…'
    Calistir-ArkaPlan 'Ping ve Jitter ölçülüyor…' $false @{} '$ArkaPlanSonuc = Olc-PingJitter 15' {
        param($r)
        if (-not $r) { $PingOzetMetni.Text = 'Ölçüm tamamlanamadı.'; return }
        $PingOzetMetni.Text = 'Her sunucuya 15 ICMP paketi gönderildi. Düşük jitter (<3 ms) ve %0 kayıp rekabetçi oyunlar için idealdir.'
        Ciz-PingSonuclari $r
        foreach ($p in @($r)) {
            Yaz-Log ("> Ping {0} ({1}): ort {2} ms, jitter {3} ms, kayıp %{4}" -f $p.Ad, $p.Adres, $p.OrtMs, $p.JitterMs, $p.KayipYuzde) 'DeepSkyBlue'
        }
    }
})

$BtnDnsOlc.Add_Click({
    $DnsSonucListesi.Children.Clear()
    $script:DnsSonuc = $null
    $DnsOneriMetni.Text = 'Ölçülüyor…'; $DnsOneriKomutu.Text = ''; Guncelle-DnsKopyala
    Calistir-ArkaPlan 'DNS sunucuları ölçülüyor…' $false @{} @'
$d = Al-DnsDurumu
$s = Olc-Dns (Al-DnsAdaylari $d.Gdpi $d.MevcutAdres $d.MevcutPort)
$ArkaPlanSonuc = @{ Durum = $d; Sonuclar = $s; Oneri = (Al-DnsOneri $s $d.Gdpi $d.MevcutAdres) }
'@ {
        param($r)
        if (-not $r) { $DnsOneriMetni.Text = 'Ölçüm tamamlanamadı; ayrıntı Kayıt bölümünde.'; return }
        $DnsModMetni.Text = Dns-ModMetni $r.Durum
        Ciz-DnsSonuclari $r.Sonuclar $r.Durum.MevcutAdres
        $script:DnsSonuc = $r
        $DnsOneriMetni.Text = $r.Oneri.Metin
        $DnsOneriKomutu.Text = [string]$r.Oneri.Komut
        Guncelle-DnsKopyala
        Yaz-Log "> DNS testi: $($r.Oneri.Metin)" 'DeepSkyBlue'
    }
})

$BtnDnsUygula.Add_Click({
    $r = $script:DnsSonuc
    if (-not $r -or -not $r.Oneri.Mod) { return }
    $soru = if ($r.Oneri.Mod -eq 'gdpi') {
        "$($r.Durum.Gdpi.CmdDosyasi) dosyası yedeklenip DNS $($r.Oneri.Aday.Ad) ($($r.Oneri.Aday.Adres):$($r.Oneri.Aday.Port)) yapılacak ve GoodbyeDPI yeniden başlatılacak. İnternet birkaç saniye kesilebilir. Devam edilsin mi?"
    } else {
        "Bağlı ağ kartlarının DNS'i $($r.Oneri.Sunucular -join ', ') yapılacak. Eski ayar yedeklenir, Geri al ile dönülebilir. Devam edilsin mi?"
    }
    if (-not (Onayla $soru 'DNS değiştir')) { return }
    Calistir-ArkaPlan 'DNS değiştiriliyor…' $true @{ DnsOneri = $r.Oneri; DnsGdpi = $r.Durum.Gdpi } @'
$tamam = Uygula-DnsOnerisi $DnsOneri $DnsGdpi
$ArkaPlanSonuc = @{ Tamam = $tamam; Durum = (Al-DnsDurumu) }
'@ {
        param($s)
        $script:DnsSonuc = $null
        $DnsOneriKomutu.Text = ''
        if ($s -and $s.Durum) { $DnsModMetni.Text = Dns-ModMetni $s.Durum }
        $DnsOneriMetni.Text = if ($s -and $s.Tamam) { 'DNS değiştirildi. Yeniden ölçmek için Ölç düğmesine bas.' } else { 'DNS değiştirilemedi; ayrıntı Kayıt bölümünde.' }
        Guncelle-DnsKopyala
    }
})

$BtnDnsKopyala.Add_Click({
    try { [Windows.Clipboard]::SetText($DnsOneriKomutu.Text); Yaz-Log 'Komut panoya kopyalandı.' 'LightGreen' }
    catch { Yaz-Log "Panoya kopyalanamadı: $($_.Exception.Message)" 'Salmon' }
})

$BtnOnarSistem.Add_Click({
    if (-not (Onayla "DISM ve ardından SFC çalıştırılacak. 10-30 dakika sürebilir ve bu sırada pencere kapatılamaz.`nDISM onarım dosyalarını Windows Update'ten indirir; Windows Update kısıtlıysa DISM başarısız olabilir, SFC yine çalışır.`n`nDevam edilsin mi?")) { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Sistem dosyaları onarılıyor (uzun sürer)…' $true @{} 'Onar-SistemDosyalari'
})

$BtnOnarPerf.Add_Click({
    if (-not (Onayla "Performans sayaçları yeniden oluşturulacak ve WMI ile eşitlenecek.`n`nDevam edilsin mi?")) { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Performans sayaçları onarılıyor…' $false @{} 'Onar-PerfSayaclari'
})

$BtnSaat.Add_Click({
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Saat eşitleniyor…' $false @{} 'Esitle-Saat'
})

$BtnTemizleGecici.Add_Click({
    if (-not (Onayla "Temp, Windows\Temp ve çökme dökümü klasörlerindeki dosyalar silinecek. Kullanımdaki dosyalar atlanır.`nSilinen dosyalar GERİ ALINAMAZ.`n`nDevam edilsin mi?")) { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Geçici dosyalar temizleniyor…' $true @{} @'
Yaz-Log '> Geçici dosyalar temizleniyor...' 'DeepSkyBlue'
$b = Temizle-GeciciDosyalar
Yaz-Log ("    {0:N1} MB açıldı (kullanımdaki dosyalar atlandı)." -f ($b / 1MB)) 'LightGreen'
'@
})

$BtnTemizleShader.Add_Click({
    if (-not (Onayla "DirectX (D3DSCache), NVIDIA ve AMD shader önbellekleri temizlenecek.`nOyunların ilk açılışında kısa süreli shader derlemesi yapılabilir; kullanımdaki dosyalar atlanır.`n`nDevam edilsin mi?" 'Shader önbelleği')) { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Shader önbelleği temizleniyor…' $true @{} @'
Yaz-Log '> Shader önbelleği temizleniyor...' 'DeepSkyBlue'
$b = Temizle-ShaderOnbellegi
Yaz-Log ("    {0:N1} MB shader önbelleği temizlendi (kullanımdaki dosyalar atlandı)." -f ($b / 1MB)) 'LightGreen'
'@
})

$BtnDnsOnbellek.Add_Click({
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'DNS önbelleği temizleniyor…' $false @{} 'Temizle-DnsOnbellegi'
})

$pencere.Add_Closing({
    param($s, $e)
    $is = $script:AktifIslem
    if (-not $is) { return }
    if ($is.Kritik) {
        [void][System.Windows.MessageBox]::Show($pencere, 'Uygulama veya geri alma işlemi devam ediyor. Yedeğin bozulmaması için bitmesini bekle.', 'Oyun Ayarları', 'OK', 'Warning')
        $e.Cancel = $true
        return
    }
    $script:Zamanlayici.Stop()
    try { $is.PS.Stop(); $is.PS.Dispose() } catch {}
    try { $is.Runspace.Close(); $is.Runspace.Dispose() } catch {}
    $script:AktifIslem = $null
})

$pencere.Add_ContentRendered({
    $pencere.Topmost = $true; $pencere.Activate(); $pencere.Topmost = $false
    if ($ArayuzTesti) { return }
    Baslat-Kontrol @'
$os = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
Yaz-Log "Bilgisayar: $env:COMPUTERNAME   Windows: $os" 'Gray'
'@
})

function Sigdir-Pencere([Windows.Rect]$Alan) {
    if ($pencere.Width -gt $Alan.Width)   { $pencere.Width  = $Alan.Width }
    if ($pencere.Height -gt $Alan.Height) { $pencere.Height = $Alan.Height }
    $pencere.WindowStartupLocation = 'Manual'
    $pencere.Left = $Alan.Left + [Math]::Max(0, ($Alan.Width - $pencere.Width) / 2)
    $pencere.Top  = $Alan.Top  + [Math]::Max(0, ($Alan.Height - $pencere.Height) / 2)
}

if (-not $ArayuzTesti) {
    Sigdir-Pencere ([System.Windows.SystemParameters]::WorkArea)
    [void]$pencere.ShowDialog()
}
