# =====================================================================
#  Oyun & Gizlilik Ayarlari (v1.1) - tek tikla uygula / kontrol et / geri al
#  Baslat.cmd ile acilir (yonetici olarak). Windows 10 / 11.
#  Her "Uygula" oncesi degisecek her degerin eski hali Yedekler\ klasorune
#  JSON olarak kaydedilir; "Geri Al" bu yedekten birebir geri yukler.
# =====================================================================
param(
    [switch]$SadeceKontrol,
    [switch]$Detay,
    [switch]$SadeceFonksiyonlar
)

$ErrorActionPreference = 'Continue'
$script:Surum = '1.1'
$Kok = Split-Path -Parent $MyInvocation.MyCommand.Path
$YedekKlasoru = Join-Path $Kok 'Yedekler'

# ---------------------------------------------------------------------
#  Win32 API (tek seferlik kayit)
# ---------------------------------------------------------------------
if (-not ('OyunAyarlari.Win32' -as [type])) {
    Add-Type -Namespace OyunAyarlari -Name Win32 -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);
[DllImport("user32.dll", SetLastError = true)] public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, int[] pvParam, uint fWinIni);
'@
}

# ---------------------------------------------------------------------
#  Yardimcilar ve Onbellek
# ---------------------------------------------------------------------
function Test-Yonetici {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

$script:LogKutusu = $null

function Yaz-Log([string]$Metin, [string]$Renk = 'Gainsboro') {
    if ($null -ne $global:ArkaPlanLogKuyrugu) {
        $global:ArkaPlanLogKuyrugu.Enqueue(@{ Metin = $Metin; Renk = $Renk })
    } elseif ($null -ne $script:LogKutusu) {
        $script:LogKutusu.SelectionStart = $script:LogKutusu.TextLength
        $script:LogKutusu.SelectionColor = [Drawing.Color]::FromName($Renk)
        $script:LogKutusu.AppendText($Metin + "`r`n")
        $script:LogKutusu.ScrollToCaret()
    } else {
        Write-Host $Metin
    }
}

$script:GorevOnbellek = $null
$script:OzellikOnbellek = $null

function Sifirla-Onbellek {
    $script:GorevOnbellek = $null
    $script:OzellikOnbellek = $null
}

function Al-Gorevler {
    if ($null -eq $script:GorevOnbellek) {
        $script:GorevOnbellek = @(Get-ScheduledTask -ErrorAction SilentlyContinue)
    }
    return $script:GorevOnbellek
}

function Al-OzellikDurumu($Ad) {
    if ($null -eq $script:OzellikOnbellek) {
        $script:OzellikOnbellek = @{}
        foreach ($f in @(Get-CimInstance -ClassName Win32_OptionalFeature -ErrorAction SilentlyContinue)) {
            if ($f.Name) { $script:OzellikOnbellek[$f.Name] = [int]$f.InstallState }
        }
    }
    if ($script:OzellikOnbellek.Count -gt 0) {
        if ($script:OzellikOnbellek.ContainsKey($Ad)) { return $script:OzellikOnbellek[$Ad] }
        return $null
    }
    # CIM bos donerse DISM fallback
    $opt = Get-WindowsOptionalFeature -Online -FeatureName $Ad -ErrorAction SilentlyContinue
    if (-not $opt) { return $null }
    if ($opt.State -eq 'Enabled') { return 1 }
    return 2
}

function Uygula-FareHemen {
    try {
        $m = Get-ItemProperty 'HKCU:\Control Panel\Mouse' -ErrorAction SilentlyContinue
        if ($m) {
            $arr = [int[]]@(
                [int]($(if ($null -ne $m.MouseThreshold1) { $m.MouseThreshold1 } else { 0 })),
                [int]($(if ($null -ne $m.MouseThreshold2) { $m.MouseThreshold2 } else { 0 })),
                [int]($(if ($null -ne $m.MouseSpeed)      { $m.MouseSpeed }      else { 0 }))
            )
            # SPI_SETMOUSE = 0x0004, SPIF_UPDATEINIFILE | SPIF_SENDCHANGE = 0x03
            [void][OyunAyarlari.Win32]::SystemParametersInfo(0x0004, 0, $arr, 0x03)
        }
    } catch {}
}

function Oku-Reg($Yol, $Ad) {
    $k = Get-Item -LiteralPath $Yol -ErrorAction SilentlyContinue
    if ($k -and ($k.GetValueNames() -contains $Ad)) {
        return @{ Vardi = $true; Tip = $k.GetValueKind($Ad).ToString(); Deger = $k.GetValue($Ad, $null, 'DoNotExpandEnvironmentNames') }
    }
    return @{ Vardi = $false }
}

function Esit-Reg($Once, $Oge) {
    if (-not $Once.Vardi) { return $false }
    if ($Once.Tip -ne $Oge.Tip) { return $false }
    return ("$($Once.Deger)" -eq "$($Oge.Deger)")
}

function Yaz-Reg($Yol, $Ad, $Tip, $Deger) {
    if (-not (Test-Path -LiteralPath $Yol)) { New-Item -Path $Yol -Force | Out-Null }
    New-ItemProperty -LiteralPath $Yol -Name $Ad -PropertyType $Tip -Value $Deger -Force | Out-Null
}

# Kayit defteri ogesini uygula, eski halini yedek listesine ekle
function Uygula-Reg($Oge, $Yedek) {
    $once = Oku-Reg $Oge.Yol $Oge.Ad
    if (Esit-Reg $once $Oge) { return $false }
    $Yedek.Add(@{ Tur = 'Reg'; Yol = $Oge.Yol; Ad = $Oge.Ad; Vardi = $once.Vardi; Tip = $once.Tip; Deger = $once.Deger }) | Out-Null
    Yaz-Reg $Oge.Yol $Oge.Ad $Oge.Tip $Oge.Deger
    return $true
}

function Servis-Yolu($Ad) { "HKLM:\SYSTEM\CurrentControlSet\Services\$Ad" }

function Uygula-Servis($Oge, $Yedek) {
    $yol = Servis-Yolu $Oge.Ad
    if (-not (Test-Path $yol)) { return $false }
    $prop = Get-ItemProperty $yol -ErrorAction SilentlyContinue
    $start = $prop.Start
    if ($start -eq $Oge.Start) { return $false }
    $svc = Get-Service -Name $Oge.Ad -ErrorAction SilentlyContinue
    $calisiyordu = [bool]($svc -and $svc.Status -eq 'Running')
    $Yedek.Add(@{ Tur = 'Servis'; Ad = $Oge.Ad; Start = $start; DelayedAutostart = $prop.DelayedAutostart; Calisiyordu = $calisiyordu }) | Out-Null
    Set-ItemProperty $yol -Name Start -Value $Oge.Start -Type DWord
    if ($Oge.Start -eq 4) { Stop-Service -Name $Oge.Ad -Force -ErrorAction SilentlyContinue }
    return $true
}

function Bul-Gorev($Oge) {
    $tum = Al-Gorevler
    if ($Oge.Yol) {
        $tum | Where-Object { $_.TaskPath -eq $Oge.Yol -and $_.TaskName -eq $Oge.Ad }
    } else {
        $tum | Where-Object { $_.TaskName -like $Oge.Ad }
    }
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
    $st = Al-OzellikDurumu $Oge.Ad
    if ($st -ne 1) { return $false }
    $Yedek.Add(@{ Tur = 'Ozellik'; Ad = $Oge.Ad }) | Out-Null
    Disable-WindowsOptionalFeature -Online -FeatureName $Oge.Ad -NoRestart -ErrorAction SilentlyContinue | Out-Null
    return $true
}

function Oge-Etiketi($Oge) {
    if ($Oge.Etiket) { return $Oge.Etiket }
    switch ($Oge.Tur) {
        'Reg'     { return "Reg: $($Oge.Ad)" }
        'Servis'  { return "Servis: $($Oge.Ad)" }
        'Gorev'   { return "Görev: $($Oge.Ad)" }
        'Ozellik' { return "Özellik: $($Oge.Ad)" }
        'Ozel'    { return "Özel ayar" }
    }
}

# Tek bir ogenin hedef durumda olup olmadigi ($true / $false / $null = bu bilgisayarda yok)
function Kontrol-Oge($Oge) {
    switch ($Oge.Tur) {
        'Reg' {
            $o = Oku-Reg $Oge.Yol $Oge.Ad
            return (Esit-Reg $o $Oge)
        }
        'Servis' {
            $yol = Servis-Yolu $Oge.Ad
            if (-not (Test-Path $yol)) { return $null }
            return ((Get-ItemProperty $yol -ErrorAction SilentlyContinue).Start -eq $Oge.Start)
        }
        'Gorev' {
            $g = @(Bul-Gorev $Oge)
            if (-not $g) { return $null }
            return (-not ($g | Where-Object State -ne 'Disabled'))
        }
        'Ozellik' {
            $st = Al-OzellikDurumu $Oge.Ad
            if ($null -eq $st -or $st -eq 3) { return $null }
            return ($st -eq 2)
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
$AgGucAnahtarlari = @(
    '*EEE', 'EEE', 'EEELinkAdvertisement', 'AdvancedEEE',
    'EnableGreenEthernet', 'GreenEthernet', 'PowerSavingMode',
    'EnableK1', 'SipsEnabled', 'ULPMode', 'GigaLite'
)
$AgGucDeseni = 'Energy[- ]Efficient Ethernet|Enerji Tasarruflu Ethernet|Green Ethernet|Ye.il Ethernet|Advanced EEE|Power Saving Mode|G.. Tasarrufu Modu|PCI Express Link Power Saving|System Idle Power Saver|Ultra Low Power Mode|Gigabit Lite'
$KapaliDeseni = '^(Off|Disabled|Kapal[ıi]|Devre\s*D[ıi][şs][ıi])$'

function AgGuc-Hedefler {
    foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)) {
        foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue | Where-Object {
            ($_.RegistryKeyword -in $AgGucAnahtarlari) -or ($_.DisplayName -match $AgGucDeseni)
        })) {
            $kapaliDisplay = $p.ValidDisplayValues | Where-Object { $_ -match $KapaliDeseni } | Select-Object -First 1
            $kapaliReg = if (@($p.ValidRegistryValues) -contains '0') { '0' } else { $null }
            if ($kapaliDisplay -or $kapaliReg) {
                $mevcutReg = @($p.RegistryValue) | Select-Object -First 1
                $zatenKapali = if ($null -ne $kapaliReg -and $null -ne $mevcutReg) {
                    "$mevcutReg" -eq "$kapaliReg"
                } elseif ($kapaliDisplay -and $p.DisplayValue) {
                    $p.DisplayValue -eq $kapaliDisplay
                } else { $false }
                [pscustomobject]@{
                    Kart          = $a.Name
                    Ozellik       = $p
                    KapaliDisplay = $kapaliDisplay
                    KapaliReg     = $kapaliReg
                    MevcutReg     = $mevcutReg
                    ZatenKapali   = $zatenKapali
                }
            }
        }
    }
}

