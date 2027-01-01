# v3.0 kapsamli birim ve arayuz testi:
# Hibrit P-Core IRQ plani, X3D/Laptop/Win11 korumalari, tekil ertelenmis ag yeniden baslatma,
# GeriAl-Yedek AgRsc + Yeniden-BaslatAg, Al-YedekListesi, Ping/Jitter, Saglik Denetimi,
# Shader Cache temizleyici ve v3.0 arayuz (arama, filtre, yeniden baslatma bandi, araclar).
# Hicbir gercek sistem ayarini degistirmez.
# Calistir: powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-V3.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -ArayuzTesti

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }

# --- 1. Surum ve modul yapisi
Dogrula ($script:Surum -eq '3.3') "sürüm 3.3 olmalı: $($script:Surum)"
foreach ($dosya in 'Motor.ps1', 'Gruplar.ps1', 'Araclar.ps1', 'Arayuz.ps1') {
    Dogrula (Test-Path (Join-Path (Split-Path -Parent $PSScriptRoot) "src\$dosya")) "src\$dosya eksik"
}

# --- 1b. v3.1/v3.2 yeni tekil kartlari, Edge/Chrome 2025-2026 politikalari ve HAGS/ileri ayrimi
foreach ($id in 'hagskapali','fso','netthrottling','audiomsi','nvmemsi','usbmsi','usbaygitguc','heteropolicy','perfboost','ahcilpm','gameinput','gamebarwriter','nvmeguc','usb3lpm','defenderoyun','sysmain','wsearch','hibernation','uwparkaplan','noreboot') {
    $g = $Gruplar | Where-Object Id -eq $id
    Dogrula ($null -ne $g -and (-not $g.Varsayilan)) "v3.1/v3.2 kartı eksik veya varsayılan açık: $id"
}
foreach ($cikarilan in 'tcp','mpodisable','powerthrottling') {
    Dogrula ($null -eq ($Gruplar | Where-Object Id -eq $cikarilan)) "çıkarılan kart hâlâ mevcut: $cikarilan"
}
$trKeys = @(($Gruplar | Where-Object Id -eq 'tarayici').Ogeler | ForEach-Object { Oge-Anahtari $_ })
foreach ($k in 'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Edge|HubsSidebarEnabled',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Edge|NewTabPageContentEnabled',
               'Reg|HKLM:\SOFTWARE\Policies\Google\Chrome|PrivacySandboxAdTopicsEnabled',
               'Reg|HKLM:\SOFTWARE\Policies\Google\Chrome|GenAiDefaultSettings') {
    Dogrula ($trKeys -contains $k) "tarayici içinde yok: $k"
}
$oyunKeys = @(($Gruplar | Where-Object Id -eq 'oyun').Ogeler | ForEach-Object { Oge-Anahtari $_ })
$guvKeys = @(($Gruplar | Where-Object Id -eq 'guvenlik').Ogeler | ForEach-Object { Oge-Anahtari $_ })
Dogrula ($guvKeys -notcontains 'Reg|HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System|EnableLUA') 'UAC guvenlik grubundan çıkarılmış olmalı'
Dogrula ($oyunKeys -notcontains 'Reg|HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers|HwSchMode') 'HAGS oyun grubundan ayrılmış olmalı'
Dogrula ((Al-Rozet 'acilis') -eq '') 'acilis rozetsiz düzeltme olmalı'
Dogrula ((Al-Rozet 'hagskapali') -eq 'tercih' -and (Al-Rozet 'fso') -eq 'ölçülmemiş' -and (Al-Rozet 'netthrottling') -eq 'ölçülmemiş') 'v3.1 rozetleri'

