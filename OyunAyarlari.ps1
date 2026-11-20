# =====================================================================
#  Oyun & Gizlilik Ayarlari  -  tek tikla uygula / kontrol et / geri al
#  Baslat.cmd ile acilir (yonetici olarak). Windows 10 / 11.
#  Her "Uygula" oncesi degisecek her degerin eski hali Yedekler\ klasorune
#  JSON olarak kaydedilir; "Geri Al" bu yedekten birebir geri yukler.
# =====================================================================
param([switch]$SadeceKontrol)

$ErrorActionPreference = 'Continue'
$Kok = Split-Path -Parent $MyInvocation.MyCommand.Path
$YedekKlasoru = Join-Path $Kok 'Yedekler'

# ---------------------------------------------------------------------
#  Yardimcilar
# ---------------------------------------------------------------------
function Test-Yonetici {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

$script:LogKutusu = $null
function Yaz-Log([string]$Metin, [string]$Renk = 'Gainsboro') {
    if ($script:LogKutusu) {
        $script:LogKutusu.SelectionStart = $script:LogKutusu.TextLength
        $script:LogKutusu.SelectionColor = [Drawing.Color]::FromName($Renk)
        $script:LogKutusu.AppendText($Metin + "`r`n")
        $script:LogKutusu.ScrollToCaret()
        [Windows.Forms.Application]::DoEvents()
    } else {
        Write-Host $Metin
    }
}

function Oku-Reg($Yol, $Ad) {
    $k = Get-Item -LiteralPath $Yol -ErrorAction SilentlyContinue
    if ($k -and ($k.GetValueNames() -contains $Ad)) {
        return @{ Vardi = $true; Tip = $k.GetValueKind($Ad).ToString(); Deger = $k.GetValue($Ad, $null, 'DoNotExpandEnvironmentNames') }
    }
    return @{ Vardi = $false }
}

function Yaz-Reg($Yol, $Ad, $Tip, $Deger) {
    if (-not (Test-Path -LiteralPath $Yol)) { New-Item -Path $Yol -Force | Out-Null }
    New-ItemProperty -LiteralPath $Yol -Name $Ad -PropertyType $Tip -Value $Deger -Force | Out-Null
}

# Kayit defteri ogesini uygula, eski halini yedek listesine ekle
function Uygula-Reg($Oge, $Yedek) {
    $once = Oku-Reg $Oge.Yol $Oge.Ad
    if ($once.Vardi -and "$($once.Deger)" -eq "$($Oge.Deger)") { return $false }
    $Yedek.Add(@{ Tur = 'Reg'; Yol = $Oge.Yol; Ad = $Oge.Ad; Vardi = $once.Vardi; Tip = $once.Tip; Deger = $once.Deger }) | Out-Null
    Yaz-Reg $Oge.Yol $Oge.Ad $Oge.Tip $Oge.Deger
    return $true
}

function Servis-Yolu($Ad) { "HKLM:\SYSTEM\CurrentControlSet\Services\$Ad" }

function Uygula-Servis($Oge, $Yedek) {
    $yol = Servis-Yolu $Oge.Ad
    if (-not (Test-Path $yol)) { return $false }
    $start = (Get-ItemProperty $yol -ErrorAction SilentlyContinue).Start
    if ($start -eq $Oge.Start) { return $false }
    $gecikmeli = (Get-ItemProperty $yol -ErrorAction SilentlyContinue).DelayedAutostart
    $Yedek.Add(@{ Tur = 'Servis'; Ad = $Oge.Ad; Start = $start; DelayedAutostart = $gecikmeli }) | Out-Null
    Set-ItemProperty $yol -Name Start -Value $Oge.Start -Type DWord
    if ($Oge.Start -eq 4) { Stop-Service -Name $Oge.Ad -Force -ErrorAction SilentlyContinue }
    return $true
}

function Bul-Gorev($Oge) {
    if ($Oge.Yol) { Get-ScheduledTask -TaskPath $Oge.Yol -TaskName $Oge.Ad -ErrorAction SilentlyContinue }
    else { Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -like $Oge.Ad } }
}

function Uygula-Gorev($Oge, $Yedek) {
    $degisti = $false
    foreach ($g in @(Bul-Gorev $Oge)) {
        if ($g.State -eq 'Disabled') { continue }
        $Yedek.Add(@{ Tur = 'Gorev'; Yol = $g.TaskPath; Ad = $g.TaskName }) | Out-Null
        $g | Disable-ScheduledTask -ErrorAction SilentlyContinue | Out-Null
        $degisti = $true
    }
    return $degisti
}

function Uygula-Ozellik($Oge, $Yedek) {
    $f = Get-WindowsOptionalFeature -Online -FeatureName $Oge.Ad -ErrorAction SilentlyContinue
    if (-not $f -or $f.State -ne 'Enabled') { return $false }
    $Yedek.Add(@{ Tur = 'Ozellik'; Ad = $Oge.Ad }) | Out-Null
    Disable-WindowsOptionalFeature -Online -FeatureName $Oge.Ad -NoRestart -ErrorAction SilentlyContinue | Out-Null
    return $true
}