function AgGucYonetimi-Hedefler {
    foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)) {
        $pm = Get-NetAdapterPowerManagement -Name $a.Name -ErrorAction SilentlyContinue
        if ($pm -and $pm.AllowComputerToTurnOffDevice -in 'Enabled', 'Disabled') {
            [pscustomobject]@{ Kart = $a.Name; Acik = ($pm.AllowComputerToTurnOffDevice -eq 'Enabled') }
        }
    }
}

$OzelAgGuc = @{
    Tur = 'Ozel'; Etiket = 'Ağ kartı güç tasarrufu (EEE / güç yönetimi)'
    Kontrol = {
        $h = @(AgGuc-Hedefler)
        $pm = @(AgGucYonetimi-Hedefler)
        if (-not $h -and -not $pm) { return $null }
        $acikOzellik = @($h | Where-Object { -not $_.ZatenKapali })
        $acikPm = @($pm | Where-Object { $_.Acik })
        return ($acikOzellik.Count -eq 0 -and $acikPm.Count -eq 0)
    }
    Uygula = {
        param($Yedek)
        $degisti = $false
        foreach ($h in @(AgGuc-Hedefler)) {
            if ($h.ZatenKapali) { continue }
            $Yedek.Add(@{
                Tur      = 'AgOzellik'
                Kart     = $h.Kart
                Anahtar  = $h.Ozellik.RegistryKeyword
                Deger    = $h.Ozellik.DisplayValue
                RegDeger = $h.MevcutReg
            }) | Out-Null
            if ($null -ne $h.KapaliReg) {
                Set-NetAdapterAdvancedProperty -Name $h.Kart -RegistryKeyword $h.Ozellik.RegistryKeyword -RegistryValue $h.KapaliReg -NoRestart -ErrorAction SilentlyContinue
                $goster = if ($h.KapaliDisplay) { $h.KapaliDisplay } else { $h.KapaliReg }
            } else {
                Set-NetAdapterAdvancedProperty -Name $h.Kart -RegistryKeyword $h.Ozellik.RegistryKeyword -DisplayValue $h.KapaliDisplay -NoRestart -ErrorAction SilentlyContinue
                $goster = $h.KapaliDisplay
            }
            Yaz-Log "    $($h.Kart): $($h.Ozellik.DisplayName) -> $goster" 'Gray'
            $degisti = $true
        }
        foreach ($p in @(AgGucYonetimi-Hedefler | Where-Object { $_.Acik })) {
            $Yedek.Add(@{ Tur = 'AgGucYonetimi'; Kart = $p.Kart }) | Out-Null
            Set-NetAdapterPowerManagement -Name $p.Kart -AllowComputerToTurnOffDevice Disabled -NoRestart -ErrorAction SilentlyContinue
            Yaz-Log "    $($p.Kart): Güç tasarrufu kapatma -> Disabled" 'Gray'
            $degisti = $true
        }
        if ($degisti) { Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' | Restart-NetAdapter -Confirm:$false -ErrorAction SilentlyContinue }
        return $degisti
    }
}

function NetBIOS-Arabirimleri { Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' -ErrorAction SilentlyContinue }
$OzelNetBIOS = @{
    Tur = 'Ozel'; Etiket = 'NetBIOS over TCP/IP kapalı'
    Kontrol = {
        $ifler = @(NetBIOS-Arabirimleri)
        if (-not $ifler) { return $null }
        return (-not ($ifler | Where-Object { (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).NetbiosOptions -ne 2 }))
    }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($i in @(NetBIOS-Arabirimleri)) {
            $yol = $i.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::', 'Registry::'
            if (Uygula-Reg (Rk $yol 'NetbiosOptions' 2) $Yedek) { $d = $true }
        }
        return $d
    }
}

$UsbGrup = '2a737441-1930-4402-8d77-b2bebba308a3'; $UsbAyar = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
function Oku-UsbAskiya {
    # Dil bagimsiz okuma: AC degeri her Windows dilinde ilk 0x... hex satiridir
    $cikti = @(powercfg /query SCHEME_CURRENT $UsbGrup $UsbAyar 2>$null)
    $ac = $cikti | Where-Object { $_ -match 'AC.*:\s*0x([0-9a-fA-F]+)' } | Select-Object -First 1
    if (-not $ac) { $ac = $cikti | Where-Object { $_ -match ':\s*0x([0-9a-fA-F]+)' } | Select-Object -First 1 }
    if ($ac -and $ac -match '0x([0-9a-fA-F]+)') { return [Convert]::ToInt32($Matches[1], 16) }
    return $null
}
$OzelUsb = @{
    Tur = 'Ozel'; Etiket = 'USB seçmeli askıya alma (AC) kapalı'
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

# PCI Express Link State Power Management (ASPM), AC degeri: 0 = kapali
$PcieGrup = '501a4d13-42af-4429-9fd1-a8218c268e20'; $PcieAyar = 'ee12f906-d277-404b-b6da-e5fa1a576df5'
function Oku-PcieAspm {
    $cikti = @(powercfg /query SCHEME_CURRENT $PcieGrup $PcieAyar 2>$null)
    $ac = $cikti | Where-Object { $_ -match 'AC.*:\s*0x([0-9a-fA-F]+)' } | Select-Object -First 1
    if (-not $ac) { $ac = $cikti | Where-Object { $_ -match ':\s*0x([0-9a-fA-F]+)' } | Select-Object -First 1 }
    if ($ac -and $ac -match '0x([0-9a-fA-F]+)') { return [Convert]::ToInt32($Matches[1], 16) }
    return $null
}
$OzelPcie = @{
    Tur = 'Ozel'; Etiket = 'PCIe bağlantı durumu güç yönetimi (ASPM, AC) kapalı'
    Kontrol = { $v = Oku-PcieAspm; if ($null -eq $v) { return $null }; return ($v -eq 0) }
    Uygula = {
        param($Yedek)
        $v = Oku-PcieAspm
        if ($null -eq $v -or $v -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'PcieAspm'; Deger = $v }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $PcieGrup $PcieAyar 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

# Ekran karti MSI modu: yalnizca Display sinifindaki PCI aygitlari ve yalnizca surucu
# MSI anahtarini olusturmussa (yani destekliyorsa). Depolama/USB denetleyicilerine dokunulmaz.
function GpuMsi-Yollari {
    Get-PnpDevice -Class Display -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\*' } | ForEach-Object {
        $yol = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
        if (Test-Path -LiteralPath $yol) { [pscustomobject]@{ Ad = $_.FriendlyName; Yol = $yol } }
    }
}
$OzelGpuMsi = @{
    Tur = 'Ozel'; Etiket = 'Ekran kartı MSI modu (MSISupported = 1)'
    Kontrol = {
        $y = @(GpuMsi-Yollari); if (-not $y) { return $null }
        return (-not ($y | Where-Object { (Get-ItemProperty -LiteralPath $_.Yol -ErrorAction SilentlyContinue).MSISupported -ne 1 }))
    }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($g in @(GpuMsi-Yollari)) {
            if (Uygula-Reg (Rk $g.Yol 'MSISupported' 1) $Yedek) { Yaz-Log "    $($g.Ad): MSI modu açıldı" 'Gray'; $d = $true }
        }
        return $d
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
    Tur = 'Ozel'; Etiket = 'Fare/klavye/USB aygıt güç kapatma kapalı'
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
    Tur = 'Ozel'; Etiket = 'Bellek sıkıştırma (MemoryCompression) açık'
    Kontrol = {
        $mm = Get-MMAgent -ErrorAction SilentlyContinue
        if (-not $mm) { return $null }
        return ($mm.MemoryCompression -eq $true)
    }
    Uygula = {
        param($Yedek)
        $mm = Get-MMAgent -ErrorAction SilentlyContinue
        if (-not $mm -or $mm.MemoryCompression) { return $false }
        $Yedek.Add(@{ Tur = 'BellekSikistirma'; Deger = $false }) | Out-Null
        Enable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue
        return $true
    }
}

function DNS-Kartlari { Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' }
$CloudflareDNS = @('1.1.1.1', '1.0.0.1')
$OzelDNS = @{
    Tur = 'Ozel'; Etiket = 'DNS: Cloudflare (1.1.1.1 / 1.0.0.1)'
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

function Oku-AutoTuning {
    $tcp = Get-NetTCPSetting -SettingName Internet -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($tcp -and $tcp.AutoTuningLevelLocal) { return $tcp.AutoTuningLevelLocal.ToString().ToLowerInvariant() }
    $satir = netsh int tcp show global 2>$null | Select-String 'Auto-Tuning|Otomatik Ayarlama' | Select-Object -First 1
    if ($satir) { return (($satir.Line -replace '.*:\s*', '').Trim().ToLowerInvariant()) }
    return $null
}
$OzelAutoTuning = @{
    Tur = 'Ozel'; Etiket = 'TCP Auto-Tuning kapalı'
    Kontrol = { $v = Oku-AutoTuning; if (-not $v) { return $null }; return ($v -eq 'disabled') }
    Uygula = {
        param($Yedek)
        $v = Oku-AutoTuning
        if (-not $v -or $v -eq 'disabled') { return $false }
        $Yedek.Add(@{ Tur = 'AutoTuning'; Deger = $v }) | Out-Null
        netsh int tcp set global autotuninglevel=disabled | Out-Null
        return $true
    }
}

# Otomatik Bakim kapaliyken Windows'un kendi TRIM gorevi (ScheduledDefrag) hic calismaz.
# Bu gorev Otomatik Bakim'i acmadan sadece TRIM yapar.
$TrimGorevAdi = 'SSD Haftalik TRIM'
function Test-OtomatikBakimKapali {
    (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance' -Name MaintenanceDisabled -ErrorAction SilentlyContinue).MaintenanceDisabled -eq 1
}
$OzelTrim = @{
    Tur = 'Ozel'; Etiket = "Haftalık TRIM görevi ($TrimGorevAdi)"
    Kontrol = {
        $g = Get-ScheduledTask -TaskPath '\' -TaskName $TrimGorevAdi -ErrorAction SilentlyContinue
        return ([bool]$g -and $g.State -ne 'Disabled')
    }
    Uygula = {
        param($Yedek)
        $g = Get-ScheduledTask -TaskPath '\' -TaskName $TrimGorevAdi -ErrorAction SilentlyContinue
        if ($g -and $g.State -ne 'Disabled') { return $false }
        if ($g) {
            $Yedek.Add(@{ Tur = 'TrimGorevi'; Durum = 'Kapaliydi' }) | Out-Null
            $g | Enable-ScheduledTask | Out-Null
        } else {
            $Yedek.Add(@{ Tur = 'TrimGorevi'; Durum = 'Yoktu' }) | Out-Null
            $a = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\defrag.exe" -Argument '/C /L'
            $t = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Wednesday -At '18:00'
            $s = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
            $p = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -RunLevel Highest
            Register-ScheduledTask -TaskPath '\' -TaskName $TrimGorevAdi -Action $a -Trigger $t -Settings $s -Principal $p -Description "Tum SSD'lere haftada bir TRIM gonderir (OyunAyarlari)" | Out-Null
        }
        Start-ScheduledTask -TaskPath '\' -TaskName $TrimGorevAdi -ErrorAction SilentlyContinue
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
       Aciklama = 'Oyun Modu açık, arka planda oyun kaydı (Game DVR) kapalı, donanım hızlandırmalı GPU zamanlaması (HAGS) açık, fare ivmesi kapalı, multimedya zamanlayıcısında oyunlara biraz daha CPU payı. Fare ivmesi anında geçerli olur, HAGS yeniden başlatma ister.'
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

    @{ Id = 'guc'; Varsayilan = $true; Ad = 'USB ve PCIe güç tasarrufu (gecikme)'
       Aciklama = 'Güç planında USB seçici askıya alma ve PCIe bağlantı durumu güç yönetimi (ASPM) kapatılır; fare, klavye ve USB denetleyicileri için "güç tasarrufu için bilgisayar bu aygıtı kapatabilir" seçeneği kaldırılır. Uyku/uyanma geçişlerinden kaynaklanan küçük gecikme sıçramalarını önler. Dizüstü bilgisayarda pil süresini biraz kısaltabilir.'
       Ogeler = @( $OzelUsb, $OzelPcie, $OzelGirisCihazi ) },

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
       Ogeler = @( $OzelAutoTuning ) },

    @{ Id = 'trim'; Varsayilan = (Test-OtomatikBakimKapali); Ad = 'SSD haftalık TRIM'
       Aciklama = 'Windows SSD''ye TRIM komutunu Otomatik Bakım sırasında gönderir. Otomatik Bakım kapalıysa (ReviOS, PC-Tuning vb. kapatır) TRIM hiç çalışmaz ve dolu SSD''ler zamanla yavaşlar. Bu grup, Otomatik Bakım''ı açmadan her çarşamba 18:00''de sadece TRIM yapan bir görev oluşturur ve hemen bir kez çalıştırır. Bilgisayar o saatte kapalıysa açılınca çalışır. Otomatik Bakım kapalı bilgisayarlarda varsayılan olarak işaretli gelir.'
       Ogeler = @( $OzelTrim ) },

    @{ Id = 'ekgizlilik'; Varsayilan = $true; Ad = 'Ek gizlilik ve güvenlik'
       Aciklama = 'WPBT kapalı (anakartın BIOS''tan Windows''a sessizce program kurması engellenir), otomatik oynatma kapalı, Uzak Yardım kapalı, yeniden başlatma sonrası otomatik oturum açma kapalı, Copilot, haberler ve ilgi alanları, kilit ekranı reklamları, Ayarlar''daki çevrimiçi ipuçları, yazma içgörüleri, cihaz takınca üretici yazılımı indirme, cihazlar arası pano, ayar eşitleme, Cihazımı Bul, Store arama önerileri kapalı; tüm uygulamalar için konum erişimi kapalı; dosya uzantıları görünür.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' 'DisableWpbtExecution' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoDriveTypeAutoRun' 255),
        (Rk "$CU\Explorer\AutoplayHandlers" 'DisableAutoplay' 1),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance' 'fAllowToGetHelp' 0),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'DisableAutomaticRestartSignOn' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'AllowOnlineTips' 0),
        (Rk 'HKCU:\SOFTWARE\Microsoft\input\Settings' 'InsightsEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata' 'PreventDeviceMetadataFromNetwork' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds' 0),
        (Rk "$CU\Feeds" 'ShellFeedsTaskbarViewMode' 2),
        (Rk $CDM 'RotatingLockScreenEnabled' 0), (Rk $CDM 'RotatingLockScreenOverlayEnabled' 0), (Rk $CDM 'SubscribedContent-338393Enabled' 0),
        (Rk "$P\System" 'AllowCrossDeviceClipboard' 0),
        (Rk "$P\SettingSync" 'DisableSettingSync' 2), (Rk "$P\SettingSync" 'DisableSettingSyncUserOverride' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice' 'AllowFindMyDevice' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' 'DisableStoreSearchSuggestions' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' 'Value' 'Deny' 'String'),
        (Rk "$CU\Explorer\Advanced" 'HideFileExt' 0)
       ) },

    @{ Id = 'tarayici'; Varsayilan = $true; Ad = 'Tarayıcı gizliliği (Edge, Chrome, Brave)'
       Aciklama = 'Politika ile: Edge''in tanılama verisi, kişiselleştirme raporlama, öneriler, alışveriş asistanı, Rewards, koleksiyonlar, arka planda çalışma ve açılışta ön yükleme kapatılır. Chrome''un kullanım istatistikleri, geri bildirim ve genişletilmiş Güvenli Tarama raporlaması kapatılır. Brave''in Rewards, Wallet, VPN, Leo AI, haberler, Talk, Tor ve kullanım istatistikleri (Stats Ping, P3A) kapatılır. Standart Güvenli Tarama koruması açık kalır. Tarayıcı kurulu değilse politika yine yazılır, zararı yoktur.'
       Ogeler = @(
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'DiagnosticData' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'PersonalizationReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ShowRecommendationsEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'HideFirstRunExperience' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'UserFeedbackAllowed' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ConfigureDoNotTrack' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'AlternateErrorPagesEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'EdgeCollectionsEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'EdgeShoppingAssistantEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'MicrosoftEdgeInsiderPromotionEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ShowMicrosoftRewards' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'WebWidgetAllowed' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'EdgeAssetDeliveryServiceEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'WalletDonationEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'DefaultBrowserSettingsCampaignEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'MetricsReportingEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'DeviceMetricsReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'UserFeedbackAllowed' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'ChromeCleanupReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'ChromeCleanupEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'SafeBrowsingExtendedReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveRewardsDisabled' 1), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveWalletDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveVPNDisabled' 1), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveAIChatEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveStatsPingEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveNewsDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveTalkDisabled' 1), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'TorDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveP3AEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'UrlKeyedAnonymizedDataCollectionEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'SafeBrowsingExtendedReportingEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'MetricsReportingEnabled' 0)
       ) },

    @{ Id = 'kullanim'; Varsayilan = $true; Ad = 'Kullanım kolaylığı'
       Aciklama = 'Menüler gecikmesiz açılır, Gezgin klasör türünü tahmin etmeye çalışmaz (klasörler daha hızlı açılır), 15''ten fazla dosya seçilince sağ tık menüsü kısıtlanmaz, Shift''e 5 kez basınca çıkan Yapışkan Tuşlar ve Filtre Tuşları kısayolları kapanır (oyunda pencere açılmaz), Hızlı Başlangıç kapatılır (her kapatmada tam kapanma, sürücü sorunlarını önler).'
       Ogeler = @(
        (Rk 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '0' 'String'),
        (Rk 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' 'FolderType' 'NotSpecified' 'String'),
        (Rk "$CU\Explorer" 'MultipleInvokePromptMinimum' 300),
        (Rk 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '0' 'String'),
        (Rk 'HKCU:\Control Panel\Accessibility\Keyboard Response' 'Flags' '0' 'String'),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0)
       ) },

    @{ Id = 'ntfs'; Varsayilan = $true; Ad = 'NTFS: son erişim zamanı ve 8.3 adları kapalı'
       Aciklama = 'Her dosya okunduğunda "son erişim" tarihinin diske yazılması ve eski DOS tarzı kısa dosya adlarının (8.3) oluşturulması kapatılır. Gereksiz disk yazmasını azaltır. Yeniden başlatma ister. Sadece çok eski 16 bit programlar 8.3 adlarına ihtiyaç duyar.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisableLastAccessUpdate' -2147483647),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisable8dot3NameCreation' 1)
       ) },

    @{ Id = 'gorunum'; Varsayilan = $false; Ad = 'Görünüm ve kişisel tercihler'
       Aciklama = 'Kişisel tercih, performansa etkisi yok denecek kadar az: saydamlık efektleri kapalı, gizli dosyalar görünür, pano geçmişi (Win+V) kapalı, Depolama Algılayıcısı (otomatik çöp temizliği) kapalı.'
       Ogeler = @(
        (Rk "$CU\Themes\Personalize" 'EnableTransparency' 0),
        (Rk "$CU\Explorer\Advanced" 'Hidden' 1),
        (Rk 'HKCU:\Software\Microsoft\Clipboard' 'EnableClipboardHistory' 0),
        (Rk "$CU\StorageSense\Parameters\StoragePolicy" '01' 0)
       ) },

    @{ Id = 'ileri'; Varsayilan = $false; Ad = 'İleri seviye (tartışmalı, ölçülmemiş)'
       Aciklama = 'Etkisi kontrollü testlerle kanıtlanmamış ayarlar: tam ekran optimizasyonları global olarak kapalı (DX11 oyunlarda gerçek tam ekran; DX12 ve pencereli oyunları etkilemez), ağ paket işleme sınırı (NetworkThrottlingIndex) kaldırılır (bazı sistemlerde yoğun indirme sırasında ses cızırtısı yapabilir), Windows çekirdeği RAM''de tutulur, mağaza uygulamalarının bulut bildirimleri kapatılır (bazı uygulamaların anlık bildirimleri gelmez). Sorun yaşarsan Geri Al ile döndür.'
       Ogeler = @(
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 2), (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_HonorUserFSEBehaviorMode' 0),
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_DXGIHonorFSEWindowsCompatible' 0), (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_EFSEFeatureFlags' 0),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -1),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'DisablePagingExecutive' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications' 'NoCloudApplicationNotification' 1)
       ) },

    @{ Id = 'gpumsi'; Varsayilan = $false; Ad = 'Ekran kartı MSI modu'
       Aciklama = 'Ekran kartının paylaşımlı kesme hattı yerine mesaj tabanlı kesme (MSI) kullanmasını sağlar. Sadece ekran kartına uygulanır ve sadece sürücü MSI desteğini bildiriyorsa. RTX 20 ve sonrası NVIDIA ile modern AMD kartlarda zaten açıktır; asıl fark eski kartlarda olur. DİKKAT: Desteklemeyen bir kartta siyah ekran veya açılış sorunu yapabilir (Güvenli Mod''dan Geri Al ile düzelir). Ekran kartı sürücüsü temiz kurulunca (DDU) bu ayar sıfırlanır. Yeniden başlatma ister.'
       Ogeler = @( $OzelGpuMsi ) }
)

# ---------------------------------------------------------------------
#  Kontrol / Uygula / Geri Al
# ---------------------------------------------------------------------
function Kontrol-Grup($Grup) {
    $tamam = 0; $toplam = 0; $eksikler = New-Object System.Collections.ArrayList
    foreach ($o in $Grup.Ogeler) {
        $s = Kontrol-Oge $o
        if ($null -eq $s) { continue }
        $toplam++
        if ($s) { $tamam++ } else { [void]$eksikler.Add((Oge-Etiketi $o)) }
    }
    return @{ Tamam = $tamam; Toplam = $toplam; Eksikler = @($eksikler.ToArray()) }
}

# Arayuz icin kategoriler ve rozetler (siralari sabit)
$Kategoriler = @(
    @{ Ad = 'Gizlilik';           Idler = @('gizlilik', 'ekgizlilik', 'tarayici', 'servis', 'gorev') }
    @{ Ad = 'Oyun ve gecikme';    Idler = @('oyun', 'guc', 'tcp', 'gpumsi') }
    @{ Ad = 'Ağ';                 Idler = @('ag', 'dns') }
    @{ Ad = 'Sistem';             Idler = @('guvenlik', 'surucu', 'trim', 'ntfs', 'kullanim') }
    @{ Ad = 'İleri ve tercihler'; Idler = @('gorunum', 'ileri') }
)

function Al-Rozet([string]$Id) {
    switch ($Id) {
        'gpumsi'  { return 'riskli' }
        'ileri'   { return 'ölçülmemiş' }
        'gorunum' { return 'tercih' }
        'dns'     { return 'tercih' }
        default   { return '' }
    }
}

# Salt okunur, yapilandirilmis durum: her grup icin madde madde uygulanmis mi
function Al-Durum {
    Sifirla-Onbellek
    $sonuc = foreach ($g in $Gruplar) {
        $ogeler = New-Object System.Collections.ArrayList
        foreach ($o in $g.Ogeler) {
            $s = Kontrol-Oge $o
            if ($null -eq $s) { continue }
            [void]$ogeler.Add([pscustomobject]@{ Etiket = (Oge-Etiketi $o); Durum = [bool]$s })
        }
        $dizi = @($ogeler.ToArray())
        [pscustomobject]@{
            Id = $g.Id; Ad = $g.Ad
            Tamam = @($dizi | Where-Object { $_.Durum }).Count
            Toplam = $dizi.Count
            Ogeler = $dizi
        }
    }
    Sifirla-Onbellek
    return @($sonuc)
}

function Kontrol-Hepsi([switch]$DetayGoster) {
    Sifirla-Onbellek
    Yaz-Log '--- Mevcut durum ---' 'DeepSkyBlue'
    foreach ($g in $Gruplar) {
        $k = Kontrol-Grup $g
        $renk = if ($k.Toplam -eq 0) { 'Gray' } elseif ($k.Tamam -eq $k.Toplam) { 'LightGreen' } elseif ($k.Tamam -eq 0) { 'Salmon' } else { 'Gold' }
        $durum = if ($k.Toplam -eq 0) { 'bu bilgisayarda uygulanacak bir şey yok' } else { "$($k.Tamam)/$($k.Toplam) uygulanmış" }
        Yaz-Log ("  {0,-48} {1}" -f $g.Ad, $durum) $renk
        if ($DetayGoster -and $k.Eksikler.Count -gt 0) {
            foreach ($e in $k.Eksikler) { Yaz-Log "      [ ] $e" 'DarkGray' }
        }
    }
    Sifirla-Onbellek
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
    Sifirla-Onbellek
    if ($GeriYuklemeNoktasi) { Olustur-GeriYuklemeNoktasi }
    $yedek = New-Object System.Collections.ArrayList
    $fareDegisti = $false
    foreach ($g in $Secilen) {
        Yaz-Log "> $($g.Ad)" 'DeepSkyBlue'
        $sayi = 0
        foreach ($o in $g.Ogeler) {
            try {
                if (Uygula-Oge $o $yedek) {
                    $sayi++
                    if ($o.Tur -eq 'Reg' -and $o.Yol -eq 'HKCU:\Control Panel\Mouse') { $fareDegisti = $true }
                }
            } catch { Yaz-Log "    Hata: $($_.Exception.Message)" 'Salmon' }
        }
        Yaz-Log ("    {0} değişiklik" -f $sayi) $(if ($sayi) { 'LightGreen' } else { 'Gray' })
    }
    if ($fareDegisti) { Uygula-FareHemen }
    Sifirla-Onbellek
    if ($yedek.Count -eq 0) { Yaz-Log 'Değişecek bir şey yoktu, yedek dosyası oluşturulmadı.' 'Gray'; return }
    if (-not (Test-Path $YedekKlasoru)) { New-Item $YedekKlasoru -ItemType Directory | Out-Null }
    $dosya = Join-Path $YedekKlasoru ("yedek-{0}-{1}.json" -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $paket = [ordered]@{
        Surum      = $script:Surum
        Tarih      = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        Bilgisayar = $env:COMPUTERNAME
        Windows    = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
        Gruplar    = @($Secilen | ForEach-Object { $_.Ad })
        Kayitlar   = @($yedek.ToArray())
    }
    $paket | ConvertTo-Json -Depth 6 | Set-Content -Path $dosya -Encoding UTF8
    Yaz-Log "Yedek kaydedildi: $dosya" 'LightGreen'
    Yaz-Log 'Bazı ayarların tam geçerli olması için bilgisayarı yeniden başlat.' 'Gold'
}

function GeriAl-Yedek($Dosya) {
    $ham = Get-Content $Dosya -Raw -Encoding UTF8 | ConvertFrom-Json
    # Hem v1.1 (metadata + Kayitlar) hem v1.0 (duz dizi) formatini destekle
    if ($ham -and ($ham.PSObject.Properties.Name -contains 'Kayitlar')) {
        $kayitlar = @($ham.Kayitlar)
        $ozet = if ($ham.Tarih) { " ($($ham.Tarih))" } else { '' }
    } else {
        $kayitlar = @($ham)
        $ozet = ''
    }
    [array]::Reverse($kayitlar)
    Yaz-Log "Geri alınıyor: $(Split-Path $Dosya -Leaf)$ozet ($($kayitlar.Count) kayıt)" 'DeepSkyBlue'

    # CihazGuc kaydi varsa WMI sorgusunu dongu disinda tek seferde yap
    $cihazHaritasi = $null
    if ($kayitlar | Where-Object { $_.Tur -eq 'CihazGuc' } | Select-Object -First 1) {
        $cihazHaritasi = @{}
        foreach ($c in @(Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue)) {
            $cihazHaritasi[$c.InstanceName] = $c
        }
    }

    $agYenile = $false
    $fareDegisti = $false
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
                    if ($k.Yol -eq 'HKCU:\Control Panel\Mouse') { $fareDegisti = $true }
                }
                'Servis' {
                    $yol = Servis-Yolu $k.Ad
                    Set-ItemProperty $yol -Name Start -Value $k.Start -Type DWord
                    if ($null -ne $k.DelayedAutostart) { Set-ItemProperty $yol -Name DelayedAutostart -Value $k.DelayedAutostart -Type DWord }
                    if ($k.Calisiyordu -eq $true) { Start-Service -Name $k.Ad -ErrorAction SilentlyContinue }
                }
                'Gorev'   { Enable-ScheduledTask -TaskPath $k.Yol -TaskName $k.Ad -ErrorAction SilentlyContinue | Out-Null }
                'Ozellik' { Enable-WindowsOptionalFeature -Online -FeatureName $k.Ad -All -NoRestart -ErrorAction SilentlyContinue | Out-Null }
                'AgOzellik' {
                    if ($k.PSObject.Properties.Name -contains 'RegDeger' -and $null -ne $k.RegDeger) {
                        Set-NetAdapterAdvancedProperty -Name $k.Kart -RegistryKeyword $k.Anahtar -RegistryValue $k.RegDeger -NoRestart -ErrorAction SilentlyContinue
                    } else {
                        Set-NetAdapterAdvancedProperty -Name $k.Kart -RegistryKeyword $k.Anahtar -DisplayValue $k.Deger -NoRestart -ErrorAction SilentlyContinue
                    }
                    $agYenile = $true
                }
                'AgGucYonetimi' { Set-NetAdapterPowerManagement -Name $k.Kart -AllowComputerToTurnOffDevice Enabled -NoRestart -ErrorAction SilentlyContinue; $agYenile = $true }
                'UsbAskiya'     { powercfg /setacvalueindex SCHEME_CURRENT $UsbGrup $UsbAyar $k.Deger | Out-Null; powercfg /setactive SCHEME_CURRENT | Out-Null }
                'PcieAspm'      { powercfg /setacvalueindex SCHEME_CURRENT $PcieGrup $PcieAyar $k.Deger | Out-Null; powercfg /setactive SCHEME_CURRENT | Out-Null }
                'CihazGuc' {
                    if ($cihazHaritasi -and $cihazHaritasi.ContainsKey($k.Ornek)) {
                        $cihazHaritasi[$k.Ornek] | Set-CimInstance -Property @{ Enable = $true } -ErrorAction SilentlyContinue
                    }
                }
                'BellekSikistirma' { Disable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue }
                'DNS' {
                    $kart = Get-NetAdapter -Name $k.Kart -ErrorAction SilentlyContinue
                    if ($kart) {
                        if ($k.Statik) { Set-DnsClientServerAddress -InterfaceIndex $kart.ifIndex -ServerAddresses @($k.Sunucular) }
                        else { Set-DnsClientServerAddress -InterfaceIndex $kart.ifIndex -ResetServerAddresses }
                    }
                }
                'AutoTuning' {
                    $hedef = if ([string]::IsNullOrWhiteSpace($k.Deger)) { 'normal' } else { $k.Deger.ToLowerInvariant() }
                    netsh int tcp set global autotuninglevel=$hedef | Out-Null
                }
                'TrimGorevi' {
                    if ($k.Durum -eq 'Kapaliydi') { Disable-ScheduledTask -TaskPath '\' -TaskName $TrimGorevAdi -ErrorAction SilentlyContinue | Out-Null }
                    else { Unregister-ScheduledTask -TaskPath '\' -TaskName $TrimGorevAdi -Confirm:$false -ErrorAction SilentlyContinue }
                }
            }
        } catch { Yaz-Log "    Hata ($($k.Tur) $($k.Ad)): $($_.Exception.Message)" 'Salmon' }
    }
    if ($fareDegisti) { Uygula-FareHemen }
    if ($agYenile) { Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' | Restart-NetAdapter -Confirm:$false -ErrorAction SilentlyContinue }
    ipconfig /flushdns | Out-Null
    Yaz-Log 'Geri alma tamamlandı. Bilgisayarı yeniden başlat.' 'LightGreen'
}

# Arka plan Runspace tarafindan -SadeceFonksiyonlar ile dot-source edildiginde
# asagidaki CLI/GUI bolumu atlanir (dot-source icinde return kullanilmaz).
if (-not $SadeceFonksiyonlar) {

# ---------------------------------------------------------------------
#  Komut satiri modu (test icin): yalnizca durumu yazar, hicbir sey degistirmez
# ---------------------------------------------------------------------
if ($SadeceKontrol) {
    if (-not (Test-Yonetici)) {
        Write-Host 'Not: Yönetici izni olmadan çalıştırıldı; bazı donanım/güç kontrolleri eksik görünebilir.' -ForegroundColor Yellow
    }
    Kontrol-Hepsi -DetayGoster:$Detay
    return
}

# ---------------------------------------------------------------------
#  Arayuz (Yuksek DPI destekli, donmayan arka plan calistirmali WinForms)
# ---------------------------------------------------------------------
try {
    # DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 (-4); eski Windows'ta SetProcessDPIAware fallback
    if (-not [OyunAyarlari.Win32]::SetProcessDpiAwarenessContext([IntPtr](-4))) {
        [void][OyunAyarlari.Win32]::SetProcessDPIAware()
    }
} catch {
    try { [void][OyunAyarlari.Win32]::SetProcessDPIAware() } catch {}
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

if (-not (Test-Yonetici)) {
    [Windows.Forms.MessageBox]::Show('Bu araç yönetici olarak çalışmalı. Lütfen Baslat.cmd ile aç.', 'Oyun Ayarları', 'OK', 'Warning') | Out-Null
    return
}

# Arkadaki PowerShell konsolunu gizle; pencereyi her durumda gorunur yap
[void][OyunAyarlari.Win32]::ShowWindow([OyunAyarlari.Win32]::GetConsoleWindow(), 0)

$ScriptYolu = $MyInvocation.MyCommand.Path

$koyu  = [Drawing.Color]::FromArgb(32, 32, 36)
$panel = [Drawing.Color]::FromArgb(44, 44, 50)
$koyu2 = [Drawing.Color]::FromArgb(20, 20, 24)
$yazi  = [Drawing.Color]::Gainsboro
$soluk = [Drawing.Color]::FromArgb(170, 170, 180)
$yazitipi = New-Object Drawing.Font('Segoe UI', 10)
$kalinTip = New-Object Drawing.Font('Segoe UI', 10, [Drawing.FontStyle]::Bold)
$kucukTip = New-Object Drawing.Font('Segoe UI', 8.5)

$form = New-Object Windows.Forms.Form
$form.Text = "Oyun ve Gizlilik Ayarları  v$($script:Surum)"
$form.AutoScaleMode = 'Dpi'
$form.Size = New-Object Drawing.Size(1020, 700)
$form.MinimumSize = New-Object Drawing.Size(820, 560)
$form.StartPosition = 'CenterScreen'
$form.BackColor = $koyu; $form.ForeColor = $yazi; $form.Font = $yazitipi

# Ana yerlesim tablosu (pencere boyutlandirildiginda her alan esner)
$ana = New-Object Windows.Forms.TableLayoutPanel
$ana.Dock = 'Fill'; $ana.Padding = New-Object Windows.Forms.Padding(14, 10, 14, 10)
$ana.ColumnCount = 1; $ana.RowCount = 6
[void]$ana.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
[void]$ana.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))       # 0: baslik
[void]$ana.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent', 56)))   # 1: liste + aciklama
[void]$ana.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))       # 2: geri yukleme kutusu
[void]$ana.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))       # 3: butonlar
[void]$ana.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent', 44)))   # 4: log
[void]$ana.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))       # 5: durum cubugu
$form.Controls.Add($ana)