# --- 2. Hibrit Intel P-Core tespiti ve Irq-Plan korumasi
$origCim = ${function:Get-CimInstance}
try {
    # i5-13600K (6P + 8E = 14 fiziksel, 20 mantiksal -> P = 20 - 14 = 6, PIzlek = 12)
    function Get-CimInstance { param($ClassName, $ErrorAction)
        if ($ClassName -eq 'Win32_Processor') { return [pscustomobject]@{ Name = '13th Gen Intel(R) Core(TM) i5-13600K'; NumberOfCores = 14; NumberOfLogicalProcessors = 20 } }
        return @()
    }
    Sifirla-Onbellek
    $t136 = Al-IslemciTopoloji
    Dogrula ($t136.Hibrit -and $t136.PCekirdek -eq 6 -and $t136.PIzlek -eq 12 -and (-not $t136.CiftCcdX3D)) '13600K topolojisi yanlış'
    $p136 = Irq-Plan
    Dogrula ($p136.Gpu -eq 4 -and $p136.Usb -eq 8 -and $p136.Ag -eq 10 -and $p136.RssTavan -eq 10) "13600K E-Core'a taşmamalı: $($p136.Ag)/$($p136.RssTavan)"

    # i9-14900K (8P + 16E = 24 fiziksel, 32 mantiksal -> P = 8, PIzlek = 16)
    function Get-CimInstance { param($ClassName, $ErrorAction)
        if ($ClassName -eq 'Win32_Processor') { return [pscustomobject]@{ Name = 'Intel(R) Core(TM) i9-14900K'; NumberOfCores = 24; NumberOfLogicalProcessors = 32 } }
        return @()
    }
    Sifirla-Onbellek
    $t149 = Al-IslemciTopoloji
    Dogrula ($t149.Hibrit -and $t149.PCekirdek -eq 8 -and $t149.PIzlek -eq 16) '14900K topolojisi yanlış'

    # AMD Ryzen 9 7950X3D -> cift CCD X3D korumasi, Core Parking atlanmali
    function Get-CimInstance { param($ClassName, $ErrorAction)
        if ($ClassName -eq 'Win32_Processor') { return [pscustomobject]@{ Name = 'AMD Ryzen 9 7950X3D 16-Core Processor'; NumberOfCores = 16; NumberOfLogicalProcessors = 32 } }
        return @()
    }
    Sifirla-Onbellek
    $tX3d = Al-IslemciTopoloji
    Dogrula ($tX3d.CiftCcdX3D -and (-not $tX3d.Hibrit)) '7950X3D tespiti yanlış'
    Dogrula ($null -eq (Kontrol-Oge $OzelCoreParking)) '7950X3D işlemcide Core Parking atlanmalı ($null)'

    # Laptop korumasi -> PowerThrottling atlanmali
    function Get-CimInstance { param($ClassName, $ErrorAction)
        if ($ClassName -eq 'Win32_Battery') { return @([pscustomobject]@{ Name = 'Pil' }) }
        return @()
    }
    Sifirla-Onbellek
    Dogrula ((Test-Laptop) -eq $true) 'pil varken Test-Laptop $true olmalı'
    Dogrula ($null -eq (Kontrol-Oge $OzelPowerThrottling)) 'laptopta PowerThrottling atlanmalı ($null)'
} finally {
    Remove-Item function:Get-CimInstance -ErrorAction SilentlyContinue
    Sifirla-Onbellek
}

# --- 3. Win11 ozel ogeler ve Birlesik-DxAyari
$birlesik = Birlesik-DxAyari 'AutoHDREnable=1;SwapEffectUpgradeEnable=0;'
Dogrula ($birlesik -like '*AutoHDREnable=1*' -and $birlesik -like '*SwapEffectUpgradeEnable=1*' -and $birlesik -like '*VRROptimizeEnable=1*') "Birlesik-DxAyari: $birlesik"

function Test-Win11 { $false }
Dogrula ($null -eq (Kontrol-Oge $OzelWin11Timer) -and $null -eq (Kontrol-Oge $OzelWin11FlipVrr)) 'Win10 üzerinde Win11 öğeleri $null olmalı'
Remove-Item function:Test-Win11 -ErrorAction SilentlyContinue

# --- 4. RSC kontrol / uygula / geri al + ertelenmis tekil ag yeniden baslatma
$script:RscCagrilari = @(); $script:AgYenidenSayac = 0; $script:YedekVarMiAnlik = @()
$testYedekKlasor = Join-Path $env:TEMP 'oa-test-v3-yedek'
Remove-Item $testYedekKlasor -Recurse -Force -ErrorAction SilentlyContinue
$eskiYedekKlasor = $YedekKlasoru; $YedekKlasoru = $testYedekKlasor

function DNS-Kartlari { @([pscustomobject]@{ Name = 'Ethernet'; InterfaceGuid = '{TEST}' }) }
function Get-NetAdapterRsc { param($Name, $ErrorAction) [pscustomobject]@{ Name = $Name; IPv4Enabled = $true; IPv6Enabled = $true } }
function Disable-NetAdapterRsc { param($Name, [switch]$IPv4, [switch]$IPv6, [switch]$NoRestart, $ErrorAction) $script:RscCagrilari += "DIS|$Name|$IPv4|$IPv6" }
function Enable-NetAdapterRsc  { param($Name, [switch]$IPv4, [switch]$IPv6, [switch]$NoRestart, $ErrorAction) $script:RscCagrilari += "EN|$Name|$IPv4|$IPv6" }
function Yeniden-BaslatAg {
    $script:AgYenidenSayac++
    $script:YedekVarMiAnlik += @(Get-ChildItem $YedekKlasoru -Filter *.json -ErrorAction SilentlyContinue).Count
}