# Tek bir ogenin hedef durumda olup olmadigi ($true / $false / $null = bu bilgisayarda yok)
function Kontrol-Oge($Oge) {
    switch ($Oge.Tur) {
        'Reg' {
            $o = Oku-Reg $Oge.Yol $Oge.Ad
            return ($o.Vardi -and "$($o.Deger)" -eq "$($Oge.Deger)")
        }
        'Servis' {
            $yol = Servis-Yolu $Oge.Ad
            if (-not (Test-Path $yol)) { return $null }
            return ((Get-ItemProperty $yol).Start -eq $Oge.Start)
        }
        'Gorev' {
            $g = @(Bul-Gorev $Oge)
            if (-not $g) { return $null }
            return (-not ($g | Where-Object State -ne 'Disabled'))
        }
        'Ozellik' {
            $f = Get-WindowsOptionalFeature -Online -FeatureName $Oge.Ad -ErrorAction SilentlyContinue
            if (-not $f) { return $null }
            return ($f.State -ne 'Enabled')
        }
        'Ozel' { return (& $Oge.Kontrol) }
    }
}

function Uygula-Oge($Oge, $Yedek) {
    switch ($Oge.Tur) {
        'Reg'     { return (Uygula-Reg $Oge $Yedek) }
        'Servis'  { return (Uygula-Servis $Oge $Yedek) }
        'Gorev'   { return (Uygula-Gorev $Oge $Yedek) }
        'Ozellik' { return (Uygula-Ozellik $Oge $Yedek) }
        'Ozel'    { return (& $Oge.Uygula $Yedek) }
    }
}

# Kisa adlar: R/S/G gibi tek harfler PowerShell'de hazir takma ad (r = Invoke-History), o yuzden iki harf
function Rk($Yol, $Ad, $Deger, $Tip = 'DWord') { @{ Tur = 'Reg'; Yol = $Yol; Ad = $Ad; Deger = $Deger; Tip = $Tip } }
function Sk($Ad, $Start) { @{ Tur = 'Servis'; Ad = $Ad; Start = $Start } }
function Gk($Ad, $Yol = $null) { @{ Tur = 'Gorev'; Ad = $Ad; Yol = $Yol } }
function Ok($Ad) { @{ Tur = 'Ozellik'; Ad = $Ad } }

# ---------------------------------------------------------------------
#  Ozel ogeler (donanima gore degisen ayarlar)
# ---------------------------------------------------------------------
$AgGucDeseni = 'Energy[- ]Efficient Ethernet|Green Ethernet|Advanced EEE|Power Saving Mode|PCI Express Link Power Saving|System Idle Power Saver|Ultra Low Power Mode|Gigabit Lite'
$KapaliDeseni = '^(Off|Disabled|Kapal.|Devre D..i)$'

function AgGuc-Hedefler {
    foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)) {
        foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match $AgGucDeseni })) {
            $kapali = $p.ValidDisplayValues | Where-Object { $_ -match $KapaliDeseni } | Select-Object -First 1
            if ($kapali) { [pscustomobject]@{ Kart = $a.Name; Ozellik = $p; Kapali = $kapali } }
        }
    }
}

$OzelAgGuc = @{
    Tur = 'Ozel'
    Kontrol = { $h = @(AgGuc-Hedefler); if (-not $h) { return $null }; return (-not ($h | Where-Object { $_.Ozellik.DisplayValue -ne $_.Kapali })) }
    Uygula = {
        param($Yedek)
        $degisti = $false
        foreach ($h in @(AgGuc-Hedefler)) {
            if ($h.Ozellik.DisplayValue -eq $h.Kapali) { continue }
            $Yedek.Add(@{ Tur = 'AgOzellik'; Kart = $h.Kart; Anahtar = $h.Ozellik.RegistryKeyword; Deger = $h.Ozellik.DisplayValue }) | Out-Null
            Set-NetAdapterAdvancedProperty -Name $h.Kart -RegistryKeyword $h.Ozellik.RegistryKeyword -DisplayValue $h.Kapali -NoRestart -ErrorAction SilentlyContinue
            Yaz-Log "    $($h.Kart): $($h.Ozellik.DisplayName) -> $($h.Kapali)" 'Gray'
            $degisti = $true
        }
        foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)) {
            $pm = Get-NetAdapterPowerManagement -Name $a.Name -ErrorAction SilentlyContinue
            if ($pm -and $pm.AllowComputerToTurnOffDevice -eq 'Enabled') {
                $Yedek.Add(@{ Tur = 'AgGucYonetimi'; Kart = $a.Name }) | Out-Null
                Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Disabled -NoRestart -ErrorAction SilentlyContinue
                $degisti = $true
            }
        }
        if ($degisti) { Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Restart-NetAdapter -Confirm:$false -ErrorAction SilentlyContinue }
        return $degisti
    }
}