$baslik = New-Object Windows.Forms.Label
$baslik.Text = 'Uygulanacak ayar gruplarını seç. Her uygulamadan önce mevcut değerler Yedekler klasörüne kaydedilir.'
$baslik.AutoSize = $true; $baslik.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 8)
$ana.Controls.Add($baslik, 0, 0)

# Orta bolum: solda gruplar, sagda aciklama
$bolucu = New-Object Windows.Forms.SplitContainer
$bolucu.Dock = 'Fill'; $bolucu.SplitterWidth = 8; $bolucu.BackColor = $koyu
$bolucu.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 6)
$ana.Controls.Add($bolucu, 0, 1)

# Sol panel: hizli secim butonlari + CheckedListBox
$solPanel = New-Object Windows.Forms.TableLayoutPanel
$solPanel.Dock = 'Fill'; $solPanel.ColumnCount = 1; $solPanel.RowCount = 2
[void]$solPanel.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
[void]$solPanel.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
[void]$solPanel.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent', 100)))
$bolucu.Panel1.Controls.Add($solPanel)

$hizliBar = New-Object Windows.Forms.FlowLayoutPanel
$hizliBar.Dock = 'Fill'; $hizliBar.AutoSize = $true; $hizliBar.WrapContents = $false
$hizliBar.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 4)
$solPanel.Controls.Add($hizliBar, 0, 0)