Dogrula ((Kontrol-Oge $OzelAgRsc) -eq $false) 'RSC açıkken ○ olmalı'
# Toplu uygulamada 2 ozel ag ogesi (RSC + RSS) tek bir Yeniden-BaslatAg yapmali, o da yedek yazildiktan sonra!
function Get-NetAdapterRss { param($Name, $ErrorAction) [pscustomobject]@{ Name = $Name; Enabled = $true; BaseProcessorNumber = 0; MaxProcessorNumber = 4; MaxProcessors = 2; NumberOfReceiveQueues = 2 } }
function Set-NetAdapterRss { param($Name, $BaseProcessorNumber, $MaxProcessorNumber, $MaxProcessors, $NumberOfReceiveQueues, [switch]$NoRestart, $ErrorAction) }
function Irq-Plan([int]$IslemciSayisi = 16) { @{ Gpu = 4; Usb = 8; Ag = 12; RssTaban = 10; RssTavan = 14; RssKuyruk = 2 } }

$gTest = @(
    @{ Id = 'agrsc'; Ad = 'Test RSC'; Ogeler = @($OzelAgRsc) },
    @{ Id = 'agrss'; Ad = 'Test RSS'; Ogeler = @($OzelAgRss) }
)
Uygula-Gruplar $gTest $false 6>$null
Dogrula ($script:AgYenidenSayac -eq 1) "toplu uygulamada ağ kartı yalnızca 1 kez yeniden başlamalı, $($script:AgYenidenSayac) kez başladı"
Dogrula ($script:YedekVarMiAnlik[0] -eq 1) 'ağ kartı yedek JSON yazıldıktan SONRA yeniden başlamalı'
Dogrula ($script:SonUygulamaYenidenBaslat -eq $false) 'yalnız RSC/RSS yeniden başlatma gerektirmemeli'

# Al-YedekListesi testi
$yedekListesi = @(Al-YedekListesi $testYedekKlasor)
Dogrula ($yedekListesi.Count -eq 1 -and $yedekListesi[0].IlkYedek -eq $true -and $yedekListesi[0].KayitSayisi -eq 2) "Al-YedekListesi: $($yedekListesi.Count)"

# GeriAl-Yedek RSC geri alma ve Yeniden-BaslatAg cagrisi
$script:RscCagrilari = @(); $script:AgYenidenSayac = 0
GeriAl-Yedek $yedekListesi[0].Dosya 6>$null
Dogrula ($script:RscCagrilari -contains 'EN|Ethernet|True|False' -and $script:RscCagrilari -contains 'EN|Ethernet|False|True') "RSC geri alma: $($script:RscCagrilari -join ';')"
Dogrula ($script:AgYenidenSayac -eq 1) 'GeriAl-Yedek bekleyen Yeniden-BaslatAg kullanmalı'

$YedekKlasoru = $eskiYedekKlasor
Remove-Item $testYedekKlasor -Recurse -Force -ErrorAction SilentlyContinue

# --- 5. Ping & Jitter istatistikleri
$pIyi = Hesapla-PingIstatistik @(12, 13, 12, 14, 13) 5
Dogrula ($pIyi.MinMs -eq 12 -and $pIyi.MaksMs -eq 14 -and $pIyi.KayipYuzde -eq 0 -and $pIyi.JitterMs -le 1.5 -and $pIyi.Durum -eq 'Iyi') "iyi ping: $($pIyi | Out-String)"
$pKritik = Hesapla-PingIstatistik @(10, 40, 15, 60) 5
Dogrula ($pKritik.KayipYuzde -eq 20 -and $pKritik.JitterMs -gt 20 -and $pKritik.Durum -eq 'Kritik') "kritik ping: $($pKritik | Out-String)"
$pYok = Hesapla-PingIstatistik @() 5
Dogrula ($null -eq $pYok.OrtMs -and $pYok.KayipYuzde -eq 100 -and $pYok.Durum -eq 'Kritik') 'yanıtsız ping'