function NetBIOS-Arabirimleri { Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' -ErrorAction SilentlyContinue }
$OzelNetBIOS = @{
    Tur = 'Ozel'
    Kontrol = { -not (NetBIOS-Arabirimleri | Where-Object { (Get-ItemProperty $_.PSPath).NetbiosOptions -ne 2 }) }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($i in NetBIOS-Arabirimleri) {
            $yol = $i.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::', 'Registry::'
            if (Uygula-Reg (Rk $yol 'NetbiosOptions' 2) $Yedek) { $d = $true }
        }
        return $d
    }
}

$UsbGrup = '2a737441-1930-4402-8d77-b2bebba308a3'; $UsbAyar = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
function Oku-UsbAskiya {
    $s = powercfg /query SCHEME_CURRENT $UsbGrup $UsbAyar 2>$null | Select-String 'Current AC Power Setting Index'
    if ($s) { [Convert]::ToInt32(($s.Line -replace '.*:\s*', ''), 16) } else { $null }
}
$OzelUsb = @{
    Tur = 'Ozel'
    Kontrol = { $v = Oku-UsbAskiya; if ($null -eq $v) { return $null }; return ($v -eq 0) }
    Uygula = {
        param($Yedek)
        $v = Oku-UsbAskiya
        if ($null -eq $v -or $v -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'UsbAskiya'; Deger = $v }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $UsbGrup $UsbAyar 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

function GirisCihazi-Hedefler {
    $idler = @{}
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Class -in 'Mouse', 'Keyboard', 'HIDClass', 'USB' } |
        ForEach-Object { $idler[$_.InstanceId.ToUpper()] = $true }
    Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue |
        Where-Object { $idler.ContainsKey(($_.InstanceName -replace '_\d+$', '').ToUpper()) }
}
$OzelGirisCihazi = @{
    Tur = 'Ozel'
    Kontrol = { $h = @(GirisCihazi-Hedefler); if (-not $h) { return $null }; return (-not ($h | Where-Object Enable)) }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($c in @(GirisCihazi-Hedefler | Where-Object Enable)) {
            $Yedek.Add(@{ Tur = 'CihazGuc'; Ornek = $c.InstanceName }) | Out-Null
            $c | Set-CimInstance -Property @{ Enable = $false } -ErrorAction SilentlyContinue
            $d = $true
        }
        return $d
    }
}

$OzelBellekSikistirma = @{
    Tur = 'Ozel'
    Kontrol = { (Get-MMAgent -ErrorAction SilentlyContinue).MemoryCompression -eq $true }
    Uygula = {
        param($Yedek)
        if ((Get-MMAgent).MemoryCompression) { return $false }
        $Yedek.Add(@{ Tur = 'BellekSikistirma'; Deger = $false }) | Out-Null
        Enable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue
        return $true
    }
}

function DNS-Kartlari { Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' }
$CloudflareDNS = @('1.1.1.1', '1.0.0.1')
$OzelDNS = @{
    Tur = 'Ozel'
    Kontrol = { $k = @(DNS-Kartlari); if (-not $k) { return $null }; -not ($k | Where-Object { ((Get-DnsClientServerAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4).ServerAddresses -join ',') -ne ($CloudflareDNS -join ',') }) }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($k in @(DNS-Kartlari)) {
            $simdi = @((Get-DnsClientServerAddress -InterfaceIndex $k.ifIndex -AddressFamily IPv4).ServerAddresses)
            if (($simdi -join ',') -eq ($CloudflareDNS -join ',')) { continue }
            $statik = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($k.InterfaceGuid)" -ErrorAction SilentlyContinue).NameServer
            $Yedek.Add(@{ Tur = 'DNS'; Kart = $k.Name; Statik = [bool]$statik; Sunucular = $simdi }) | Out-Null
            Set-DnsClientServerAddress -InterfaceIndex $k.ifIndex -ServerAddresses $CloudflareDNS
            $d = $true
        }
        if ($d) { ipconfig /flushdns | Out-Null }
        return $d
    }
}

function Oku-AutoTuning { ((netsh int tcp show global | Select-String 'Auto-Tuning') -replace '.*:\s*', '').Trim() }
$OzelAutoTuning = @{
    Tur = 'Ozel'
    Kontrol = { (Oku-AutoTuning) -eq 'disabled' }
    Uygula = {
        param($Yedek)
        $v = Oku-AutoTuning
        if ($v -eq 'disabled') { return $false }
        $Yedek.Add(@{ Tur = 'AutoTuning'; Deger = $v }) | Out-Null
        netsh int tcp set global autotuninglevel=disabled | Out-Null
        return $true
    }
}

# ---------------------------------------------------------------------
#  Ayar gruplari
# ---------------------------------------------------------------------
$P  = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows'
$CU = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
$CDM = "$CU\ContentDeliveryManager"