function Yeni-KucukButon($Metin) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Metin; $b.AutoSize = $true; $b.Font = $kucukTip
    $b.FlatStyle = 'Flat'; $b.BackColor = [Drawing.Color]::FromArgb(58, 58, 66); $b.ForeColor = $yazi
    $b.FlatAppearance.BorderSize = 0; $b.Padding = New-Object Windows.Forms.Padding(6, 2, 6, 2)
    $b.Margin = New-Object Windows.Forms.Padding(0, 0, 6, 0)
    $hizliBar.Controls.Add($b); return $b
}
$btnVarsayilan = Yeni-KucukButon 'Varsayılan'
$btnTumu       = Yeni-KucukButon 'Tümünü Seç'
$btnHicbiri    = Yeni-KucukButon 'Temizle'

$liste = New-Object Windows.Forms.CheckedListBox
$liste.Dock = 'Fill'; $liste.BackColor = $panel; $liste.ForeColor = $yazi
$liste.BorderStyle = 'None'; $liste.CheckOnClick = $true; $liste.IntegralHeight = $false
foreach ($g in $Gruplar) { [void]$liste.Items.Add("$($g.Ad) ($($g.Ogeler.Count))", $g.Varsayilan) }
$solPanel.Controls.Add($liste, 0, 1)