# --- 6. Shader Cache temizleyici (yalniz gecici klasorde)
$shaderTmp = Join-Path $env:TEMP 'oa-test-shader'
New-Item (Join-Path $shaderTmp 'alt') -ItemType Directory -Force | Out-Null
[IO.File]::WriteAllBytes((Join-Path $shaderTmp 'alt\test.bin'), (New-Object byte[] 4096))
$silinen = Temizle-ShaderOnbellegi @($shaderTmp)
Dogrula ($silinen -eq 4096 -and -not (Test-Path (Join-Path $shaderTmp 'alt\test.bin'))) "shader temizliği: $silinen"
Remove-Item $shaderTmp -Recurse -Force -ErrorAction SilentlyContinue

# --- 7. Sistem Saglik Denetimi (salt okunur, v3.1 genisletilmis 11 madde)
$saglik = @(Olc-SistemSagligi)
Dogrula ($saglik.Count -ge 8) "sağlık denetimi en az 8 başlık dönmeli, $($saglik.Count) döndü"
$saglikBasliklar = @($saglik | ForEach-Object { $_.Baslik })
foreach ($b in 'Arka plan takılma servisleri', 'Sanal bellek (Pagefile)', 'Bellek Bütünlüğü (HVCI)') {
    Dogrula ($saglikBasliklar -contains $b) "v3.1 sağlık başlığı eksik: $b"
}
foreach ($m in $saglik) {
    Dogrula ($m.Durum -in 'Iyi', 'Uyari', 'Kritik') "geçersiz sağlık durumu: $($m.Durum)"
    Dogrula (-not [string]::IsNullOrWhiteSpace($m.Baslik) -and -not [string]::IsNullOrWhiteSpace($m.Ozet)) 'boş sağlık maddesi'
}

# --- 8. v3.0/v3.1/v3.2/v3.3 Arayuz kontrolleri: arama, filtreler, Kompakt Liste, Disk Rontgeni, DriverStore, yeniden baslatma bandi
foreach ($ad in 'SurumMetni','OzetCubugu','AramaCubugu','AramaKutusu','FiltreTumu','FiltreEksik','FiltreSecili','BtnGorunumModu',
                'YenidenBaslatBand','BtnYenidenBaslat','BtnSaglikTara','SaglikSonucListesi',
                'BtnPingOlc','PingSonucListesi','BtnDiskAnaliz','DiskSonucListesi',
                'BtnSurucuTara','BtnSurucuTemizle','SurucuOzetMetni','SurucuSonucListesi','BtnTemizleShader') {
    Dogrula ($null -ne $pencere.FindName($ad)) "v3.3 kontrolü bulunamadı: $ad"
}
Dogrula ($pencere.FindName('SurumMetni').Text -eq 'v3.3') 'sürüm rozeti v3.3 olmalı'

# Kompakt Liste / Kart gecisi testi
Ayarla-GorunumModu 'Liste'
Dogrula ($script:GorunumModu -eq 'Liste' -and $KartKabi.Children.Count -eq $Gruplar.Count -and $pencere.FindName('BtnGorunumModu').Content -eq '⊞ Kart') 'Kompakt Liste geçişi'
Ayarla-GorunumModu 'Kart'
Dogrula ($script:GorunumModu -eq 'Kart' -and $KartKabi.Children.Count -eq $Gruplar.Count -and $pencere.FindName('BtnGorunumModu').Content -eq '☰ Liste') 'Kart görünümüne dönüş'

# Disk Rontgeni yardimcisi (yalniz gecici klasorde)
$diskTmp = Join-Path $env:TEMP 'oa-test-disk'
New-Item $diskTmp -ItemType Directory -Force | Out-Null
[IO.File]::WriteAllBytes((Join-Path $diskTmp 'd.bin'), (New-Object byte[] 8192))
Dogrula ((Olc-KlasorBayt $diskTmp) -eq 8192) 'Olc-KlasorBayt'
Remove-Item $diskTmp -Recurse -Force -ErrorAction SilentlyContinue
Ciz-DiskSonuclari ([pscustomobject]@{ Surucu='C:'; ToplamGb=500; DoluGb=450; BosGb=50; Yuzde=90; Onbellekler=@([pscustomobject]@{ Ad='Temp'; Mb=250 }); Buyukler=@([pscustomobject]@{ Yol='C:\Games'; Gb=120 }) })
Dogrula ($pencere.FindName('DiskSonucListesi').Children.Count -ge 4) 'DiskSonucListesi çizimi'