$Gruplar = @(
    @{ Id = 'gizlilik'; Varsayilan = $true; Ad = 'Gizlilik ve telemetri'
       Aciklama = 'Telemetri en düşük seviye, reklam kimliği, etkinlik geçmişi, önerilen/otomatik yüklenen uygulamalar, Bing/Cortana araması, yazma ve mürekkep verisi, geri bildirim istekleri, hata raporlama ve güncellemelerin P2P paylaşımı kapatılır. Windows Update, Defender ve Store etkilenmez.'
       Ogeler = @(
        (Rk "$P\DataCollection" 'AllowTelemetry' 0), (Rk "$P\DataCollection" 'DoNotShowFeedbackNotifications' 1),
        (Rk "$P\DataCollection" 'AllowDeviceNameInTelemetry' 0), (Rk "$P\DataCollection" 'LimitDiagnosticLogCollection' 1),
        (Rk "$P\DataCollection" 'LimitDumpCollection' 1), (Rk "$P\DataCollection" 'DisableOneSettingsDownloads' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows' 'CEIPEnable' 0),
        (Rk "$P\AppCompat" 'AITEnable' 0), (Rk "$P\AppCompat" 'DisableInventory' 1), (Rk "$P\AppCompat" 'DisableUAR' 1),
        (Rk "$P\Windows Error Reporting" 'Disabled' 1),
        (Rk "$P\AdvertisingInfo" 'DisabledByGroupPolicy' 1), (Rk "$CU\AdvertisingInfo" 'Enabled' 0),
        (Rk "$P\System" 'EnableActivityFeed' 0), (Rk "$P\System" 'PublishUserActivities' 0), (Rk "$P\System" 'UploadUserActivities' 0),
        (Rk "$P\CloudContent" 'DisableWindowsConsumerFeatures' 1), (Rk "$P\CloudContent" 'DisableSoftLanding' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableTailoredExperiencesWithDiagnosticData' 1),
        (Rk $CDM 'SilentInstalledAppsEnabled' 0), (Rk $CDM 'SystemPaneSuggestionsEnabled' 0), (Rk $CDM 'SoftLandingEnabled' 0),
        (Rk $CDM 'SubscribedContent-338388Enabled' 0), (Rk $CDM 'SubscribedContent-338389Enabled' 0),
        (Rk $CDM 'SubscribedContent-353694Enabled' 0), (Rk $CDM 'SubscribedContent-353696Enabled' 0),
        (Rk "$P\Windows Search" 'AllowCortana' 0), (Rk "$P\Windows Search" 'DisableWebSearch' 1), (Rk "$P\Windows Search" 'ConnectedSearchUseWeb' 0),
        (Rk "$CU\Search" 'BingSearchEnabled' 0), (Rk "$CU\Search" 'CortanaConsent' 0),
        (Rk 'HKCU:\Software\Microsoft\InputPersonalization' 'RestrictImplicitInkCollection' 1),
        (Rk 'HKCU:\Software\Microsoft\InputPersonalization' 'RestrictImplicitTextCollection' 1),
        (Rk 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore' 'HarvestContacts' 0),
        (Rk 'HKCU:\Software\Microsoft\Personalization\Settings' 'AcceptedPrivacyPolicy' 0),
        (Rk 'HKCU:\Software\Microsoft\Input\TIPC' 'Enabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 0),
        (Rk "$CU\Explorer\Advanced" 'Start_TrackProgs' 0),
        (Rk "$P\DeliveryOptimization" 'DODownloadMode' 0)
       ) },

    @{ Id = 'oyun'; Varsayilan = $true; Ad = 'Oyun ayarları'
       Aciklama = 'Oyun Modu açık, arka planda oyun kaydı (Game DVR) kapalı, donanım hızlandırmalı GPU zamanlaması (HAGS) açık, fare ivmesi kapalı, multimedya zamanlayıcısında oyunlara biraz daha CPU payı. Fare ivmesi oturumu kapatıp açınca geçerli olur, HAGS yeniden başlatma ister.'
       Ogeler = @(
        (Rk 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1), (Rk 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1),
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0), (Rk "$CU\GameDVR" 'AppCaptureEnabled' 0), (Rk "$P\GameDVR" 'AllowGameDVR' 0),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2),
        (Rk 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' 'String'), (Rk 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'), (Rk 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' 'String'),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 10),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority' 8),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Priority' 6),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Scheduling Category' 'High' 'String'),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'SFIO Priority' 'High' 'String')
       ) },

    @{ Id = 'servis'; Varsayilan = $true; Ad = 'Telemetri servisleri'
       Aciklama = 'DiagTrack (telemetri toplayıcı) ve dmwappushservice kapatılır. Çevrimdışı haritalar servisi (MapsBroker) sadece gerekince çalışır.'
       Ogeler = @( (Sk 'DiagTrack' 4), (Sk 'dmwappushservice' 4), (Sk 'MapsBroker' 3) ) },

    @{ Id = 'gorev'; Varsayilan = $true; Ad = 'Veri toplayan zamanlanmış görevler'
       Aciklama = 'Uyumluluk telemetrisi, Müşteri Deneyimi Programı, disk tanılama veri toplayıcı, Office performans izleyicisi, Chrome kullanım verisi görevleri, Haritalar bildirimleri ve uzaktan ayar indirme görevi kapatılır. Bilgisayarda olmayan görevler atlanır. Tarayıcı ve Office güncelleme görevlerine dokunulmaz.'
       Ogeler = @(
        (Gk 'Microsoft Compatibility Appraiser' '\Microsoft\Windows\Application Experience\'), (Gk 'ProgramDataUpdater' '\Microsoft\Windows\Application Experience\'),
        (Gk 'MareBackup' '\Microsoft\Windows\Application Experience\'),
        (Gk 'Consolidator' '\Microsoft\Windows\Customer Experience Improvement Program\'), (Gk 'UsbCeip' '\Microsoft\Windows\Customer Experience Improvement Program\'),
        (Gk 'Proxy' '\Microsoft\Windows\Autochk\'),
        (Gk 'Microsoft-Windows-DiskDiagnosticDataCollector' '\Microsoft\Windows\DiskDiagnostic\'),
        (Gk 'MapsToastTask' '\Microsoft\Windows\Maps\'), (Gk 'RefreshCache' '\Microsoft\Windows\Flighting\OneSettings\'),
        (Gk 'Office Performance Monitor' '\Microsoft\Office\'),
        (Gk 'RunPlatformExperienceHelper_*')
       ) },

    @{ Id = 'ag'; Varsayilan = $true; Ad = 'Ağ: NetBIOS, LLMNR ve kart güç tasarrufu'
       Aciklama = 'Eski isim çözümleme protokolleri NetBIOS ve LLMNR kapatılır (güvenlik). Ağ kartındaki güç tasarrufu özellikleri (Energy Efficient Ethernet, Green Ethernet, PCIe güç tasarrufu vb.) kartta varsa kapatılır. İnternet birkaç saniye kopabilir.'
       Ogeler = @( $OzelNetBIOS, (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast' 0), $OzelAgGuc ) },

    @{ Id = 'dns'; Varsayilan = $false; Ad = 'DNS: Cloudflare (1.1.1.1)'
       Aciklama = 'Bağlı kablolu/kablosuz kartların DNS sunucusu 1.1.1.1 ve 1.0.0.1 yapılır. Şirket veya okul ağındaysan işaretleme.'
       Ogeler = @( $OzelDNS ) },

    @{ Id = 'guc'; Varsayilan = $true; Ad = 'USB güç tasarrufu (fare/klavye gecikmesi)'
       Aciklama = 'Güç planında USB seçici askıya alma kapatılır ve fare, klavye, USB denetleyicileri için "güç tasarrufu için bilgisayar bu aygıtı kapatabilir" seçeneği kaldırılır. Dizüstü bilgisayarda pil süresini biraz kısaltabilir.'
       Ogeler = @( $OzelUsb, $OzelGirisCihazi ) },

    @{ Id = 'guvenlik'; Varsayilan = $true; Ad = 'Güvenlik ve sistem düzeltmeleri'
       Aciklama = 'Kullanıcı Hesabı Denetimi (UAC) varsayılan seviyede açılır, sunucu ayarı LargeSystemCache kapatılır, bellek sıkıştırma açılır, Edge açılışta ve kapatınca arka planda çalışmaz, Internet Explorer 11 / Work Folders / PowerShell 2.0 kaldırılır. UAC ve özellikler yeniden başlatma ister.'
       Ogeler = @(
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'ConsentPromptBehaviorAdmin' 5),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'PromptOnSecureDesktop' 1),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'LargeSystemCache' 0),
        $OzelBellekSikistirma,
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled' 0),
        (Ok 'Internet-Explorer-Optional-amd64'), (Ok 'WorkFolders-Client'), (Ok 'MicrosoftWindowsPowerShellV2Root')
       ) },

    @{ Id = 'surucu'; Varsayilan = $false; Ad = 'Windows Update sürücü değiştirmesin'
       Aciklama = 'Windows Update elle kurduğun sürücüleri (NVIDIA vb.) eski sürümlerle değiştirmez. Bundan sonra sürücüleri elle güncellemen gerekir.'
       Ogeler = @( (Rk "$P\WindowsUpdate" 'ExcludeWUDriversInQualityUpdate' 1), (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 0) ) },

    @{ Id = 'tcp'; Varsayilan = $false; Ad = 'Düşük gecikme: TCP Auto-Tuning kapalı'
       Aciklama = 'Yükleme yaparken ping artışını azaltır (bizim ölçümde +21 ms yerine +7 ms). Ama tek bağlantılı indirmeleri (tarayıcıdan dosya, yurt dışı sunucular) yavaşlatabilir. Steam gibi çok bağlantılı indirmeler etkilenmez.'
       Ogeler = @( $OzelAutoTuning ) }
)

# ---------------------------------------------------------------------
#  Kontrol / Uygula / Geri Al
# ---------------------------------------------------------------------
function Kontrol-Grup($Grup) {
    $tamam = 0; $toplam = 0
    foreach ($o in $Grup.Ogeler) {
        $s = Kontrol-Oge $o
        if ($null -eq $s) { continue }
        $toplam++; if ($s) { $tamam++ }
    }
    return @{ Tamam = $tamam; Toplam = $toplam }
}

function Kontrol-Hepsi {
    Yaz-Log '--- Mevcut durum ---' 'DeepSkyBlue'
    foreach ($g in $Gruplar) {
        $k = Kontrol-Grup $g
        $renk = if ($k.Toplam -eq 0) { 'Gray' } elseif ($k.Tamam -eq $k.Toplam) { 'LightGreen' } elseif ($k.Tamam -eq 0) { 'Salmon' } else { 'Gold' }
        $durum = if ($k.Toplam -eq 0) { 'bu bilgisayarda uygulanacak bir şey yok' } else { "$($k.Tamam)/$($k.Toplam) uygulanmış" }
        Yaz-Log ("  {0,-48} {1}" -f $g.Ad, $durum) $renk
    }
}

function Olustur-GeriYuklemeNoktasi {
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        $once = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue).Count
        Checkpoint-Computer -Description 'Oyun Ayarlari oncesi' -RestorePointType MODIFY_SETTINGS -WarningAction SilentlyContinue -ErrorAction Stop
        if (@(Get-ComputerRestorePoint -ErrorAction SilentlyContinue).Count -gt $once) { Yaz-Log 'Geri yükleme noktası oluşturuldu.' 'LightGreen' }
        else { Yaz-Log 'Windows son 24 saatte zaten bir geri yükleme noktası oluşturmuş, yenisi atlandı. Yine de kendi yedeğimiz alınacak.' 'Gold' }
    } catch { Yaz-Log "Geri yükleme noktası oluşturulamadı: $($_.Exception.Message). Kendi yedeğimiz yine de alınacak." 'Gold' }
}

function Uygula-Gruplar($Secilen, [bool]$GeriYuklemeNoktasi) {
    if ($GeriYuklemeNoktasi) { Olustur-GeriYuklemeNoktasi }
    $yedek = New-Object System.Collections.ArrayList
    foreach ($g in $Secilen) {
        Yaz-Log "> $($g.Ad)" 'DeepSkyBlue'
        $sayi = 0
        foreach ($o in $g.Ogeler) {
            try { if (Uygula-Oge $o $yedek) { $sayi++ } }
            catch { Yaz-Log "    Hata: $($_.Exception.Message)" 'Salmon' }
        }
        Yaz-Log ("    {0} değişiklik" -f $sayi) $(if ($sayi) { 'LightGreen' } else { 'Gray' })
    }
    if ($yedek.Count -eq 0) { Yaz-Log 'Değişecek bir şey yoktu, yedek dosyası oluşturulmadı.' 'Gray'; return }
    if (-not (Test-Path $YedekKlasoru)) { New-Item $YedekKlasoru -ItemType Directory | Out-Null }
    $dosya = Join-Path $YedekKlasoru ("yedek-{0}-{1}.json" -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $yedek | ConvertTo-Json -Depth 6 | Set-Content -Path $dosya -Encoding UTF8
    Yaz-Log "Yedek kaydedildi: $dosya" 'LightGreen'
    Yaz-Log 'Bazı ayarların tam geçerli olması için bilgisayarı yeniden başlat.' 'Gold'
}

function GeriAl-Yedek($Dosya) {
    $kayitlar = @(Get-Content $Dosya -Raw -Encoding UTF8 | ConvertFrom-Json)
    [array]::Reverse($kayitlar)
    Yaz-Log "Geri alınıyor: $(Split-Path $Dosya -Leaf) ($($kayitlar.Count) kayıt)" 'DeepSkyBlue'
    $agYenile = $false
    foreach ($k in $kayitlar) {
        try {
            switch ($k.Tur) {
                'Reg' {
                    if ($k.Vardi) {
                        $deger = $k.Deger
                        if ($k.Tip -eq 'Binary') { $deger = [byte[]]$k.Deger }
                        if ($k.Tip -eq 'MultiString') { $deger = [string[]]$k.Deger }
                        Yaz-Reg $k.Yol $k.Ad $k.Tip $deger
                    } else { Remove-ItemProperty -LiteralPath $k.Yol -Name $k.Ad -ErrorAction SilentlyContinue }
                }
                'Servis' {
                    $yol = Servis-Yolu $k.Ad
                    Set-ItemProperty $yol -Name Start -Value $k.Start -Type DWord
                    if ($null -ne $k.DelayedAutostart) { Set-ItemProperty $yol -Name DelayedAutostart -Value $k.DelayedAutostart -Type DWord }
                }
                'Gorev'      { Enable-ScheduledTask -TaskPath $k.Yol -TaskName $k.Ad -ErrorAction SilentlyContinue | Out-Null }
                'Ozellik'    { Enable-WindowsOptionalFeature -Online -FeatureName $k.Ad -All -NoRestart -ErrorAction SilentlyContinue | Out-Null }
                'AgOzellik'  { Set-NetAdapterAdvancedProperty -Name $k.Kart -RegistryKeyword $k.Anahtar -DisplayValue $k.Deger -NoRestart -ErrorAction SilentlyContinue; $agYenile = $true }
                'AgGucYonetimi' { Set-NetAdapterPowerManagement -Name $k.Kart -AllowComputerToTurnOffDevice Enabled -NoRestart -ErrorAction SilentlyContinue; $agYenile = $true }
                'UsbAskiya'  { powercfg /setacvalueindex SCHEME_CURRENT $UsbGrup $UsbAyar $k.Deger | Out-Null; powercfg /setactive SCHEME_CURRENT | Out-Null }
                'CihazGuc'   { Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable | Where-Object InstanceName -eq $k.Ornek | Set-CimInstance -Property @{ Enable = $true } -ErrorAction SilentlyContinue }
                'BellekSikistirma' { Disable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue }
                'DNS' {
                    $kart = Get-NetAdapter -Name $k.Kart -ErrorAction SilentlyContinue
                    if ($kart) {
                        if ($k.Statik) { Set-DnsClientServerAddress -InterfaceIndex $kart.ifIndex -ServerAddresses @($k.Sunucular) }
                        else { Set-DnsClientServerAddress -InterfaceIndex $kart.ifIndex -ResetServerAddresses }
                    }
                }
                'AutoTuning' { netsh int tcp set global autotuninglevel=$($k.Deger) | Out-Null }
            }
        } catch { Yaz-Log "    Hata ($($k.Tur) $($k.Ad)): $($_.Exception.Message)" 'Salmon' }
    }
    if ($agYenile) { Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Restart-NetAdapter -Confirm:$false -ErrorAction SilentlyContinue }
    ipconfig /flushdns | Out-Null
    Yaz-Log 'Geri alma tamamlandı. Bilgisayarı yeniden başlat.' 'LightGreen'
}

# ---------------------------------------------------------------------
#  Komut satiri modu (test icin): yalnizca durumu yazar, hicbir sey degistirmez
# ---------------------------------------------------------------------
if ($SadeceKontrol) { Kontrol-Hepsi; return }

# ---------------------------------------------------------------------
#  Arayuz
# ---------------------------------------------------------------------
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

# Arkadaki PowerShell konsolunu gizle; pencereyi her durumda gorunur yap
# (gizli baslatilan bir islemde Windows ilk pencereyi de gizli acar)
Add-Type -Namespace OyunAyarlari -Name Pencere -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
'@
[void][OyunAyarlari.Pencere]::ShowWindow([OyunAyarlari.Pencere]::GetConsoleWindow(), 0)

if (-not (Test-Yonetici)) {
    [Windows.Forms.MessageBox]::Show('Bu araç yönetici olarak çalışmalı. Lütfen Baslat.cmd ile aç.', 'Oyun Ayarları', 'OK', 'Warning') | Out-Null
    return
}

$koyu = [Drawing.Color]::FromArgb(32, 32, 36); $panel = [Drawing.Color]::FromArgb(44, 44, 50); $yazi = [Drawing.Color]::Gainsboro
$yazitipi = New-Object Drawing.Font('Segoe UI', 10)

$form = New-Object Windows.Forms.Form
$form.Text = 'Oyun ve Gizlilik Ayarları'
$form.Size = New-Object Drawing.Size(980, 680); $form.MinimumSize = $form.Size
$form.StartPosition = 'CenterScreen'; $form.BackColor = $koyu; $form.ForeColor = $yazi; $form.Font = $yazitipi

$baslik = New-Object Windows.Forms.Label
$baslik.Text = 'Uygulanacak ayar gruplarını seç. Her uygulamadan önce mevcut değerler Yedekler klasörüne kaydedilir.'
$baslik.Location = New-Object Drawing.Point(16, 12); $baslik.Size = New-Object Drawing.Size(940, 24)
$form.Controls.Add($baslik)

$liste = New-Object Windows.Forms.CheckedListBox
$liste.Location = New-Object Drawing.Point(16, 44); $liste.Size = New-Object Drawing.Size(420, 300)
$liste.BackColor = $panel; $liste.ForeColor = $yazi; $liste.BorderStyle = 'None'; $liste.CheckOnClick = $true
foreach ($g in $Gruplar) { [void]$liste.Items.Add($g.Ad, $g.Varsayilan) }
$form.Controls.Add($liste)

$aciklama = New-Object Windows.Forms.TextBox
$aciklama.Location = New-Object Drawing.Point(452, 44); $aciklama.Size = New-Object Drawing.Size(500, 300)
$aciklama.Multiline = $true; $aciklama.ReadOnly = $true; $aciklama.BorderStyle = 'None'
$aciklama.BackColor = $panel; $aciklama.ForeColor = $yazi
$aciklama.Text = 'Bir grubun üzerine tıklayınca ne yaptığı burada görünür.'
$form.Controls.Add($aciklama)
$liste.Add_SelectedIndexChanged({ if ($liste.SelectedIndex -ge 0) { $aciklama.Text = $Gruplar[$liste.SelectedIndex].Aciklama } })

$grn = New-Object Windows.Forms.CheckBox
$grn.Text = 'Önce Windows geri yükleme noktası oluştur'; $grn.Checked = $true
$grn.Location = New-Object Drawing.Point(16, 352); $grn.Size = New-Object Drawing.Size(420, 26)
$form.Controls.Add($grn)

function Yeni-Buton($Metin, $X, $Renk) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Metin; $b.Location = New-Object Drawing.Point($X, 386); $b.Size = New-Object Drawing.Size(220, 40)
    $b.FlatStyle = 'Flat'; $b.BackColor = $Renk; $b.ForeColor = [Drawing.Color]::White
    $b.FlatAppearance.BorderSize = 0
    $form.Controls.Add($b); return $b
}
$btnUygula = Yeni-Buton 'Seçilenleri Uygula' 16  ([Drawing.Color]::FromArgb(46, 125, 50))
$btnKontrol = Yeni-Buton 'Durumu Kontrol Et' 248 ([Drawing.Color]::FromArgb(21, 101, 192))
$btnGeriAl = Yeni-Buton 'Yedekten Geri Al'   480 ([Drawing.Color]::FromArgb(183, 28, 28))

$log = New-Object Windows.Forms.RichTextBox
$log.Location = New-Object Drawing.Point(16, 438); $log.Size = New-Object Drawing.Size(936, 186)
$log.Anchor = 'Top,Bottom,Left,Right'; $log.ReadOnly = $true; $log.BorderStyle = 'None'
$log.BackColor = [Drawing.Color]::FromArgb(20, 20, 24); $log.ForeColor = $yazi; $log.Font = New-Object Drawing.Font('Consolas', 9.5)
$form.Controls.Add($log)
$script:LogKutusu = $log

function Kilitle([bool]$k) { $btnUygula.Enabled = -not $k; $btnKontrol.Enabled = -not $k; $btnGeriAl.Enabled = -not $k; $form.Cursor = $(if ($k) { 'WaitCursor' } else { 'Default' }) }

$btnKontrol.Add_Click({ Kilitle $true; Kontrol-Hepsi; Kilitle $false })

$btnUygula.Add_Click({
    $secilen = @(); foreach ($i in $liste.CheckedIndices) { $secilen += $Gruplar[$i] }
    if (-not $secilen) { [Windows.Forms.MessageBox]::Show('Hiçbir grup seçilmedi.', 'Oyun Ayarları') | Out-Null; return }
    $onay = [Windows.Forms.MessageBox]::Show(("Şu gruplar uygulanacak:`n`n- " + (($secilen | ForEach-Object { $_.Ad }) -join "`n- ") + "`n`nDevam edilsin mi?"), 'Oyun Ayarları', 'YesNo', 'Question')
    if ($onay -ne 'Yes') { return }
    Kilitle $true; Uygula-Gruplar $secilen $grn.Checked; Kontrol-Hepsi; Kilitle $false
})

$btnGeriAl.Add_Click({
    $ac = New-Object Windows.Forms.OpenFileDialog
    $ac.Title = 'Geri alınacak yedeği seç'; $ac.Filter = 'Yedek (*.json)|*.json'
    $ac.InitialDirectory = $(if (Test-Path $YedekKlasoru) { $YedekKlasoru } else { $Kok })
    if ($ac.ShowDialog() -ne 'OK') { return }
    $onay = [Windows.Forms.MessageBox]::Show("Bu yedekteki tüm değerler eski haline döndürülecek:`n$($ac.FileName)`n`nDevam edilsin mi?", 'Oyun Ayarları', 'YesNo', 'Warning')
    if ($onay -ne 'Yes') { return }
    Kilitle $true; GeriAl-Yedek $ac.FileName; Kontrol-Hepsi; Kilitle $false
})

$form.Add_Shown({ [void][OyunAyarlari.Pencere]::ShowWindow($form.Handle, 5); [void][OyunAyarlari.Pencere]::SetForegroundWindow($form.Handle); $form.Activate() })
$form.Add_Shown({ Yaz-Log "Bilgisayar: $env:COMPUTERNAME   Windows: $((Get-CimInstance Win32_OperatingSystem).Caption)" 'Gray'; Kontrol-Hepsi })
[void]$form.ShowDialog()