$btnVarsayilan.Add_Click({ for ($i = 0; $i -lt $Gruplar.Count; $i++) { $liste.SetItemChecked($i, $Gruplar[$i].Varsayilan) } })
$btnTumu.Add_Click({ for ($i = 0; $i -lt $Gruplar.Count; $i++) { $liste.SetItemChecked($i, $true) } })
$btnHicbiri.Add_Click({ for ($i = 0; $i -lt $Gruplar.Count; $i++) { $liste.SetItemChecked($i, $false) } })

# Sag panel: secili grubun basligi + aciklamasi
$sagKutu = New-Object Windows.Forms.Panel
$sagKutu.Dock = 'Fill'; $sagKutu.BackColor = $panel; $sagKutu.Padding = New-Object Windows.Forms.Padding(12)
$bolucu.Panel2.Controls.Add($sagKutu)

$grupBaslik = New-Object Windows.Forms.Label
$grupBaslik.Dock = 'Top'; $grupBaslik.AutoSize = $true; $grupBaslik.Font = $kalinTip
$grupBaslik.ForeColor = [Drawing.Color]::DeepSkyBlue
$grupBaslik.Padding = New-Object Windows.Forms.Padding(0, 0, 0, 8)

$aciklama = New-Object Windows.Forms.TextBox
$aciklama.Dock = 'Fill'; $aciklama.Multiline = $true; $aciklama.ReadOnly = $true
$aciklama.BorderStyle = 'None'; $aciklama.ScrollBars = 'Vertical'
$aciklama.BackColor = $panel; $aciklama.ForeColor = $yazi
$aciklama.Text = 'Bir grubun üzerine tıklayınca ne yaptığı burada görünür.'