# --- 8b. v3.3 Surucu Deposu (DriverStore) Temizleyici birim ve arayuz testleri
Dogrula ((Coz-SurucuSurum '32.0.16.2101') -gt (Coz-SurucuSurum '31.0.15.4601')) 'Coz-SurucuSurum karşılaştırma'
Dogrula ((Coz-SurucuSurum 'bozuk') -eq [version]'0.0.0.0') 'Coz-SurucuSurum hatalı giriş'

$sahteSuruculer = @(
    # Normal guncelleme: oem14 (yeni, aktif) + oem10 (eski, pasif) -> yalniz oem10 eski sayilmali
    [pscustomobject]@{ Oem='oem14.inf'; OrigInf='nv_dispi.inf'; Sinif='Display'; Saglayici='NVIDIA'; Surum='32.0.16.2101'; Tarih='2026-10-19'; Bayt=3000MB },
    [pscustomobject]@{ Oem='oem10.inf'; OrigInf='nv_dispi.inf'; Sinif='Display'; Saglayici='NVIDIA'; Surum='31.0.15.4601'; Tarih='2025-11-01'; Bayt=2500MB },
    # Kullanici eski surume geri donmus (rollback): oem21 (eski, AKTIF) + oem22 (yeni, pasif) -> HICBIRI silinmemeli!
    [pscustomobject]@{ Oem='oem22.inf'; OrigInf='audio.inf'; Sinif='MEDIA'; Saglayici='Realtek'; Surum='6.0.9700.1'; Tarih='2026-08-01'; Bayt=50MB },
    [pscustomobject]@{ Oem='oem21.inf'; OrigInf='audio.inf'; Sinif='MEDIA'; Saglayici='Realtek'; Surum='6.0.9500.1'; Tarih='2025-05-01'; Bayt=45MB },
    # Tek surum (pasif): silinmemeli
    [pscustomobject]@{ Oem='oem30.inf'; OrigInf='xbox.inf'; Sinif='USB'; Saglayici='XBOX'; Surum='21.0.0.1'; Tarih='2026-01-01'; Bayt=2MB }
)
$secilenEskiler = @(Sec-EskiSuruculer $sahteSuruculer @('oem14.inf', 'oem21.inf'))
Dogrula ($secilenEskiler.Count -eq 1 -and $secilenEskiler[0].Oem -eq 'oem10.inf' -and $secilenEskiler[0].YeniSurum -eq '32.0.16.2101') "Sec-EskiSuruculer rollback/aktif koruması: $($secilenEskiler.Count)"

# Temizle-EskiSuruculer: /force ASLA kullanmamali, aktif OEM ve gecersiz ad atlanmali
$script:PnpCagrilari = @()
function Get-CimInstance { param($ClassName, $ErrorAction)
    if ($ClassName -eq 'Win32_PnPSignedDriver') { return @([pscustomobject]@{ InfName = 'oem14.inf' }) }
    return @()
}
function Calistir-Komut([string]$Exe, [string]$Argumanlar, $Kodlama = $null) {
    $script:PnpCagrilari += "$Exe $Argumanlar"
    return @{ Kod = 0; Cikti = 'Driver package deleted successfully.' }
}
try {
    $temSon = Temizle-EskiSuruculer @('oem10.inf', 'oem14.inf', 'nv_dispi.inf')
    Dogrula ($temSon.Silinen -eq 1 -and $temSon.Atlanan -eq 2 -and $temSon.Basarisiz -eq 0) "Temizle-EskiSuruculer sayılar: $($temSon | Out-String)"
    Dogrula ($script:PnpCagrilari.Count -eq 1 -and $script:PnpCagrilari[0] -eq 'pnputil.exe /delete-driver oem10.inf') "pnputil zorlamasız çağrılmalı: $($script:PnpCagrilari -join ';')"
} finally {
    Remove-Item function:Get-CimInstance, function:Calistir-Komut -ErrorAction SilentlyContinue
    . $betik -SadeceFonksiyonlar
}