$sagKutu.Controls.Add($aciklama)
$sagKutu.Controls.Add($grupBaslik)

$liste.Add_SelectedIndexChanged({
    if ($liste.SelectedIndex -ge 0) {
        $g = $Gruplar[$liste.SelectedIndex]
        $etiket = if ($g.Varsayilan) { 'Varsayılan: Seçili' } else { 'Varsayılan: İsteğe bağlı' }
        $grupBaslik.Text = "$($g.Ad)  •  $($g.Ogeler.Count) ayar"
        $aciklama.Text = "$($g.Aciklama)`r`n`r`n[$etiket]"
    }
})

# Geri yukleme noktasi secenegi
$grn = New-Object Windows.Forms.CheckBox
$grn.Text = 'Önce Windows geri yükleme noktası oluştur'; $grn.Checked = $true; $grn.AutoSize = $true
$grn.Margin = New-Object Windows.Forms.Padding(0, 2, 0, 8)
$ana.Controls.Add($grn, 0, 2)

# Ana buton cubugu
$butonBar = New-Object Windows.Forms.FlowLayoutPanel
$butonBar.Dock = 'Fill'; $butonBar.AutoSize = $true; $butonBar.WrapContents = $true
$butonBar.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 8)
$ana.Controls.Add($butonBar, 0, 3)

function Yeni-Buton($Metin, $Renk, $Genislik = 205) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Metin; $b.Size = New-Object Drawing.Size($Genislik, 38)
    $b.FlatStyle = 'Flat'; $b.BackColor = $Renk; $b.ForeColor = [Drawing.Color]::White
    $b.FlatAppearance.BorderSize = 0; $b.Margin = New-Object Windows.Forms.Padding(0, 0, 10, 4)
    $butonBar.Controls.Add($b); return $b
}
$btnUygula      = Yeni-Buton 'Seçilenleri Uygula' ([Drawing.Color]::FromArgb(46, 125, 50))
$btnKontrol     = Yeni-Buton 'Durumu Kontrol Et'  ([Drawing.Color]::FromArgb(21, 101, 192))
$btnGeriAl      = Yeni-Buton 'Yedekten Geri Al'   ([Drawing.Color]::FromArgb(183, 28, 28))
$btnLogTemizle  = Yeni-Buton 'Logu Temizle'       ([Drawing.Color]::FromArgb(66, 66, 74)) 130

# Log kutusu
$log = New-Object Windows.Forms.RichTextBox
$log.Dock = 'Fill'; $log.ReadOnly = $true; $log.BorderStyle = 'None'
$log.BackColor = $koyu2; $log.ForeColor = $yazi; $log.Font = New-Object Drawing.Font('Consolas', 9.5)
$log.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 6)
$ana.Controls.Add($log, 0, 4)
$script:LogKutusu = $log