# DriverStore UI cizim testi (eski varken ve yokken)
Ciz-SurucuSonuclari ([pscustomobject]@{
    ToplamGb = 5.5; PaketSayisi = 120; AktifSayisi = 20; EskiSayisi = 1; EskiMb = 2500
    Eskiler = @([pscustomobject]@{ Oem='oem10.inf'; OrigInf='nv_dispi.inf'; Saglayici='NVIDIA'; Surum='31.0.15.4601'; YeniSurum='32.0.16.2101'; Tarih='2025-11-01'; Mb=2500 })
    EnBuyukler = @([pscustomobject]@{ Oem='oem14.inf'; OrigInf='nv_dispi.inf'; Saglayici='NVIDIA'; Surum='32.0.16.2101'; Mb=2967; Aktif=$true })
})
Dogrula ($pencere.FindName('BtnSurucuTemizle').Visibility -eq 'Visible' -and $pencere.FindName('SurucuSonucListesi').Children.Count -ge 4) 'DriverStore eski varken UI'
Ciz-SurucuSonuclari ([pscustomobject]@{ ToplamGb = 3.5; PaketSayisi = 119; AktifSayisi = 20; EskiSayisi = 0; EskiMb = 0; Eskiler = @(); EnBuyukler = @() })
Dogrula ($pencere.FindName('BtnSurucuTemizle').Visibility -eq 'Collapsed' -and $pencere.FindName('SurucuSonucListesi').Children.Count -eq 1) 'DriverStore temizken UI'

# Arama testi (Grup adi ve ic oge etiketi ile)
$pencere.FindName('AramaKutusu').Text = 'IRQ'
Dogrula ($KartKabi.Children.Count -eq 3) "IRQ araması 3 tekil kart bulmalı: $($KartKabi.Children.Count)"
$pencere.FindName('AramaKutusu').Text = 'DSCP 46'
Dogrula ($KartKabi.Children.Count -eq 1 -and $KartKabi.Children[0].Tag -eq 'cs2qos') "öğe etiketi araması (DSCP 46): $($KartKabi.Children.Count)"
$pencere.FindName('AramaKutusu').Text = ''
Dogrula ($KartKabi.Children.Count -eq $Gruplar.Count) 'arama temizlenince tüm gruplar dönmeli'

# Filtre testi (Eksikler / Secililer)
$script:SonDurum = @{
    oyun = [pscustomobject]@{ Id = 'oyun'; Tamam = 2; Toplam = 2; Ogeler = @() }
    ag   = [pscustomobject]@{ Id = 'ag';   Tamam = 1; Toplam = 3; Ogeler = @() }
}
Ayarla-Filtre 'Eksik'
Dogrula ($KartKabi.Children.Count -eq 1 -and $KartKabi.Children[0].Tag -eq 'ag') "Eksik filtresi: $($KartKabi.Children.Count)"
Ayarla-Filtre 'Tumu'
Dogrula ($KartKabi.Children.Count -eq $Gruplar.Count) 'Tümü filtresi tüm grupları göstermeli'

# Saglik & Ping UI cizim testi
Ciz-SaglikSonuclari @((Yeni-SaglikMaddesi 'Test GPU' 'Iyi' 'PCIe x16' 'Tamam'), (Yeni-SaglikMaddesi 'Test SSD' 'Kritik' '%95 dolu' 'Yer aç'))
Dogrula ($pencere.FindName('SaglikSonucListesi').Children.Count -eq 2) 'sağlık listesi çizimi'
Ciz-PingSonuclari @([pscustomobject]@{ Ad = 'Cloudflare'; Adres = '1.1.1.1'; MinMs = 10; OrtMs = 11.2; MaksMs = 13; JitterMs = 0.8; KayipYuzde = 0; Durum = 'Iyi' })
Dogrula ($pencere.FindName('PingSonucListesi').Children.Count -eq 1) 'ping listesi çizimi'

# Yeniden baslatma bandi tetikleme testi
& $script:DurumuIsle @{ Durum = @([pscustomobject]@{ Id = 'oyun'; Tamam = 1; Toplam = 1; Ogeler = @() }); YenidenBaslat = $true }
Dogrula ($pencere.FindName('YenidenBaslatBand').Visibility -eq 'Visible') 'YenidenBaslat = $true iken band görünmeli'

# HUD ozel baslik cubugu ve canli tema degistirici testi
foreach ($ad in 'BtnKucult','BtnBuyut','BtnKapat','BtnTemaKizil','BtnTemaSiyan','BtnTemaZumrut','BtnTemaAmber') {
    Dogrula ($null -ne $pencere.FindName($ad)) "HUD başlık kontrolü bulunamadı: $ad"
}
Uygula-Tema 'Siyan' $false
Dogrula ($script:AktifTema -eq 'Siyan' -and "$($pencere.Resources['VurguFirca'])" -eq '#FF00E5FF') 'Siyan tema uygulanmalı'
Uygula-Tema 'Kizil' $false
Dogrula ($script:AktifTema -eq 'Kizil' -and "$($pencere.Resources['VurguFirca'])" -eq '#FFFF4655') 'Kızıl tema uygulanmalı'

'TAMAM'