# Alt durum cubugu
$durumBar = New-Object Windows.Forms.TableLayoutPanel
$durumBar.Dock = 'Fill'; $durumBar.AutoSize = $true; $durumBar.ColumnCount = 2; $durumBar.RowCount = 1
[void]$durumBar.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
[void]$durumBar.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
$ana.Controls.Add($durumBar, 0, 5)

$durumYazi = New-Object Windows.Forms.Label
$durumYazi.Text = 'Hazır.'; $durumYazi.AutoSize = $true; $durumYazi.ForeColor = $soluk; $durumYazi.Font = $kucukTip
$durumBar.Controls.Add($durumYazi, 0, 0)

$ilerleme = New-Object Windows.Forms.ProgressBar
$ilerleme.Style = 'Marquee'; $ilerleme.MarqueeAnimationSpeed = 28
$ilerleme.Size = New-Object Drawing.Size(180, 14); $ilerleme.Visible = $false
$durumBar.Controls.Add($ilerleme, 1, 0)

# ---------------------------------------------------------------------
#  Arka plan calistirici (UI thread'ini kilitlemeden calisir)
# ---------------------------------------------------------------------
$script:AktifIslem = $null
$script:Zamanlayici = New-Object Windows.Forms.Timer
$script:Zamanlayici.Interval = 50

function Kilitle([bool]$k, [string]$Durum = 'Hazır.') {
    $btnUygula.Enabled = -not $k; $btnKontrol.Enabled = -not $k; $btnGeriAl.Enabled = -not $k
    $btnVarsayilan.Enabled = -not $k; $btnTumu.Enabled = -not $k; $btnHicbiri.Enabled = -not $k
    $liste.Enabled = -not $k; $grn.Enabled = -not $k
    $ilerleme.Visible = $k
    $durumYazi.Text = $Durum
}

function Kuyrugu-Bosalt($Kuyruk) {
    $oge = $null
    while ($Kuyruk.TryDequeue([ref]$oge)) {
        Yaz-Log $oge.Metin $oge.Renk
    }
}

$script:Zamanlayici.Add_Tick({
    $is = $script:AktifIslem
    if (-not $is) { $script:Zamanlayici.Stop(); return }
    Kuyrugu-Bosalt $is.Kuyruk
    if ($is.Handle.IsCompleted) {
        $script:Zamanlayici.Stop()
        try {
            $null = $is.PS.EndInvoke($is.Handle)
            if ($is.PS.HadErrors) {
                foreach ($err in $is.PS.Streams.Error) { Yaz-Log "Hata: $($err.Exception.Message)" 'Salmon' }
            }
        } catch {
            Yaz-Log "Beklenmeyen hata: $($_.Exception.Message)" 'Salmon'
        } finally {
            Kuyrugu-Bosalt $is.Kuyruk
            try { $is.PS.Dispose() } catch {}
            try { $is.Runspace.Close(); $is.Runspace.Dispose() } catch {}
            $script:AktifIslem = $null
            Kilitle $false 'Hazır.'
        }
    }
})

function Calistir-ArkaPlan([string]$DurumMetni, [bool]$KapatmaEngelle, [hashtable]$Parametreler, [string]$Kod) {
    if ($script:AktifIslem) { return }
    Kilitle $true $DurumMetni
    $kuyruk = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'
    $rs.Open()
    $rs.SessionStateProxy.SetVariable('ArkaPlanLogKuyrugu', $kuyruk)
    $rs.SessionStateProxy.SetVariable('ScriptYolu', $ScriptYolu)
    foreach ($kv in $Parametreler.GetEnumerator()) {
        $rs.SessionStateProxy.SetVariable($kv.Key, $kv.Value)
    }
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript(". `$ScriptYolu -SadeceFonksiyonlar`n$Kod")
    $handle = $ps.BeginInvoke()
    $script:AktifIslem = @{ PS = $ps; Runspace = $rs; Handle = $handle; Kuyruk = $kuyruk; Kritik = $KapatmaEngelle }
    $script:Zamanlayici.Start()
}

$btnLogTemizle.Add_Click({ $log.Clear() })

$btnKontrol.Add_Click({
    Calistir-ArkaPlan 'Mevcut durum kontrol ediliyor...' $false @{} 'Kontrol-Hepsi'
})

$btnUygula.Add_Click({
    $secilenIdler = @(); $secilenAdlar = @()
    foreach ($i in $liste.CheckedIndices) { $secilenIdler += $Gruplar[$i].Id; $secilenAdlar += $Gruplar[$i].Ad }
    if (-not $secilenIdler) { [Windows.Forms.MessageBox]::Show('Hiçbir grup seçilmedi.', 'Oyun Ayarları') | Out-Null; return }
    $onay = [Windows.Forms.MessageBox]::Show(("Şu gruplar uygulanacak:`n`n- " + ($secilenAdlar -join "`n- ") + "`n`nDevam edilsin mi?"), 'Oyun Ayarları', 'YesNo', 'Question')
    if ($onay -ne 'Yes') { return }
    Calistir-ArkaPlan 'Seçilen ayarlar uygulanıyor...' $true @{ SecilenIdler = $secilenIdler; Grn = $grn.Checked } @'
$sec = @($Gruplar | Where-Object { $_.Id -in $SecilenIdler })
Uygula-Gruplar $sec $Grn
Kontrol-Hepsi
'@
})

$btnGeriAl.Add_Click({
    $ac = New-Object Windows.Forms.OpenFileDialog
    $ac.Title = 'Geri alınacak yedeği seç'; $ac.Filter = 'Yedek (*.json)|*.json'
    $ac.InitialDirectory = $(if (Test-Path $YedekKlasoru) { $YedekKlasoru } else { $Kok })
    if ($ac.ShowDialog() -ne 'OK') { return }
    $onay = [Windows.Forms.MessageBox]::Show("Bu yedekteki tüm değerler eski haline döndürülecek:`n$($ac.FileName)`n`nDevam edilsin mi?", 'Oyun Ayarları', 'YesNo', 'Warning')
    if ($onay -ne 'Yes') { return }
    Calistir-ArkaPlan 'Yedekten geri alınıyor...' $true @{ YedekDosyasi = $ac.FileName } @'
GeriAl-Yedek $YedekDosyasi
Kontrol-Hepsi
'@
})

$form.Add_FormClosing({
    param($s, $e)
    $is = $script:AktifIslem
    if ($is) {
        if ($is.Kritik) {
            [Windows.Forms.MessageBox]::Show('Uygulama veya geri alma işlemi devam ediyor. Yedeğin bozulmaması için bitmesini bekle.', 'Oyun Ayarları', 'OK', 'Warning') | Out-Null
            $e.Cancel = $true
            return
        }
        $script:Zamanlayici.Stop()
        try { $is.PS.Stop(); $is.PS.Dispose() } catch {}
        try { $is.Runspace.Close(); $is.Runspace.Dispose() } catch {}
        $script:AktifIslem = $null
    }
})

$form.Add_Shown({
    [void][OyunAyarlari.Win32]::ShowWindow($form.Handle, 5)
    [void][OyunAyarlari.Win32]::SetForegroundWindow($form.Handle)
    $form.Activate()
    $bolucu.SplitterDistance = [int]($bolucu.Width * 0.45)
    if ($liste.Items.Count -gt 0) { $liste.SelectedIndex = 0 }
    Calistir-ArkaPlan 'Mevcut durum kontrol ediliyor...' $false @{} @'
$os = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
Yaz-Log "Bilgisayar: $env:COMPUTERNAME   Windows: $os" 'Gray'
Kontrol-Hepsi
'@
})

[void]$form.ShowDialog()

} # if (-not $SadeceFonksiyonlar)
