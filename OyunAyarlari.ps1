# =====================================================================
#  Oyun & Gizlilik Ayarlari (v2.2) - tek tikla uygula / kontrol et / geri al
#  Baslat.cmd ile acilir (yonetici olarak). Windows 10 / 11.
#  Her "Uygula" oncesi degisecek her degerin eski hali Yedekler\ klasorune
#  JSON olarak kaydedilir; "Geri Al" bu yedekten birebir geri yukler.
# =====================================================================
param(
    [switch]$SadeceKontrol,
    [switch]$Detay,
    [switch]$SadeceFonksiyonlar,
    [switch]$ArayuzTesti
)

$ErrorActionPreference = 'Continue'
$script:Surum = '2.2'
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

# Arayuz acikken log satirlarini pencereye yazan betik blogu (arayuz bolumu atar)
$script:LogYazici = $null

function Yaz-Log([string]$Metin, [string]$Renk = 'Gainsboro') {
    if ($null -ne $global:ArkaPlanLogKuyrugu) {
        $global:ArkaPlanLogKuyrugu.Enqueue(@{ Metin = $Metin; Renk = $Renk })
    } elseif ($null -ne $script:LogYazici) {
        & $script:LogYazici $Metin $Renk
    } else {
        Write-Host $Metin
    }
}

$script:GorevOnbellek = $null
$script:OzellikOnbellek = $null

$script:AgOnbellek = $null
$script:BcdOnbellek = $null

function Sifirla-Onbellek {
    $script:GorevOnbellek = $null
    $script:OzellikOnbellek = $null
    $script:AgOnbellek = $null
    $script:BcdOnbellek = $null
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
        'Reg'     { return "Reg: $(Split-Path -Leaf $Oge.Yol)\$($Oge.Ad)" }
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
        'Ozel'   { return (& $Oge.Kontrol) }
        'AgKarti' { return (Kontrol-AgKarti $Oge) }
        'Bcd'    { return (Kontrol-Bcd $Oge) }
    }
}

function Uygula-Oge($Oge, $Yedek) {
    switch ($Oge.Tur) {
        'Reg'     { return (Uygula-Reg $Oge $Yedek) }
        'Servis'  { return (Uygula-Servis $Oge $Yedek) }
        'Gorev'   { return (Uygula-Gorev $Oge $Yedek) }
        'Ozellik' { return (Uygula-Ozellik $Oge $Yedek) }
        'Ozel'    { return (& $Oge.Uygula $Yedek) }
        'AgKarti' { return (Uygula-AgKarti $Oge $Yedek) }
        'Bcd'     { return (Uygula-Bcd $Oge $Yedek) }
    }
}

# Kisa adlar: R/S/G gibi tek harfler PowerShell'de hazir takma ad (r = Invoke-History), o yuzden iki harf
function Rk($Yol, $Ad, $Deger, $Tip = 'DWord', $Etiket = $null) {
    $h = @{ Tur = 'Reg'; Yol = $Yol; Ad = $Ad; Deger = $Deger; Tip = $Tip }
    if ($Etiket) { $h.Etiket = $Etiket }
    return $h
}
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
    Tur = 'Ozel'; Kimlik = 'AgKartiGuc'; Etiket = 'Ağ kartı güç tasarrufu (EEE / güç yönetimi)'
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
        if ($degisti) { Yeniden-BaslatAg }  # baglanti gelene kadar bekler; yoksa sonraki DNS / kart ayarlari atlanir
        return $degisti
    }
}

# ---------------------------------------------------------------------
#  Ag karti gelismis ayarlari (surucu ayarlari) ve acilis zamanlayicisi
# ---------------------------------------------------------------------
# EnAz: tampon gibi "en az bu kadar" ayarlar; daha buyuk deger de uygun sayilir, kucultulmez
function Ak($Ad, $Hedef, $Etiket, [bool]$EnAz = $false) { @{ Tur = 'AgKarti'; Ad = $Ad; Hedef = $Hedef; Etiket = $Etiket; EnAz = $EnAz } }

function Al-AgOzellikleri {
    if ($null -eq $script:AgOnbellek) {
        $script:AgOnbellek = @(foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)) {
            foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue)) { @{ Kart = $a.Name; Ozellik = $p } }
        })
    }
    return $script:AgOnbellek
}

# Kartin kabul ettigi hedef deger: secenekli ayarda hedef listede olmali; sayisal ayarda kartin sinirina ve adimina uydurulur.
# Desteklemiyorsa $null (o karta dokunulmaz).
function Ag-HedefDeger($Ozellik, [int]$Hedef) {
    $gecerli = @($Ozellik.ValidRegistryValues | Where-Object { $null -ne $_ })
    if ($gecerli.Count) { if ($gecerli -contains "$Hedef") { return $Hedef } else { return $null } }
    if ($null -eq $Ozellik.NumericParameterMaxValue) { return $null }
    $min = [long]$Ozellik.NumericParameterMinValue; $maks = [long]$Ozellik.NumericParameterMaxValue
    $t = [Math]::Min([long]$Hedef, $maks)
    if ($t -lt $min) { return $null }
    $adim = [long]$Ozellik.NumericParameterStepValue
    if ($adim -gt 1) { $t = $min + [long][Math]::Floor(($t - $min) / $adim) * $adim }
    return [int]$t
}

function AgKarti-Hedefler($Oge) {
    foreach ($x in @(Al-AgOzellikleri | Where-Object { $_.Ozellik.RegistryKeyword -eq $Oge.Ad })) {
        $hedef = Ag-HedefDeger $x.Ozellik $Oge.Hedef
        $simdi = @($x.Ozellik.RegistryValue) | Select-Object -First 1
        if ($null -eq $hedef -or $null -eq $simdi) { continue }
        $uygun = if ($Oge.EnAz) { [long]$simdi -ge $hedef } else { "$simdi" -eq "$hedef" }
        @{ Kart = $x.Kart; Ozellik = $x.Ozellik; Hedef = $hedef; Simdi = $simdi; Uygun = $uygun }
    }
}

function Kontrol-AgKarti($Oge) {
    $h = @(AgKarti-Hedefler $Oge)
    if ($h.Count -eq 0) { return $null }
    return (@($h | Where-Object { -not $_.Uygun }).Count -eq 0)
}

# Degerleri yazar; kartin yeniden baslatilmasi Uygula-Gruplar sonunda, yedek kaydedildikten sonra bir kez yapilir
function Uygula-AgKarti($Oge, $Yedek) {
    $degisti = $false
    foreach ($h in @(AgKarti-Hedefler $Oge | Where-Object { -not $_.Uygun })) {
        # Bir kartin hatasi digerini durdurmaz; yalniz yazilan deger yedege girer
        try { Set-NetAdapterAdvancedProperty -Name $h.Kart -RegistryKeyword $h.Ozellik.RegistryKeyword -RegistryValue $h.Hedef -NoRestart -ErrorAction Stop }
        catch { Yaz-Log "    $($h.Kart): $($h.Ozellik.DisplayName) yazılamadı: $($_.Exception.Message)" 'Salmon'; continue }
        $Yedek.Add(@{ Tur = 'AgOzellik'; Kart = $h.Kart; Anahtar = $h.Ozellik.RegistryKeyword; Deger = $h.Ozellik.DisplayValue; RegDeger = $h.Simdi }) | Out-Null
        Yaz-Log "    $($h.Kart): $($h.Ozellik.DisplayName) -> $($h.Hedef)" 'Gray'
        $degisti = $true
    }
    return $degisti
}

# Bagli kartlari yeniden baslatir ve baglanti gelene kadar (en fazla 15 sn) bekler
function Yeniden-BaslatAg {
    $kartlar = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up')
    if ($kartlar.Count -eq 0) { return }
    Yaz-Log 'Ağ kartı yeniden başlatılıyor, bağlantı birkaç saniye kesilecek...' 'Gold'
    $kartlar | Restart-NetAdapter -Confirm:$false -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 500
        if (@(Get-NetAdapter -Name $kartlar.Name -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up').Count -ge $kartlar.Count) { return }
    }
}

# Acilis (BCD) zamanlayici ayarlari: hedef, kaydin hic olmamasi (Windows varsayilani)
$BcdAdlari = @('useplatformtick', 'disabledynamictick', 'useplatformclock')
function Bk($Ad, $Etiket) { @{ Tur = 'Bcd'; Ad = $Ad; Etiket = $Etiket } }

# { ad = deger } ya da okunamadiysa (yonetici degil vb.) $null
function Al-Bcd {
    if ($null -eq $script:BcdOnbellek) {
        $r = Calistir-Komut 'bcdedit.exe' '/enum {current}'
        if ($r.Kod -ne 0) { return $null }
        $h = @{}
        foreach ($s in ($r.Cikti -split '[\r\n]+')) { if ($s -cmatch '^\s*([a-z]+)\s+(\S+)\s*$' -and $BcdAdlari -ccontains $Matches[1]) { $h[$Matches[1]] = $Matches[2] } }
        $script:BcdOnbellek = $h
    }
    return $script:BcdOnbellek
}

function Kontrol-Bcd($Oge) {
    $b = Al-Bcd
    if ($null -eq $b) { return $null }
    return (-not $b.ContainsKey($Oge.Ad) -or $b[$Oge.Ad] -cmatch '^(No|Hay|Off)')
}

function Uygula-Bcd($Oge, $Yedek) {
    if ((Kontrol-Bcd $Oge) -ne $false) { return $false }
    $r = Calistir-Komut 'bcdedit.exe' "/deletevalue {current} $($Oge.Ad)"
    if ($r.Kod -ne 0) { throw "bcdedit: $($r.Cikti.Trim())" }
    $Yedek.Add(@{ Tur = 'Bcd'; Ad = $Oge.Ad }) | Out-Null
    return $true
}

function NetBIOS-Arabirimleri { Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' -ErrorAction SilentlyContinue }
$OzelNetBIOS = @{
    Tur = 'Ozel'; Kimlik = 'NetBIOS'; Etiket = 'NetBIOS over TCP/IP kapalı'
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

# Aktif guc planinda bir ayarin AC degeri (dil bagimsiz genel okuyucu: AC degeri ilk 0x... hex satiridir)
function Oku-GucAyari([string]$Grup, [string]$Ayar) {
    $cikti = @(powercfg /query SCHEME_CURRENT $Grup $Ayar 2>$null)
    $ac = $cikti | Where-Object { $_ -match 'AC.*:\s*0x([0-9a-fA-F]+)' } | Select-Object -First 1
    if (-not $ac) { $ac = $cikti | Where-Object { $_ -match ':\s*0x([0-9a-fA-F]+)' } | Select-Object -First 1 }
    if ($ac -and $ac -match '0x([0-9a-fA-F]+)') { return [Convert]::ToInt32($Matches[1], 16) }
    return $null
}
function Uygula-GucAyari([string]$Grup, [string]$Ayar, [int]$Hedef, $Yedek) {
    $v = Oku-GucAyari $Grup $Ayar
    if ($null -eq $v -or $v -eq $Hedef) { return $false }
    $Yedek.Add(@{ Tur = 'GucAyari'; Grup = $Grup; Ayar = $Ayar; Deger = $v }) | Out-Null
    powercfg /setacvalueindex SCHEME_CURRENT $Grup $Ayar $Hedef | Out-Null
    powercfg /setactive SCHEME_CURRENT | Out-Null
    return $true
}

$UsbGrup = '2a737441-1930-4402-8d77-b2bebba308a3'; $UsbAyar = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
function Oku-UsbAskiya { Oku-GucAyari $UsbGrup $UsbAyar }
$OzelUsb = @{
    Tur = 'Ozel'; Kimlik = 'UsbAskiya'; Etiket = 'USB seçmeli askıya alma (AC) kapalı'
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
function Oku-PcieAspm { Oku-GucAyari $PcieGrup $PcieAyar }
$OzelPcie = @{
    Tur = 'Ozel'; Kimlik = 'PcieAspm'; Etiket = 'PCIe bağlantı durumu güç yönetimi (ASPM, AC) kapalı'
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

$IslemciGrup = '54533251-82be-4824-96c1-47b60b740d00'; $MinIslemciAyar = '893dee8e-2bef-41e0-89c6-b55d0929964c'
$DiskGrup = '0012ee47-9041-4b5d-9b77-535fba8b1442'; $DiskUykuAyar = '6738e2c4-e8a5-4a42-b16a-e040e769756e'
$OzelMinIslemci = @{
    Tur = 'Ozel'; Kimlik = 'MinIslemciDurumu'; Etiket = 'Minimum işlemci durumu %100 (AC)'
    Kontrol = { $v = Oku-GucAyari $IslemciGrup $MinIslemciAyar; if ($null -eq $v) { return $null }; return ($v -eq 100) }
    Uygula  = { param($Yedek) Uygula-GucAyari $IslemciGrup $MinIslemciAyar 100 $Yedek }
}
$OzelDiskUykusu = @{
    Tur = 'Ozel'; Kimlik = 'DiskUykusu'; Etiket = 'Disk uyku süresi kapalı (AC)'
    Kontrol = { $v = Oku-GucAyari $DiskGrup $DiskUykuAyar; if ($null -eq $v) { return $null }; return ($v -eq 0) }
    Uygula  = { param($Yedek) Uygula-GucAyari $DiskGrup $DiskUykuAyar 0 $Yedek }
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
    Tur = 'Ozel'; Kimlik = 'GpuMsi'; Etiket = 'Ekran kartı MSI modu (MSISupported = 1)'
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

# ---------------------------------------------------------------------
#  Ileri duzey gecikme ozel ogeleri: IRQ Pinning, RSS, CS2 CFG, Speed Shift EPP, Nagle, CS2 QoS
# ---------------------------------------------------------------------
function Cekirdek-Maskesi([int]$Cpu) {
    $v = [uint32]([uint32]1 -shl $Cpu)
    [byte[]]@(($v -band 0xFF), (($v -shr 8) -band 0xFF), (($v -shr 16) -band 0xFF), (($v -shr 24) -band 0xFF))
}

# Core 0 (CPU 0/1) bos birakilir; HT kardes izlekleri cakismasin diye cift sayili fiziksel cekirdekler secilir.
# 8 mantiksal islemciden az sistemlerde IRQ sabitleme uygulanmaz ($null).
function Irq-Plan([int]$IslemciSayisi = [Environment]::ProcessorCount) {
    if ($IslemciSayisi -lt 8)  { return $null }
    if ($IslemciSayisi -ge 16) { return @{ Gpu = 4; Usb = 8; Ag = 12; RssTaban = 10; RssTavan = 14; RssKuyruk = 2 } }
    if ($IslemciSayisi -ge 12) { return @{ Gpu = 4; Usb = 8; Ag = 10; RssTaban = 8;  RssTavan = 10; RssKuyruk = 2 } }
    return @{ Gpu = 2; Usb = 4; Ag = 6; RssTaban = 4; RssTavan = 6; RssKuyruk = 2 }
}

function Irq-Aygitlari([string]$Tur) {
    switch ($Tur) {
        'Gpu' {
            Get-PnpDevice -Class Display -PresentOnly -ErrorAction SilentlyContinue |
                Where-Object { $_.InstanceId -like 'PCI\*' } |
                ForEach-Object { [pscustomobject]@{ Ad = $_.FriendlyName; InstanceId = $_.InstanceId } }
        }
        'Usb' {
            Get-PnpDevice -Class USB -PresentOnly -ErrorAction SilentlyContinue |
                Where-Object { $_.InstanceId -like 'PCI\*' -and $_.FriendlyName -match 'xHCI|eXtensible Host Controller' } |
                ForEach-Object { [pscustomobject]@{ Ad = $_.FriendlyName; InstanceId = $_.InstanceId } }
        }
        'Ag' {
            Get-NetAdapter -Physical -ErrorAction SilentlyContinue |
                Where-Object { $_.Status -eq 'Up' -and $_.PnPDeviceID -like 'PCI\*' } |
                ForEach-Object { [pscustomobject]@{ Ad = $_.InterfaceDescription; InstanceId = $_.PnPDeviceID } }
        }
    }
}

function Irq-Yolu([string]$InstanceId) { "HKLM:\SYSTEM\CurrentControlSet\Enum\$InstanceId\Device Parameters\Interrupt Management\Affinity Policy" }

function Kontrol-Irq([string]$Tur, [int]$Oncelik) {
    $plan = Irq-Plan
    if (-not $plan) { return $null }
    $aygitlar = @(Irq-Aygitlari $Tur)
    if (-not $aygitlar) { return $null }
    $maske = Cekirdek-Maskesi $plan[$Tur]
    foreach ($a in $aygitlar) {
        $yol = Irq-Yolu $a.InstanceId
        if (-not (Esit-Reg (Oku-Reg $yol 'DevicePolicy')          (Rk $yol 'DevicePolicy' 4)))               { return $false }
        if (-not (Esit-Reg (Oku-Reg $yol 'DevicePriority')        (Rk $yol 'DevicePriority' $Oncelik)))      { return $false }
        if (-not (Esit-Reg (Oku-Reg $yol 'AssignmentSetOverride') (Rk $yol 'AssignmentSetOverride' $maske 'Binary'))) { return $false }
    }
    return $true
}

function Uygula-Irq([string]$Tur, [int]$Oncelik, $Yedek) {
    $plan = Irq-Plan
    if (-not $plan) { return $false }
    $aygitlar = @(Irq-Aygitlari $Tur)
    if (-not $aygitlar) { return $false }
    $cpu = $plan[$Tur]; $maske = Cekirdek-Maskesi $cpu
    $degisti = $false
    foreach ($a in $aygitlar) {
        $yol = Irq-Yolu $a.InstanceId
        $c1 = Uygula-Reg (Rk $yol 'DevicePolicy' 4) $Yedek
        $c2 = Uygula-Reg (Rk $yol 'DevicePriority' $Oncelik) $Yedek
        $c3 = Uygula-Reg (Rk $yol 'AssignmentSetOverride' $maske 'Binary') $Yedek
        if ($c1 -or $c2 -or $c3) { Yaz-Log "    $($a.Ad): CPU $cpu (öncelik $Oncelik)" 'Gray'; $degisti = $true }
    }
    return $degisti
}

$OzelIrqGpu = @{
    Tur = 'Ozel'; Kimlik = 'IrqGpu'; Etiket = 'Ekran kartı kesmesi ayrı çekirdekte (High öncelik)'
    Kontrol = { Kontrol-Irq 'Gpu' 3 }
    Uygula  = { param($Yedek) Uygula-Irq 'Gpu' 3 $Yedek }
}
$OzelIrqUsb = @{
    Tur = 'Ozel'; Kimlik = 'IrqUsbXhci'; Etiket = 'USB 3.1 xHCI kesmesi ayrı çekirdekte (High öncelik)'
    Kontrol = { Kontrol-Irq 'Usb' 3 }
    Uygula  = { param($Yedek) Uygula-Irq 'Usb' 3 $Yedek }
}
$OzelIrqAg = @{
    Tur = 'Ozel'; Kimlik = 'IrqAgKarti'; Etiket = 'Ethernet kartı kesmesi ayrı çekirdekte (Normal öncelik)'
    Kontrol = { Kontrol-Irq 'Ag' 2 }
    Uygula  = { param($Yedek) Uygula-Irq 'Ag' 2 $Yedek }
}

function AgRss-Hedefler {
    $plan = Irq-Plan
    if (-not $plan) { return }
    foreach ($k in @(DNS-Kartlari)) {
        $r = Get-NetAdapterRss -Name $k.Name -ErrorAction SilentlyContinue
        if ($r -and $r.Enabled) {
            [pscustomobject]@{
                Kart = $k.Name; Rss = $r; Taban = $plan.RssTaban; Tavan = $plan.RssTavan; Kuyruk = $plan.RssKuyruk
                Uygun = ($r.BaseProcessorNumber -eq $plan.RssTaban -and $r.MaxProcessorNumber -eq $plan.RssTavan -and $r.NumberOfReceiveQueues -eq $plan.RssKuyruk)
            }
        }
    }
}
$OzelAgRss = @{
    Tur = 'Ozel'; Kimlik = 'AgRssCekirdek'; Etiket = 'Ağ kartı RSS çekirdek yerleşimi (Core 0 dışında)'
    Kontrol = {
        $h = @(AgRss-Hedefler); if (-not $h) { return $null }
        return (@($h | Where-Object { -not $_.Uygun }).Count -eq 0)
    }
    Uygula = {
        param($Yedek)
        $degisti = $false
        foreach ($h in @(AgRss-Hedefler | Where-Object { -not $_.Uygun })) {
            try {
                Set-NetAdapterRss -Name $h.Kart -BaseProcessorNumber $h.Taban -MaxProcessorNumber $h.Tavan -MaxProcessors $h.Kuyruk -NumberOfReceiveQueues $h.Kuyruk -NoRestart -ErrorAction Stop
            } catch { Yaz-Log "    $($h.Kart): RSS ayarlanamadı: $($_.Exception.Message)" 'Salmon'; continue }
            $Yedek.Add(@{
                Tur = 'AgRss'; Kart = $h.Kart
                Taban = [int]$h.Rss.BaseProcessorNumber; Tavan = [int]$h.Rss.MaxProcessorNumber
                Maks = [int]$h.Rss.MaxProcessors; Kuyruk = [int]$h.Rss.NumberOfReceiveQueues
            }) | Out-Null
            Yaz-Log "    $($h.Kart): RSS CPU $($h.Taban)-$($h.Tavan) ($($h.Kuyruk) kuyruk)" 'Gray'
            $degisti = $true
        }
        if ($degisti) { Yeniden-BaslatAg }
        return $degisti
    }
}

# Gizli guc plani ayarlari (powercfg /query gizli ayarlari bos dondurdugu icin aktif plan kayit defterinden okunur)
$EppAyar = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'
function Aktif-GucPlaniGuid {
    $c = (powercfg /getactivescheme 2>$null) -join ' '
    if ($c -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') { return $Matches[1].ToLowerInvariant() }
    return $null
}
function Oku-GizliGucAyari([string]$Grup, [string]$Ayar) {
    if (-not (Test-Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$Grup\$Ayar")) { return $null }
    $plan = Aktif-GucPlaniGuid
    if (-not $plan) { return $null }
    $yol = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\$plan\$Grup\$Ayar"
    $o = Oku-Reg $yol 'ACSettingIndex'
    if ($o.Vardi) { return @{ Plan = $plan; Vardi = $true; Deger = [int]$o.Deger } }
    $v = Oku-GucAyari $Grup $Ayar
    return @{ Plan = $plan; Vardi = $false; Deger = $v }
}
$OzelSpeedShiftEpp = @{
    Tur = 'Ozel'; Kimlik = 'SpeedShiftEpp'; Etiket = 'İşlemci Speed Shift tepki önceliği (PERFEPP = 0, AC)'
    Kontrol = {
        $o = Oku-GizliGucAyari $IslemciGrup $EppAyar
        if ($null -eq $o) { return $null }
        return ($o.Vardi -and $o.Deger -eq 0)
    }
    Uygula = {
        param($Yedek)
        $o = Oku-GizliGucAyari $IslemciGrup $EppAyar
        if ($null -eq $o -or ($o.Vardi -and $o.Deger -eq 0)) { return $false }
        $Yedek.Add(@{ Tur = 'GizliGucAyari'; Plan = $o.Plan; Grup = $IslemciGrup; Ayar = $EppAyar; Vardi = $o.Vardi; Deger = $o.Deger }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $IslemciGrup $EppAyar 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

$OzelCs2Cfg = @{
    Tur = 'Ozel'; Kimlik = 'Cs2CfgKapali'; Etiket = 'cs2.exe Control Flow Guard (CFG) kapalı'
    Kontrol = {
        if (-not (Get-Command Get-ProcessMitigation -ErrorAction SilentlyContinue)) { return $null }
        $m = Get-ProcessMitigation -Name cs2.exe -ErrorAction SilentlyContinue
        return ([bool]$m -and "$($m.Cfg.Enable)" -eq 'OFF')
    }
    Uygula = {
        param($Yedek)
        if (-not (Get-Command Set-ProcessMitigation -ErrorAction SilentlyContinue)) { return $false }
        $m = Get-ProcessMitigation -Name cs2.exe -ErrorAction SilentlyContinue
        if ($m -and "$($m.Cfg.Enable)" -eq 'OFF') { return $false }
        $once = if ($m -and "$($m.Cfg.Enable)" -eq 'ON') { 'ON' } else { 'NOTSET' }
        $Yedek.Add(@{ Tur = 'SurecCfg'; Ad = 'cs2.exe'; Once = $once }) | Out-Null
        Set-ProcessMitigation -Name cs2.exe -Disable CFG -ErrorAction Stop
        return $true
    }
}

function Nagle-Yollari {
    foreach ($k in @(DNS-Kartlari)) {
        if ($k.InterfaceGuid) {
            $yol = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($k.InterfaceGuid)"
            if (Test-Path -LiteralPath $yol) { [pscustomobject]@{ Kart = $k.Name; Yol = $yol } }
        }
    }
}
$OzelNagle = @{
    Tur = 'Ozel'; Kimlik = 'NagleKapali'; Etiket = 'Nagle algoritması kapalı (TcpAckFrequency / TCPNoDelay)'
    Kontrol = {
        $y = @(Nagle-Yollari); if (-not $y) { return $null }
        foreach ($i in $y) {
            if (-not (Esit-Reg (Oku-Reg $i.Yol 'TcpAckFrequency') (Rk $i.Yol 'TcpAckFrequency' 1))) { return $false }
            if (-not (Esit-Reg (Oku-Reg $i.Yol 'TCPNoDelay')      (Rk $i.Yol 'TCPNoDelay' 1)))      { return $false }
            if (-not (Esit-Reg (Oku-Reg $i.Yol 'TcpDelAckTicks')  (Rk $i.Yol 'TcpDelAckTicks' 0)))  { return $false }
        }
        return $true
    }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($i in @(Nagle-Yollari)) {
            $c1 = Uygula-Reg (Rk $i.Yol 'TcpAckFrequency' 1) $Yedek
            $c2 = Uygula-Reg (Rk $i.Yol 'TCPNoDelay' 1) $Yedek
            $c3 = Uygula-Reg (Rk $i.Yol 'TcpDelAckTicks' 0) $Yedek
            if ($c1 -or $c2 -or $c3) { Yaz-Log "    $($i.Kart): Nagle kapatıldı" 'Gray'; $d = $true }
        }
        return $d
    }
}

$Cs2QosAdi = 'CS2_DSCP_46'
$OzelCs2Qos = @{
    Tur = 'Ozel'; Kimlik = 'Cs2QosDscp'; Etiket = 'cs2.exe UDP QoS öncelik etiketi (DSCP 46)'
    Kontrol = {
        if (-not (Get-Command Get-NetQosPolicy -ErrorAction SilentlyContinue)) { return $null }
        $q = Get-NetQosPolicy -Name $Cs2QosAdi -ErrorAction SilentlyContinue | Select-Object -First 1
        return ([bool]$q -and $q.AppPathNameMatchCondition -eq 'cs2.exe' -and "$($q.IPProtocol)" -eq 'UDP' -and [int]$q.DSCPAction -eq 46)
    }
    Uygula = {
        param($Yedek)
        if (-not (Get-Command New-NetQosPolicy -ErrorAction SilentlyContinue)) { return $false }
        $q = Get-NetQosPolicy -Name $Cs2QosAdi -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($q -and $q.AppPathNameMatchCondition -eq 'cs2.exe' -and "$($q.IPProtocol)" -eq 'UDP' -and [int]$q.DSCPAction -eq 46) { return $false }
        if ($q) {
            $Yedek.Add(@{ Tur = 'QosIlke'; Ad = $Cs2QosAdi; Vardi = $true; Uygulama = "$($q.AppPathNameMatchCondition)"; Protokol = "$($q.IPProtocol)"; Dscp = [int]$q.DSCPAction }) | Out-Null
            Remove-NetQosPolicy -Name $Cs2QosAdi -Confirm:$false -ErrorAction SilentlyContinue
        } else {
            $Yedek.Add(@{ Tur = 'QosIlke'; Ad = $Cs2QosAdi; Vardi = $false }) | Out-Null
        }
        New-NetQosPolicy -Name $Cs2QosAdi -AppPathNameMatchCondition 'cs2.exe' -IPProtocolMatchCondition UDP -DSCPAction 46 -NetworkProfile All -ErrorAction Stop | Out-Null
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
    Tur = 'Ozel'; Kimlik = 'GirisCihaziGuc'; Etiket = 'Fare/klavye/USB aygıt güç kapatma kapalı'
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
    Tur = 'Ozel'; Kimlik = 'BellekSikistirma'; Etiket = 'Bellek sıkıştırma (MemoryCompression) açık'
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
    Tur = 'Ozel'; Kimlik = 'DnsCloudflare'; Etiket = 'DNS: Cloudflare (1.1.1.1 / 1.0.0.1)'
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
    Tur = 'Ozel'; Kimlik = 'AutoTuning'; Etiket = 'TCP Auto-Tuning kapalı'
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
    Tur = 'Ozel'; Kimlik = 'TrimGorevi'; Etiket = "Haftalık TRIM görevi ($TrimGorevAdi)"
    Kontrol = {
        $g = Al-Gorevler | Where-Object { $_.TaskPath -eq '\' -and $_.TaskName -eq $TrimGorevAdi } | Select-Object -First 1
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

# AMD kullanim verisi: yalnizca AMD yazilimi kuruluysa (AMD\CN anahtari varsa) uygulanir
$AmdCnYolu = 'HKLM:\SOFTWARE\AMD\CN'
$OzelAmdKullanim = @{
    Tur = 'Ozel'; Kimlik = 'AmdKullanimVerisi'; Etiket = 'AMD kullanım verisi toplama kapalı (CollectAMDUsage)'
    Kontrol = {
        if (-not (Test-Path $AmdCnYolu)) { return $null }
        return (Esit-Reg (Oku-Reg $AmdCnYolu 'CollectAMDUsage') (Rk $AmdCnYolu 'CollectAMDUsage' 0))
    }
    Uygula = {
        param($Yedek)
        if (-not (Test-Path $AmdCnYolu)) { return $false }
        return (Uygula-Reg (Rk $AmdCnYolu 'CollectAMDUsage' 0) $Yedek)
    }
}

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

    @{ Id = 'agkarti'; Varsayilan = $false; Ad = 'Ağ kartı gecikme ayarları'
       Aciklama = 'Kablolu ve kablosuz ağ kartı sürücüsünün gecikme ayarları: paketleri biriktirip topluca işleme (Interrupt Moderation), büyük paket birleştirme (LSO) ve akış denetimi kapatılır, alım ve gönderim tamponları 512 yapılır (gereksiz yerel kuyruk şişmesini önler), ağdan uyandırma kapatılır. Kartın desteklemediği ayar atlanır. Yan etkileri: yoğun indirmede işlemci kullanımı artar; ağdan uyandırma (Wake-on-LAN) kullanıyorsan uygulama. Uygularken ve geri alırken internet birkaç saniye kesilir.'
       Ogeler = @(
        (Ak '*InterruptModeration' 0 'Kesme biriktirme (Interrupt Moderation) kapalı'),
        (Ak '*FlowControl' 0 'Akış denetimi (Flow Control) kapalı'),
        (Ak '*LsoV2IPv4' 0 'Büyük paket birleştirme (LSO v2, IPv4) kapalı'),
        (Ak '*LsoV2IPv6' 0 'Büyük paket birleştirme (LSO v2, IPv6) kapalı'),
        (Ak '*ReceiveBuffers' 512 'Alım tamponu 512'),
        (Ak '*TransmitBuffers' 512 'Gönderim tamponu 512'),
        (Ak '*WakeOnMagicPacket' 0 'Ağdan uyandırma (Magic Packet) kapalı'),
        (Ak '*WakeOnPattern' 0 'Ağdan uyandırma (Pattern Match) kapalı')
       ) },

    @{ Id = 'aggecikme'; Varsayilan = $false; Ad = 'Ağ yığını: AFD UDP, Nagle ve CS2 QoS'
       Aciklama = 'Windows ağ yığını gecikme ayarları: UDP paketlerini hızlı çekirdek yoluna alan AFD eşikleri (FastSend/FastCopy = 65536, DoNotHoldNicBuffers = 1), aktif ağ kartlarında TCP Nagle algoritmasının kapatılması (TcpAckFrequency/TCPNoDelay) ve cs2.exe UDP paketlerine QoS öncelik etiketi (DSCP 46). AFD ve Nagle yeniden başlatma ister; modem/router QoS desteklemiyorsa DSCP etiketi zararsızca yok sayılır.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastSendDatagramThreshold' 65536 'DWord' 'AFD UDP hızlı gönderim eşiği (65536)'),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastCopyReceiveThreshold' 65536 'DWord' 'AFD UDP hızlı alım eşiği (65536)'),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'DoNotHoldNicBuffers' 1 'DWord' 'AFD ağ kartı tamponlarını bekletme kapalı'),
        $OzelNagle,
        $OzelCs2Qos
       ) },

    @{ Id = 'acilis'; Varsayilan = $false; Ad = 'Açılış zamanlayıcısı: Windows varsayılanı'
       Aciklama = 'ReviOS ve bazı ince ayar araçlarının açılışa eklediği zamanlayıcı ayarlarını (useplatformtick, disabledynamictick, useplatformclock) kaldırıp Windows varsayılanına döndürür. Bu ayarların oyunlara faydası kanıtlanmış değil; bazı bilgisayarlarda gecikmeyi artırabilir ve 0x101 mavi ekranında şüphelidir, ama kesin kanıt yok. Yeniden başlatma ister.'
       Ogeler = @(
        (Bk 'useplatformtick' 'useplatformtick kaldırılmış'),
        (Bk 'disabledynamictick' 'disabledynamictick kaldırılmış'),
        (Bk 'useplatformclock' 'useplatformclock kaldırılmış')
       ) },

    @{ Id = 'dns'; Varsayilan = $false; Ad = 'DNS: Cloudflare (1.1.1.1)'
       Aciklama = 'Bağlı kablolu/kablosuz kartların DNS sunucusu 1.1.1.1 ve 1.0.0.1 yapılır. Şirket veya okul ağındaysan işaretleme.'
       Ogeler = @( $OzelDNS ) },

    @{ Id = 'guc'; Varsayilan = $true; Ad = 'USB ve PCIe güç tasarrufu (gecikme)'
       Aciklama = 'Güç planında USB seçici askıya alma ve PCIe bağlantı durumu güç yönetimi (ASPM) kapatılır; fare, klavye ve USB denetleyicileri için "güç tasarrufu için bilgisayar bu aygıtı kapatabilir" seçeneği kaldırılır. Uyku/uyanma geçişlerinden kaynaklanan küçük gecikme sıçramalarını önler. Dizüstü bilgisayarda pil süresini biraz kısaltabilir.'
       Ogeler = @( $OzelUsb, $OzelPcie, $OzelGirisCihazi ) },

    @{ Id = 'guvenlik'; Varsayilan = $true; Ad = 'Güvenlik ve sistem düzeltmeleri'
       Aciklama = 'Kullanıcı Hesabı Denetimi (UAC) varsayılan seviyede açılır, sunucu ayarı LargeSystemCache kapatılır, bellek sıkıştırma açılır, Internet Explorer 11 / Work Folders / PowerShell 2.0 kaldırılır. UAC ve özellikler yeniden başlatma ister.'
       Ogeler = @(
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'ConsentPromptBehaviorAdmin' 5),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'PromptOnSecureDesktop' 1),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'LargeSystemCache' 0),
        $OzelBellekSikistirma,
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
       Aciklama = 'Politika ile: Edge''in tanılama verisi, kişiselleştirme raporlama, öneriler, alışveriş asistanı, Rewards, koleksiyonlar, arka planda çalışma ve açılışta ön yükleme kapatılır. Chrome''un kullanım istatistikleri, geri bildirim, genişletilmiş Güvenli Tarama raporlaması ve pencere kapanınca arka planda çalışması kapatılır (Brave için de). Brave''in Rewards, Wallet, VPN, Leo AI, haberler, Talk, Tor ve kullanım istatistikleri (Stats Ping, P3A) kapatılır. Standart Güvenli Tarama koruması açık kalır. Tarayıcı kurulu değilse politika yine yazılır, zararı yoktur.'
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
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BackgroundModeEnabled' 0),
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

    @{ Id = 'derintelemetri'; Varsayilan = $true; Ad = 'Derin Windows telemetrisi'
       Aciklama = 'DiagTrack kapalıyken bile çalışan izleme oturumları (AutoLogger: DiagLog, SQMLogger, DiagTrack dinleyicileri) kapatılır. Windows 11 yapay zekâ / Recall / Click to Do, hata raporlama ek ayarları, el yazısı veri paylaşımı, çevrimiçi konuşma tanıma, yazma kişiselleştirmesi, arama kutusundaki günlük içerik ve bulut araması, Başlat önerileri ve hesap bildirimleri, "kurulumu tamamla" ekranı, konum politikası, Windows Media DRM çevrimiçi erişimi, Media Player kullanım takibi, Spotlight ve önerilen içerik, mağazanın sessizce uygulama kurması, mesaj eşitleme, çevrimiçi yazı tipi indirme, çevrimdışı harita indirme, Insider / deneme yapılandırması, program uyumluluk izleme ve KMS doğrulama verisi kapatılır. Uygulamaların tanılama bilgisi, hesap, arama geçmişi, kişiler, mesajlar, görevler ve konuma erişimi engellenir (mikrofon ve kamera açık kalır). Telemetri / tanılama görevleri ve servisleri (Diagnostics Hub, Insider, Mağaza demo) kapatılır.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener' 'Start' 0),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\Diagtrack-Listener' 'Start' 0),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\DiagLog' 'Start' 0),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\SQMLogger' 'Start' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'Disabled' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'DontSendAdditionalData' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'LoggingDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports' 'PreventHandwritingErrorReports' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\TabletPC' 'PreventHandwritingDataSharing' 1),
        (Rk 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' 'HasAcceptedPrivacyPolicy' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization' 'AllowInputPersonalization' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowSearchToUseLocation' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDynamicSearchBoxEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDeviceSearchHistoryEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsMSACloudSearchEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsAADCloudSearchEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_AccountNotifications' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocationScripting' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\WMDRM' 'DisableOnline' 1),
        (Rk 'HKCU:\Software\Microsoft\MediaPlayer\Preferences' 'UsageTracking' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsGetDiagnosticInfo' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessAccountInfo' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessCallHistory' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessContacts' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessMessaging' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessTasks' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessLocation' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'ConfigureWindowsSpotlight' 2),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableThirdPartySuggestions' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightFeatures' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightWindowsWelcomeExperience' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightOnActionCenter' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightOnSettings' 1),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'ContentDeliveryAllowed' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'PreInstalledAppsEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'PreInstalledAppsEverEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'OemPreInstalledAppsEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'FeatureManagementEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Messaging' 'AllowMessageSync' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableFontProviders' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AutoDownloadAndUpdateMapData' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AllowUntriggeredNetworkTrafficOnSettingsPage' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds' 'AllowBuildPreview' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds' 'EnableConfigFlighting' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'DisablePCA' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Software Protection Platform' 'NoGenTicket' 1),
        (Gk 'StartupAppTask' '\Microsoft\Windows\Application Experience\'),
        (Gk 'PcaPatchDbTask' '\Microsoft\Windows\Application Experience\'),
        (Gk 'SdbinstMergeDbTask' '\Microsoft\Windows\Application Experience\'),
        (Gk 'Sqm-Tasks' '\Microsoft\Windows\PI\'),
        (Gk 'GatherNetworkInfo' '\Microsoft\Windows\NetTrace\'),
        (Gk 'AnalyzeSystem' '\Microsoft\Windows\Power Efficiency Diagnostics\'),
        (Gk 'MapsUpdateTask' '\Microsoft\Windows\Maps\'),
        (Gk 'CreateObjectTask' '\Microsoft\Windows\CloudExperienceHost\'),
        (Gk 'RecommendedTroubleshootingScanner' '\Microsoft\Windows\Diagnosis\'),
        (Gk 'Scheduled' '\Microsoft\Windows\Diagnosis\'),
        (Gk 'FamilySafetyMonitor' '\Microsoft\Windows\Shell\'),
        (Gk 'Device' '\Microsoft\Windows\Device Information\'),
        (Gk 'Device User' '\Microsoft\Windows\Device Information\'),
        (Gk 'Diagnostics' '\Microsoft\Windows\DiskFootprint\'),
        (Gk 'BackgroundUploadTask' '\Microsoft\Windows\SettingSync\'),
        (Gk 'NetworkStateChangeTask' '\Microsoft\Windows\SettingSync\'),
        (Gk 'LoginCheck' '\Microsoft\Windows\PushToInstall\'),
        (Gk 'Registration' '\Microsoft\Windows\PushToInstall\'),
        (Gk 'Notifications' '\Microsoft\Windows\Location\'),
        (Gk 'WindowsActionDialog' '\Microsoft\Windows\Location\'),
        (Gk 'SpeechModelDownloadTask' '\Microsoft\Windows\Speech\'),
        (Gk 'ResolutionHost' '\Microsoft\Windows\WDI\'),
        (Sk 'diagnosticshub.standardcollector.service' 4), (Sk 'wisvc' 4), (Sk 'RetailDemo' 4)
       ) },

    @{ Id = 'tanilama'; Varsayilan = $false; Ad = 'Tanılama servisleri ve sensörler (yan etkili)'
       Aciklama = 'Tanılama ilkesi servisleri (DPS, WdiServiceHost, WdiSystemHost) ve Program Uyumluluk Yardımcısı (PcaSvc) kapatılır, sensörler politika ile kapatılır. Yan etkileri: Windows''un yerleşik sorun gidericileri (ör. Ağ Sorun Gidericisi) çalışmaz, çok eski bazı oyunların uyumluluk katmanı etkilenebilir, laptop / tablette ekran döndürme ve ortam ışığı sensörü kapanır.'
       Ogeler = @(
        (Sk 'DPS' 4), (Sk 'WdiServiceHost' 4), (Sk 'WdiSystemHost' 4), (Sk 'PcaSvc' 4),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableSensors' 1)
       ) },

    @{ Id = 'donanimtelemetri'; Varsayilan = $true; Ad = 'Donanım sürücüsü telemetrisi (AMD, Intel)'
       Aciklama = 'AMD yazılımı kuruluysa AMD kullanım verisi toplama kapatılır. Intel kullanım raporu ve analiz servisleri (IntelSURService, IntelAnalyticsService) ve Intel telemetri görevleri kapatılır. Bu donanım / yazılım yoksa hiçbir şey yapılmaz. Sürücülere, FreeSync''e veya kontrol panellerine dokunulmaz.'
       Ogeler = @(
        $OzelAmdKullanim,
        (Sk 'IntelSURService' 4), (Sk 'IntelAnalyticsService' 4),
        (Gk '*Intel*Telemetry*'), (Gk '*IntelSUR*')
       ) },

    @{ Id = 'uygulamatelemetri'; Varsayilan = $true; Ad = 'Office telemetrisi'
       Aciklama = 'Microsoft Office (2016 / 2019 / 2021 / 365) için telemetri, müşteri deneyimi programı, müşteri verisi gönderimi ve geri bildirim (e-posta / ekran görüntüsü ekleme dahil) politika ile kapatılır; Office telemetri aracısı ve arka plan gönderme bakım görevleri kapatılır. Office güncelleme görevlerine dokunulmaz. Office kurulu değilse politika yine yazılır, zararı yoktur.'
       Ogeler = @(
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry' 'SendTelemetry' 3),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry' 'DisableTelemetry' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common' 'qmenable' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common' 'sendcustomerdata' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Feedback' 'Enabled' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Feedback' 'IncludeEmail' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Feedback' 'IncludeScreenshot' 0),
        (Gk 'OfficeTelemetryAgentLogOn*'), (Gk 'OfficeTelemetryAgentFallBack*'),
        (Gk 'Office Background Push Maintenance' '\Microsoft\Office\')
       ) },

    @{ Id = 'sistemtepki'; Varsayilan = $false; Ad = 'Sistem tepkisi ve arka plan (ReviOS ayarları)'
       Aciklama = 'ReviOS''un kendiliğinden yaptığı ayarlar; ReviOS olmayan bilgisayara aynı kurulumu taşımak için: ön plandaki programa daha kısa ve öncelikli işlemci dilimi (Win32PrioritySeparation = 38), iletişim sırasında diğer seslerin kısılması kapalı, Game Bar açılış paneli ve kumanda tuşu kapalı, minimum işlemci durumu %100 ve disk uykusu kapalı (fişe takılıyken; laptopta pil tüketimini artırır), hata raporlama ve uzak kayıt defteri servisleri kapalı, Xbox servisleri kapalı (Xbox uygulaması / Game Pass kullanıyorsan uygulama).'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 38),
        (Rk 'HKCU:\Software\Microsoft\Multimedia\Audio' 'UserDuckingPreference' 3),
        (Rk 'HKCU:\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\GameBar' 'ShowStartupPanel' 0),
        $OzelMinIslemci, $OzelDiskUykusu,
        (Sk 'WerSvc' 4), (Sk 'RemoteRegistry' 4),
        (Sk 'XblAuthManager' 4), (Sk 'XblGameSave' 4), (Sk 'XboxNetApiSvc' 4)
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
       Ogeler = @( $OzelGpuMsi ) },

    @{ Id = 'irqpinning'; Varsayilan = $false; Ad = 'Çekirdek kesme yönlendirme (IRQ Pinning + RSS)'
       Aciklama = 'Ekran kartı, USB 3.1 xHCI (fare/klavye) ve aktif Ethernet kartının donanım kesmelerini Core 0''dan ayırıp farklı fiziksel çekirdeklere sabitler (16+ izlekte GPU: CPU 4, USB: CPU 8, Ethernet: CPU 12; RSS: CPU 10-14). 8 izlekten az işlemcilerde uygulanmaz. DİKKAT: Çekirdek kesme politikasını değiştirir; yeniden başlatma ister ve DDU / sürücü kurulumunda sıfırlanabilir. Sorun yaşarsan Geri Al ile dönebilirsin.'
       Ogeler = @( $OzelIrqGpu, $OzelIrqUsb, $OzelIrqAg, $OzelAgRss ) },

    @{ Id = 'oyunileri'; Varsayilan = $false; Ad = 'Oyun gecikme ince ayarları (CS2 CFG + Speed Shift)'
       Aciklama = 'Yalnızca cs2.exe süreci için Control Flow Guard (CFG) kapatılır (sistem geneli güvenlik etkilenmez; DirectX DLL bitmap sürtünmesini azaltır) ve aktif güç planında Intel Speed Shift tepki önceliği (PERFEPP) 0 yapılır. Soğutması zayıf sistemlerde PERFEPP = 0 kısa süreli ısı/fan sıçraması yapabilir; oyun içi sıcaklığı izleyip gerekirse Geri Al ile döndürebilirsin.'
       Ogeler = @( $OzelCs2Cfg, $OzelSpeedShiftEpp ) }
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
    @{ Ad = 'Gizlilik';           Idler = @('gizlilik', 'ekgizlilik', 'derintelemetri', 'tarayici', 'uygulamatelemetri', 'donanimtelemetri', 'servis', 'gorev', 'tanilama') }
    @{ Ad = 'Oyun ve gecikme';    Idler = @('oyun', 'guc', 'tcp', 'gpumsi', 'irqpinning', 'oyunileri') }
    @{ Ad = 'Ağ';                 Idler = @('ag', 'agkarti', 'aggecikme', 'dns') }
    @{ Ad = 'Sistem';             Idler = @('guvenlik', 'surucu', 'trim', 'ntfs', 'kullanim', 'sistemtepki', 'acilis') }
    @{ Ad = 'İleri ve tercihler'; Idler = @('gorunum', 'ileri') }
)

function Al-Rozet([string]$Id) {
    switch ($Id) {
        'gpumsi'     { return 'riskli' }
        'irqpinning' { return 'riskli' }
        'ileri'      { return 'ölçülmemiş' }
        'aggecikme'  { return 'ölçülmemiş' }
        'gorunum'    { return 'tercih' }
        'sistemtepki'{ return 'tercih' }
        'tanilama'   { return 'tercih' }
        'agkarti'    { return 'tercih' }
        'oyunileri'  { return 'tercih' }
        'acilis'     { return 'ölçülmemiş' }
        'dns'        { return 'tercih' }
        default      { return '' }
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
            [void]$ogeler.Add([pscustomobject]@{ Etiket = (Oge-Etiketi $o); Anahtar = (Oge-Anahtari $o); Durum = [bool]$s })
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

# Durumu tek geciste kontrol eder, loga yazar ve Al-Durum sonucunu dondurur
function Kontrol-HepsiDurum([switch]$DetayGoster) {
    $tum = Al-Durum
    Yaz-Log '--- Mevcut durum ---' 'DeepSkyBlue'
    foreach ($k in $tum) {
        $renk = if ($k.Toplam -eq 0) { 'Gray' } elseif ($k.Tamam -eq $k.Toplam) { 'LightGreen' } elseif ($k.Tamam -eq 0) { 'Salmon' } else { 'Gold' }
        $durum = if ($k.Toplam -eq 0) { 'bu bilgisayarda uygulanacak bir şey yok' } else { "$($k.Tamam)/$($k.Toplam) uygulanmış" }
        Yaz-Log ("  {0,-48} {1}" -f $k.Ad, $durum) $renk
        if ($DetayGoster) {
            foreach ($o in $k.Ogeler) { if (-not $o.Durum) { Yaz-Log "      [ ] $($o.Etiket)" 'DarkGray' } }
        }
    }
    return $tum
}

# ---------------------------------------------------------------------
#  Benim ayarlarim: madde madde profil (Profil.json)
# ---------------------------------------------------------------------
$ProfilDosyasi = Join-Path $Kok 'Profil.json'

function Oge-Anahtari($Oge) {
    switch ($Oge.Tur) {
        'Reg'     { return "Reg|$($Oge.Yol)|$($Oge.Ad)" }
        'Servis'  { return "Servis|$($Oge.Ad)" }
        'Gorev'   { return "Gorev|$($Oge.Yol)|$($Oge.Ad)" }
        'Ozellik' { return "Ozellik|$($Oge.Ad)" }
        'AgKarti' { return "AgKarti|$($Oge.Ad)" }
        'Bcd'     { return "Bcd|$($Oge.Ad)" }
        'Ozel'    { if ($Oge.Kimlik) { return "Ozel|$($Oge.Kimlik)" }; return "Ozel|$($Oge.Etiket)" }
    }
}

# Bu bilgisayarda uygulanmis (✓) her ogeyi profile alir
function Olustur-Profil {
    Sifirla-Onbellek
    $liste = New-Object System.Collections.ArrayList
    foreach ($g in $Gruplar) {
        foreach ($o in $g.Ogeler) {
            if ((Kontrol-Oge $o) -eq $true) { [void]$liste.Add([pscustomobject]@{ Grup = $g.Id; Anahtar = (Oge-Anahtari $o) }) }
        }
    }
    Sifirla-Onbellek
    [pscustomobject]@{
        Surum      = $script:Surum
        Tarih      = (Get-Date -Format 'yyyy-MM-dd HH:mm')
        Bilgisayar = $env:COMPUTERNAME
        Ogeler     = @($liste.ToArray())
    }
}

# Once gecici dosyaya yazar, sonra yerine koyar: yarida kalan kayit eski profili bozmaz. Basarisizsa hata firlatir.
function Kaydet-Profil($Profil, [string]$Dosya = $ProfilDosyasi) {
    $gecici = "$Dosya.tmp"
    try {
        $Profil | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $gecici -Encoding UTF8 -ErrorAction Stop
        Move-Item -LiteralPath $gecici -Destination $Dosya -Force -ErrorAction Stop
    } finally { if (Test-Path -LiteralPath $gecici) { Remove-Item -LiteralPath $gecici -Force -ErrorAction SilentlyContinue } }
}

function Yenile-Profil([string]$Dosya) {
    try {
        $p = Olustur-Profil
        Kaydet-Profil $p $Dosya
        Yaz-Log "Profil kaydedildi: $(@($p.Ogeler).Count) ayar → $Dosya" 'LightGreen'
        return $true
    } catch { Yaz-Log "Profil kaydedilemedi, eski profil duruyor: $($_.Exception.Message)" 'Salmon'; return $false }
}

function Oku-Profil([string]$Dosya = $ProfilDosyasi) {
    if (-not (Test-Path -LiteralPath $Dosya)) { return $null }
    try {
        $p = Get-Content -LiteralPath $Dosya -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $p -or -not ($p.PSObject.Properties.Name -contains 'Ogeler')) { return $null }
        return $p
    } catch { return $null }
}

# Profildeki girdilere gore suzulmus grup kopyalari (asil gruplar degismez)
function Profil-Gruplari($Profil) {
    $istenen = @{}
    foreach ($e in @($Profil.Ogeler)) { $istenen["$($e.Grup)#$($e.Anahtar)"] = $true }
    $bulunan = 0
    $sonuc = New-Object System.Collections.ArrayList
    foreach ($g in $Gruplar) {
        $ogeler = @($g.Ogeler | Where-Object { $istenen.ContainsKey("$($g.Id)#$(Oge-Anahtari $_)") })
        if ($ogeler.Count -eq 0) { continue }
        $bulunan += $ogeler.Count
        [void]$sonuc.Add(@{ Id = $g.Id; Ad = $g.Ad; Ogeler = $ogeler })
    }
    $bilinen = @{}
    foreach ($g in $Gruplar) { foreach ($o in $g.Ogeler) { $bilinen["$($g.Id)#$(Oge-Anahtari $o)"] = $true } }
    $atlananlar = @($Profil.Ogeler | Where-Object { -not $bilinen.ContainsKey("$($_.Grup)#$($_.Anahtar)") } | ForEach-Object { "$($_.Grup): $($_.Anahtar)" } | Select-Object -Unique)
    return @{ Gruplar = @($sonuc.ToArray()); Atlanan = ($istenen.Count - $bulunan); AtlananAdlar = $atlananlar }
}

# Profilde olup bu bilgisayarda uygulanmamis ayarlarin adlari. $Durum: grup Id -> Al-Durum ogesi
function Profil-Eksikleri($Profil, $Durum) {
    foreach ($e in @($Profil.Ogeler)) {
        $d = $Durum[[string]$e.Grup]
        if (-not $d) { continue }
        $o = $d.Ogeler | Where-Object { $_.Anahtar -eq $e.Anahtar } | Select-Object -First 1
        if ($o -and -not $o.Durum) { "$($d.Ad) → $($o.Etiket)" }
    }
}

function Profil-Durumu($Profil) {
    Sifirla-Onbellek
    $tamam = 0; $toplam = 0
    foreach ($g in (Profil-Gruplari $Profil).Gruplar) {
        foreach ($o in $g.Ogeler) {
            $s = Kontrol-Oge $o
            if ($null -eq $s) { continue }
            $toplam++; if ($s) { $tamam++ }
        }
    }
    Sifirla-Onbellek
    return @{ Tamam = $tamam; Toplam = $toplam }
}

# ---------------------------------------------------------------------
#  Araclar: DNS hiz testi (yalniz oneri; hicbir ayar degistirilmez)
# ---------------------------------------------------------------------
function Yeni-DnsAday($Ad, $Adres, $Port, $V6Adres, $V6Port, $Not = '') {
    [pscustomobject]@{ Ad = $Ad; Adres = $Adres; Port = $Port; V6Adres = $V6Adres; V6Port = $V6Port; Not = $Not }
}
# GoodbyeDPI'in --dns-addr ile yonlendirebilecegi, 53 disi portta yanit veren sunucular
$DnsAdaylariGdpi = @(
    (Yeni-DnsAday 'Yandex' '77.88.8.8' 1253 '2a02:6b8::feed:0ff' 1253),
    (Yeni-DnsAday 'AdGuard' '94.140.14.14' 5353 '2a10:50c0::ad1:ff' 5353 'reklam ve izleyici engeller'),
    (Yeni-DnsAday 'AdGuard filtresiz' '94.140.14.140' 5353 '2a10:50c0::1:ff' 5353),
    (Yeni-DnsAday 'OpenDNS' '208.67.222.222' 5353 '2620:119:35::35' 5353),
    (Yeni-DnsAday 'Quad9' '9.9.9.9' 9953 '2620:fe::fe' 9953)
)
$DnsAdaylariNormal = @(
    (Yeni-DnsAday 'Cloudflare' '1.1.1.1' 53 $null $null),
    (Yeni-DnsAday 'Google' '8.8.8.8' 53 $null $null),
    (Yeni-DnsAday 'Quad9' '9.9.9.9' 53 $null $null),
    (Yeni-DnsAday 'AdGuard' '94.140.14.14' 53 $null $null 'reklam ve izleyici engeller'),
    (Yeni-DnsAday 'OpenDNS' '208.67.222.222' 53 $null $null)
)
$DnsOlcumAlanlari = @('www.google.com', 'www.youtube.com', 'discord.com', 'steamcommunity.com', 'www.cloudflare.com')

function Coz-GoodbyeDpi([string]$KomutSatiri) {
    $s = @{ DnsAdres = $null; DnsPort = $null; V6Adres = $null; V6Port = $null }
    if ($KomutSatiri -match '--dns-addr\s+(\S+)')   { $s.DnsAdres = $Matches[1] }
    if ($KomutSatiri -match '--dns-port\s+(\d+)')   { $s.DnsPort = [int]$Matches[1] }
    if ($KomutSatiri -match '--dnsv6-addr\s+(\S+)') { $s.V6Adres = $Matches[1] }
    if ($KomutSatiri -match '--dnsv6-port\s+(\d+)') { $s.V6Port = [int]$Matches[1] }
    return $s
}

# Komut satirindan exe yolunu atip "goodbyedpi.exe <argumanlar>" bicimine getirir
function Gdpi-Argumanlari([string]$KomutSatiri) {
    if ($KomutSatiri -match '(?i)goodbyedpi\.exe"?\s*(.*)$') { return (($Matches[1] -replace '\s+', ' ').Trim()) }
    return (($KomutSatiri -replace '\s+', ' ').Trim())
}

function Al-GoodbyeDpi {
    $p = Get-CimInstance Win32_Process -Filter "Name='goodbyedpi.exe'" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) { return @{ Calisiyor = $false; KomutSatiri = $null; Klasor = $null; CmdDosyasi = $null } }
    $klasor = $null; $cmd = $null
    if ($p.ExecutablePath) {
        $klasor = Split-Path (Split-Path $p.ExecutablePath)
        $calisan = Gdpi-Argumanlari $p.CommandLine
        foreach ($f in @(Get-ChildItem -LiteralPath $klasor -Filter *.cmd -ErrorAction SilentlyContinue)) {
            $satir = Get-Content -LiteralPath $f.FullName -ErrorAction SilentlyContinue | Where-Object { $_ -match '(?i)goodbyedpi\.exe' } | Select-Object -First 1
            if ($satir -and (Gdpi-Argumanlari $satir) -eq $calisan) { $cmd = $f.Name; break }
        }
    }
    return @{ Calisiyor = $true; KomutSatiri = $p.CommandLine; Klasor = $klasor; CmdDosyasi = $cmd }
}

# Bir metindeki --dns-addr/--dns-port (ve varsa --dnsv6-*) degerlerini adayinkilerle degistirir.
# Port yazmiyorsa (GoodbyeDPI varsayilani 53) adresin hemen arkasina eklenir; v6 satiri yoksa eklenmez.
function Degistir-GdpiDns([string]$Metin, $Aday) {
    $t = $Metin -replace '--dns-addr\s+\S+', "--dns-addr $($Aday.Adres)"
    if ($t -match '--dns-port\s+\d+') { $t = $t -replace '--dns-port\s+\d+', "--dns-port $($Aday.Port)" }
    else { $t = $t -replace '(--dns-addr\s+\S+)', "`$1 --dns-port $($Aday.Port)" }
    if ($Aday.V6Adres -and $t -match '--dnsv6-addr\s+\S+') {
        $t = $t -replace '--dnsv6-addr\s+\S+', "--dnsv6-addr $($Aday.V6Adres)"
        if ($t -match '--dnsv6-port\s+\d+') { $t = $t -replace '--dnsv6-port\s+\d+', "--dnsv6-port $($Aday.V6Port)" }
        else { $t = $t -replace '(--dnsv6-addr\s+\S+)', "`$1 --dnsv6-port $($Aday.V6Port)" }
    }
    return $t
}

function Yeni-GdpiKomutu([string]$KomutSatiri, $Aday) {
    return "goodbyedpi.exe $(Degistir-GdpiDns (Gdpi-Argumanlari $KomutSatiri) $Aday)"
}

# .cmd dosyasinin satirlari: --dns-addr iceren ilk goodbyedpi.exe satiri degisir, gerisi (start oneki dahil) aynen kalir
function Yeni-GdpiCmdSatirlari([string[]]$Satirlar, $Aday) {
    $degisti = $false
    $yeni = foreach ($s in $Satirlar) {
        if (-not $degisti -and $s -match '(?i)goodbyedpi\.exe' -and $s -match '--dns-addr\s+\S+') { $degisti = $true; Degistir-GdpiDns $s $Aday }
        else { $s }
    }
    return [pscustomobject]@{ Satirlar = @($yeni); Degisti = $degisti }
}

# Yanit: kimlik eslesmeli, yanit bayragi (QR) olmali, hata kodu (RCODE) 0 olmali; REFUSED/SERVFAIL basari sayilmaz
function Gecerli-DnsYaniti([byte[]]$Yanit, [int]$Kimlik) {
    if (-not $Yanit -or $Yanit.Length -lt 4) { return $false }
    if ($Yanit[0] -ne ($Kimlik -shr 8) -or $Yanit[1] -ne ($Kimlik -band 255)) { return $false }
    return ((($Yanit[2] -band 0x80) -ne 0) -and (($Yanit[3] -band 0x0F) -eq 0))
}

# Tek bir A sorgusu (UDP, ozel port destekli); ms ya da $null
function Sor-Dns([string]$Sunucu, [int]$Port, [string]$Alan, [int]$ZamanAsimi = 1500) {
    $id = Get-Random -Maximum 65535
    $paket = New-Object System.Collections.Generic.List[byte]
    $paket.AddRange([byte[]](($id -shr 8), ($id -band 255), 1, 0, 0, 1, 0, 0, 0, 0, 0, 0))
    foreach ($parca in $Alan.Split('.')) { $b = [Text.Encoding]::ASCII.GetBytes($parca); $paket.Add([byte]$b.Length); $paket.AddRange($b) }
    $paket.AddRange([byte[]](0, 0, 1, 0, 1))
    $u = New-Object Net.Sockets.UdpClient
    try {
        $u.Client.ReceiveTimeout = $ZamanAsimi
        $u.Connect($Sunucu, $Port)
        $sw = [Diagnostics.Stopwatch]::StartNew()
        [void]$u.Send($paket.ToArray(), $paket.Count)
        $uc = New-Object Net.IPEndPoint([Net.IPAddress]::Any, 0)
        $yanit = $u.Receive([ref]$uc)
        $ms = [int]$sw.ElapsedMilliseconds
        if (Gecerli-DnsYaniti $yanit $id) { return $ms }
        return $null
    } catch { return $null } finally { $u.Close() }
}

# TCP uzerinden DNS sorgusu. Baglanti kurulduktan SONRAKI sorgu suresini dondurur (UDP olcumuyle kiyaslanabilir).
# GoodbyeDPI yalniz UDP sorgularini yonlendirdigi icin, UDP'si yonlendirilen portlar bununla olculur.
function Sor-DnsTcp([string]$Sunucu, [int]$Port, [string]$Alan, [int]$ZamanAsimi = 1500) {
    $id = Get-Random -Maximum 65535
    $paket = New-Object System.Collections.Generic.List[byte]
    $paket.AddRange([byte[]](($id -shr 8), ($id -band 255), 1, 0, 0, 1, 0, 0, 0, 0, 0, 0))
    foreach ($parca in $Alan.Split('.')) { $b = [Text.Encoding]::ASCII.GetBytes($parca); $paket.Add([byte]$b.Length); $paket.AddRange($b) }
    $paket.AddRange([byte[]](0, 0, 1, 0, 1))
    $t = New-Object Net.Sockets.TcpClient
    try {
        $c = $t.BeginConnect($Sunucu, $Port, $null, $null)
        if (-not $c.AsyncWaitHandle.WaitOne($ZamanAsimi)) { return $null }
        $t.EndConnect($c)
        $akis = $t.GetStream(); $akis.ReadTimeout = $ZamanAsimi
        $veri = [byte[]](@([byte]($paket.Count -shr 8), [byte]($paket.Count -band 255)) + $paket.ToArray())
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $akis.Write($veri, 0, $veri.Length)
        $uz = New-Object byte[] 2
        if ($akis.Read($uz, 0, 2) -ne 2) { return $null }
        $n = ($uz[0] * 256) + $uz[1]
        $yanit = New-Object byte[] $n; $okunan = 0
        while ($okunan -lt $n) { $k = $akis.Read($yanit, $okunan, $n - $okunan); if ($k -le 0) { return $null }; $okunan += $k }
        $ms = [int]$sw.ElapsedMilliseconds
        if (Gecerli-DnsYaniti $yanit $id) { return $ms }
        return $null
    } catch { return $null } finally { $t.Close() }
}

# Bu porta giden UDP DNS sorgulari araya giren biri (GoodbyeDPI, ISS) tarafindan yanitlaniyor mu?
# Hicbir sunucunun olmadigi belge adresi (192.0.2.1, RFC 5737) yanit veriyorsa port "yonlendirilmis" sayilir.
function Yonlendirilmis-Port([int]$Port) {
    return ($null -ne (Sor-Dns '192.0.2.1' $Port 'www.google.com' 400))
}

# Olculecek adaylar: moda gore liste + listede olmayan mevcut sunucu
function Al-DnsAdaylari($Gdpi, [string]$MevcutAdres, [int]$MevcutPort = 53) {
    $liste = if ($Gdpi.Calisiyor -and (Coz-GoodbyeDpi $Gdpi.KomutSatiri).DnsAdres) { @($DnsAdaylariGdpi) } else { @($DnsAdaylariNormal) }
    if ($MevcutAdres -and -not ($liste | Where-Object { $_.Adres -eq $MevcutAdres -and $_.Port -eq $MevcutPort })) {
        $liste += (Yeni-DnsAday 'Mevcut DNS' $MevcutAdres $MevcutPort $null $null)
    }
    return $liste
}

function Olc-Dns($Adaylar) {
    $yonlu = @{}
    foreach ($p in @($Adaylar | ForEach-Object { [int]$_.Port } | Select-Object -Unique)) { $yonlu[$p] = Yonlendirilmis-Port $p }
    $sonuc = foreach ($a in $Adaylar) {
        $tcp = $yonlu[[int]$a.Port]
        $olcumler = @(foreach ($alan in $DnsOlcumAlanlari) {
            $m = if ($tcp) { Sor-DnsTcp $a.Adres $a.Port $alan } else { Sor-Dns $a.Adres $a.Port $alan }
            if ($null -ne $m) { $m }
        }) | Sort-Object
        $orta = if ($olcumler.Count) { [int]$olcumler[[int][Math]::Floor(($olcumler.Count - 1) / 2)] } else { $null }
        [pscustomobject]@{ Ad = $a.Ad; Adres = $a.Adres; Port = $a.Port; Ms = $orta; Not = $a.Not; Yontem = $(if ($tcp) { 'TCP' } else { 'UDP' }) }
    }
    $yanitli = @($sonuc | Where-Object { $null -ne $_.Ms } | Sort-Object Ms)
    $yanitsiz = @($sonuc | Where-Object { $null -eq $_.Ms })
    return @($yanitli + $yanitsiz)
}

function Sec-EnHizli($Sonuclar) {
    return (@($Sonuclar | Where-Object { $null -ne $_.Ms } | Sort-Object Ms) | Select-Object -First 1)
}

function Al-DnsOneri($Sonuclar, $Gdpi, [string]$MevcutAdres) {
    $en = Sec-EnHizli $Sonuclar
    if (-not $en) {
        return [pscustomobject]@{ Metin = 'Hiçbir DNS sunucusu yanıt vermedi, ölçüm yapılamadı. İnternet bağlantını kontrol et.'; Komut = $null }
    }
    $not = if ($en.Not) { " — $($en.Not)" } else { '' }
    if ($en.Adres -eq $MevcutAdres) {
        return [pscustomobject]@{ Metin = "Şu an zaten en hızlısını kullanıyorsun: $($en.Ad) ($($en.Ms) ms)."; Komut = $null }
    }
    $mevcut = $Sonuclar | Where-Object { $_.Adres -eq $MevcutAdres } | Select-Object -First 1
    # Olcum gurultusu: en hizli, mevcuttan en az 3 ms ve %15 daha hizli degilse degistirmeye degmez
    if ($mevcut -and $null -ne $mevcut.Ms -and ($mevcut.Ms - $en.Ms) -lt [Math]::Max(3, $mevcut.Ms * 0.15)) {
        return [pscustomobject]@{ Metin = "Şu an zaten en hızlısını kullanıyorsun sayılır: $($mevcut.Ad) ($($mevcut.Ms) ms). En hızlı ölçülen $($en.Ad) ($($en.Ms) ms); aradaki fark ölçüm hatası kadar, değiştirmeye değmez."; Komut = $null; Mod = $null; Aday = $en; Sunucular = $null }
    }
    $mevcutMetin = if ($mevcut -and $null -ne $mevcut.Ms) { " Şu an kullandığın $($mevcut.Ad): $($mevcut.Ms) ms." } elseif ($MevcutAdres) { " Şu an kullandığın sunucu ($MevcutAdres) yanıt vermedi." } else { '' }
    $gdpiDns = if ($Gdpi -and $Gdpi.Calisiyor) { (Coz-GoodbyeDpi $Gdpi.KomutSatiri).DnsAdres } else { $null }
    if ($gdpiDns) {
        $aday = $DnsAdaylariGdpi | Where-Object { $_.Adres -eq $en.Adres -and $_.Port -eq $en.Port } | Select-Object -First 1
        if (-not $aday) { $aday = Yeni-DnsAday $en.Ad $en.Adres $en.Port $null $null }
        $komut = Yeni-GdpiKomutu $Gdpi.KomutSatiri $aday
        if ($Gdpi.CmdDosyasi -and $Gdpi.Klasor) {
            $metin = "En hızlısı $($en.Ad) ($($en.Ms) ms)$not.$mevcutMetin GoodbyeDPI bütün DNS sorgularını yönlendirdiği için Windows DNS ayarı etkisiz. Uygula: $($Gdpi.CmdDosyasi) dosyası Yedekler klasörüne kopyalanır, içindeki goodbyedpi.exe satırı aşağıdakiyle değiştirilir ve GoodbyeDPI yeniden başlatılır."
            return [pscustomobject]@{ Metin = $metin; Komut = $komut; Mod = 'gdpi'; Aday = $aday; Sunucular = $null }
        }
        $metin = "En hızlısı $($en.Ad) ($($en.Ms) ms)$not.$mevcutMetin GoodbyeDPI bütün DNS sorgularını yönlendirdiği için Windows DNS ayarı etkisiz. Başlattığın .cmd dosyası bulunamadı; değiştirmek istersen başlattığın .cmd dosyasında goodbyedpi.exe satırını aşağıdakiyle değiştir ve GoodbyeDPI'ı yeniden başlat."
        return [pscustomobject]@{ Metin = $metin; Komut = $komut; Mod = $null; Aday = $aday; Sunucular = $null }
    }
    # Windows: en hizli + (varsa) ikinci en hizli farkli sunucu, ikisi de 53. port
    $sunucular = @(@($Sonuclar | Where-Object { $null -ne $_.Ms -and $_.Port -eq 53 } | Sort-Object Ms | ForEach-Object { $_.Adres }) | Select-Object -Unique -First 2)
    if (-not $sunucular -or $sunucular[0] -ne $en.Adres) {
        return [pscustomobject]@{ Metin = "En hızlısı $($en.Ad) ($($en.Ms) ms)$not.$mevcutMetin"; Komut = $null; Mod = $null; Aday = $en; Sunucular = $null }
    }
    $ikinci = if ($sunucular.Count -gt 1) { " (yedek: $($sunucular[1]))" } else { '' }
    $metin = "En hızlısı $($en.Ad) ($($en.Ms) ms)$not.$mevcutMetin Uygula: bağlı ağ kartlarının DNS'i $($sunucular[0])$ikinci yapılır; eski ayar Yedekler klasörüne kaydedilir, Geri al ile dönülür."
    return [pscustomobject]@{ Metin = $metin; Komut = $null; Mod = 'windows'; Aday = $en; Sunucular = $sunucular }
}

# Oneriyi bilgisayara uygular. Eski hali Yedekler\ altina "Geri al" ile okunabilen JSON olarak kaydedilir.
function Kaydet-AracYedegi($Kayitlar, [string]$Grup) {
    if (-not (Test-Path $YedekKlasoru)) { New-Item $YedekKlasoru -ItemType Directory | Out-Null }
    $dosya = Join-Path $YedekKlasoru ("yedek-{0}-{1}.json" -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd-HHmmss'))
    [ordered]@{
        Surum = $script:Surum; Tarih = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); Bilgisayar = $env:COMPUTERNAME
        Windows = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
        Gruplar = @($Grup); Kayitlar = @($Kayitlar)
    } | ConvertTo-Json -Depth 6 | Set-Content -Path $dosya -Encoding UTF8
    Yaz-Log "Yedek kaydedildi: $dosya" 'LightGreen'
    return $dosya
}

# GoodbyeDPI'i kapatip .cmd dosyasini yeniden calistirir; yeni surec gorulurse $true
function Yeniden-BaslatGdpi([string]$CmdYolu) {
    Get-Process goodbyedpi -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 20 -and (Get-Process goodbyedpi -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 250 }
    Start-Process -FilePath $env:ComSpec -ArgumentList ('/c ""' + $CmdYolu + '""') -WorkingDirectory (Split-Path $CmdYolu) -WindowStyle Hidden
    for ($i = 0; $i -lt 40; $i++) { Start-Sleep -Milliseconds 250; if (Get-Process goodbyedpi -ErrorAction SilentlyContinue) { return $true } }
    return $false
}

function Uygula-DnsOnerisi($Oneri, $Gdpi) {
    if ($Oneri.Mod -eq 'gdpi') {
        $yol = Join-Path $Gdpi.Klasor $Gdpi.CmdDosyasi
        $r = Yeni-GdpiCmdSatirlari @(Get-Content -LiteralPath $yol) $Oneri.Aday
        if (-not $r.Degisti) { Yaz-Log "> $($Gdpi.CmdDosyasi) içinde --dns-addr içeren goodbyedpi.exe satırı yok; değişiklik yapılmadı." 'Salmon'; return $false }
        if (-not (Test-Path $YedekKlasoru)) { New-Item $YedekKlasoru -ItemType Directory | Out-Null }
        $kopya = Join-Path $YedekKlasoru ("gdpi-{0}-{1}" -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $Gdpi.CmdDosyasi)
        Copy-Item -LiteralPath $yol -Destination $kopya
        [void](Kaydet-AracYedegi @(@{ Tur = 'GdpiCmd'; Yol = $yol; Kopya = $kopya }) "DNS: GoodbyeDPI -> $($Oneri.Aday.Ad)")
        Set-Content -LiteralPath $yol -Value $r.Satirlar -Encoding Default
        Yaz-Log "> $($Gdpi.CmdDosyasi) güncellendi: DNS $($Oneri.Aday.Ad) ($($Oneri.Aday.Adres):$($Oneri.Aday.Port))" 'LightGreen'
        if (Yeniden-BaslatGdpi $yol) { Yaz-Log '> GoodbyeDPI yeni DNS ile yeniden başlatıldı.' 'LightGreen' }
        else { Yaz-Log "> GoodbyeDPI yeniden başlatılamadı; $($Gdpi.CmdDosyasi) dosyasını yönetici olarak elle çalıştır." 'Salmon'; ipconfig /flushdns | Out-Null; return $false }
    } elseif ($Oneri.Mod -eq 'windows') {
        $yedek = New-Object System.Collections.ArrayList
        foreach ($k in @(DNS-Kartlari)) {
            $simdi = @((Get-DnsClientServerAddress -InterfaceIndex $k.ifIndex -AddressFamily IPv4).ServerAddresses)
            if (($simdi -join ',') -eq ($Oneri.Sunucular -join ',')) { continue }
            $statik = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($k.InterfaceGuid)" -ErrorAction SilentlyContinue).NameServer
            $yedek.Add(@{ Tur = 'DNS'; Kart = $k.Name; Statik = [bool]$statik; Sunucular = $simdi }) | Out-Null
            Set-DnsClientServerAddress -InterfaceIndex $k.ifIndex -ServerAddresses @($Oneri.Sunucular)
            Yaz-Log "> $($k.Name): DNS $($Oneri.Sunucular -join ', ') yapıldı." 'LightGreen'
        }
        if ($yedek.Count -eq 0) { Yaz-Log '> Kartlar zaten bu DNS sunucularını kullanıyor.' 'Gray' }
        else { [void](Kaydet-AracYedegi $yedek.ToArray() "DNS: $($Oneri.Aday.Ad)") }
    } else { Yaz-Log '> Bu öneri otomatik uygulanamıyor.' 'Gold'; return $false }
    ipconfig /flushdns | Out-Null
    return $true
}

# ---------------------------------------------------------------------
#  Araclar: bakim islemleri (arka planda calisir, ilerlemeyi loga yazar)
# ---------------------------------------------------------------------
# Harici komutu calistirir; ciktiyi dogru kod sayfasiyla okur
function Calistir-Komut([string]$Exe, [string]$Argumanlar, [Text.Encoding]$Kodlama = $null) {
    if (-not $Kodlama) { $Kodlama = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage) }
    $psi = New-Object Diagnostics.ProcessStartInfo($Exe, $Argumanlar)
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $Kodlama; $psi.StandardErrorEncoding = $Kodlama
    $p = [Diagnostics.Process]::Start($psi)
    $hata = $p.StandardError.ReadToEndAsync()
    $cikti = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    return @{ Kod = $p.ExitCode; Cikti = ($cikti + $hata.Result) }
}

# Ciktidaki ilerleme cubuklarini atip son anlamli satirlari loga yazar
function Yaz-KomutOzeti([string]$Cikti, [int]$Satir = 3) {
    $satirlar = @($Cikti -split "[\r\n]+" | ForEach-Object { ($_ -replace '\x00', '').Trim() } | Where-Object { $_ -and $_ -notmatch '^\[?[=\s\-]*\d+([.,]\d+)?%' })
    foreach ($s in ($satirlar | Select-Object -Last $Satir)) { Yaz-Log "    $s" 'Gainsboro' }
}

function Onar-SistemDosyalari {
    Yaz-Log '> Sistem dosyası onarımı: DISM (bileşen deposu) başlıyor. 10-30 dakika sürebilir...' 'DeepSkyBlue'
    $d = Calistir-Komut 'dism.exe' '/Online /Cleanup-Image /RestoreHealth'
    Yaz-KomutOzeti $d.Cikti
    Yaz-Log ("    DISM çıkış kodu: {0}" -f $d.Kod) $(if ($d.Kod -eq 0) { 'LightGreen' } else { 'Gold' })
    Yaz-Log '> SFC (sistem dosyası denetimi) başlıyor...' 'DeepSkyBlue'
    $s = Calistir-Komut 'sfc.exe' '/scannow' ([Text.Encoding]::Unicode)
    Yaz-KomutOzeti $s.Cikti 2
    Yaz-Log ("    SFC çıkış kodu: {0}. Ayrıntılar: C:\Windows\Logs\CBS\CBS.log" -f $s.Kod) $(if ($s.Kod -eq 0) { 'LightGreen' } else { 'Gold' })
}

function Onar-PerfSayaclari {
    Yaz-Log '> Performans sayaçları yeniden oluşturuluyor...' 'DeepSkyBlue'
    $a = Calistir-Komut 'lodctr.exe' '/r'
    $b = Calistir-Komut 'lodctr.exe' '/r'
    Yaz-KomutOzeti $b.Cikti 1
    $c = Calistir-Komut 'winmgmt.exe' '/resyncperf'
    Yaz-Log ("    lodctr: {0}, winmgmt: {1}" -f $b.Kod, $c.Kod) $(if ($b.Kod -eq 0 -and $c.Kod -eq 0) { 'LightGreen' } else { 'Gold' })
}

function Al-ServisDurumu([string]$Ad) {
    $svc = Get-Service -Name $Ad -ErrorAction SilentlyContinue
    if (-not $svc) { return @{ BaslangicTuru = $null; Calisiyordu = $false } }
    return @{ BaslangicTuru = [string]$svc.StartType; Calisiyordu = ($svc.Status -eq 'Running') }
}

# Devre disi servis gecici olarak elle baslatilabilir yapilir (SCM uzerinden; kayit defterine dogrudan yazilmaz)
function Gecici-SaatStart([string]$Tur) { if ($Tur -eq 'Disabled') { return 'Manual' } else { return $Tur } }

function Geri-ServisDurumu([string]$Ad, [string]$Tur, [bool]$Calisiyordu, [bool]$TurDegisti) {
    if (-not $Calisiyordu) { Stop-Service -Name $Ad -Force -ErrorAction SilentlyContinue }
    if ($TurDegisti) { Set-Service -Name $Ad -StartupType $Tur -ErrorAction SilentlyContinue }
}

# Yeni baslayan servis ilk istekte "zaman verisi yok" diyebilir; bir kez yeniden dener
function Senkronize-Saat {
    $r = Calistir-Komut 'w32tm.exe' '/resync /force'
    if ($r.Kod -ne 0) {
        Start-Sleep -Seconds 3
        $r = Calistir-Komut 'w32tm.exe' '/resync /rediscover'
    }
    return $r
}

function Esitle-Saat {
    Yaz-Log '> Saat eşitleniyor...' 'DeepSkyBlue'
    $d = Al-ServisDurumu 'w32time'
    if (-not $d.BaslangicTuru) { Yaz-Log '    Windows Zaman servisi (w32time) bu bilgisayarda yok.' 'Salmon'; return }
    $gecici = Gecici-SaatStart $d.BaslangicTuru
    $degisti = ($gecici -ne $d.BaslangicTuru)
    try {
        if ($degisti) { Set-Service -Name 'w32time' -StartupType $gecici -ErrorAction Stop }
        Start-Service -Name 'w32time' -ErrorAction Stop
        $r = Senkronize-Saat
        Yaz-KomutOzeti $r.Cikti 2
        Yaz-Log ("    Saat: {0:dd.MM.yyyy HH:mm:ss}" -f (Get-Date)) $(if ($r.Kod -eq 0) { 'LightGreen' } else { 'Gold' })
    } catch {
        Yaz-Log "    Eşitlenemedi: $($_.Exception.Message)" 'Salmon'
    } finally {
        Geri-ServisDurumu 'w32time' $d.BaslangicTuru $d.Calisiyordu $degisti
    }
}

function Temizle-GeciciDosyalar([string[]]$Klasorler = @($env:TEMP, "$env:SystemRoot\Temp", "$env:LOCALAPPDATA\CrashDumps")) {
    [long]$toplam = 0
    foreach ($k in $Klasorler) {
        if (-not $k -or -not (Test-Path -LiteralPath $k)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $k -Recurse -File -Force -ErrorAction SilentlyContinue)) {
            try { $boy = $f.Length; Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $toplam += $boy } catch {}
        }
        # Bosalan alt klasorleri sil (en derinden baslayarak); klasorun kendisi kalir
        foreach ($d in @(Get-ChildItem -LiteralPath $k -Recurse -Directory -Force -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending)) {
            if (-not (Get-ChildItem -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue)) { Remove-Item -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue }
        }
    }
    return $toplam
}

function Temizle-DnsOnbellegi {
    $r = Calistir-Komut 'ipconfig.exe' '/flushdns'
    Yaz-Log ('> DNS önbelleği temizlendi.' + $(if ($r.Kod -ne 0) { " (çıkış kodu $($r.Kod))" } else { '' })) $(if ($r.Kod -eq 0) { 'LightGreen' } else { 'Gold' })
}

# Su anki DNS durumu: GoodbyeDPI yonlendirmesi varsa o sunucu, yoksa aktif kartin ilk IPv4 DNS'i
function Al-DnsDurumu {
    $g = Al-GoodbyeDpi
    $c = if ($g.Calisiyor) { Coz-GoodbyeDpi $g.KomutSatiri } else { @{} }
    # Windows ag ayarlarinda gorunen IPv4 DNS (ilk bagli kart)
    $win = @()
    foreach ($k in @(DNS-Kartlari)) {
        $win = @((Get-DnsClientServerAddress -InterfaceIndex $k.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses)
        if ($win.Count) { $win = @($win); break }
    }
    if ($c.DnsAdres) {
        return @{ Gdpi = $g; Mod = 'gdpi'; MevcutAdres = $c.DnsAdres; MevcutPort = $(if ($c.DnsPort) { $c.DnsPort } else { 53 }); WindowsDns = $win }
    }
    return @{ Gdpi = $g; Mod = $(if ($g.Calisiyor) { 'gdpi-yonlendirmesiz' } else { 'normal' }); MevcutAdres = ($win | Select-Object -First 1); MevcutPort = 53; WindowsDns = $win }
}

# "94.140.14.140" -> "AdGuard filtresiz (94.140.14.140)"; ayni saglayicinin adresleri birlestirilir:
# "1.1.1.1","1.0.0.1" -> "Cloudflare (1.1.1.1, 1.0.0.1)". Bilinmeyen adres oldugu gibi yazilir.
$DnsIkincilAdlar = @{ '1.0.0.1' = 'Cloudflare'; '8.8.4.4' = 'Google'; '149.112.112.112' = 'Quad9'; '94.140.15.15' = 'AdGuard'
                      '94.140.14.141' = 'AdGuard filtresiz'; '208.67.220.220' = 'OpenDNS'; '77.88.8.1' = 'Yandex' }
function Dns-Etiketi([string[]]$Adresler) {
    $gruplar = New-Object System.Collections.ArrayList
    foreach ($ad_ in $Adresler) {
        $a = @($DnsAdaylariGdpi) + @($DnsAdaylariNormal) | Where-Object { $_.Adres -eq $ad_ } | Select-Object -First 1
        $isim = if ($a) { $a.Ad } elseif ($DnsIkincilAdlar.ContainsKey($ad_)) { $DnsIkincilAdlar[$ad_] } else { $null }
        $son = if ($gruplar.Count) { $gruplar[$gruplar.Count - 1] } else { $null }
        if ($isim -and $son -and $son.Isim -eq $isim) { $son.Adresler.Add($ad_) | Out-Null }
        else { $gruplar.Add(@{ Isim = $isim; Adresler = [System.Collections.ArrayList]@($ad_) }) | Out-Null }
    }
    return (($gruplar | ForEach-Object { if ($_.Isim) { "$($_.Isim) ($($_.Adresler -join ', '))" } else { $_.Adresler -join ', ' } }) -join ', ')
}

function Dns-ModMetni($Durum) {
    $adres = if ($Durum.MevcutAdres) { Dns-Etiketi $Durum.MevcutAdres } else { 'bilinmiyor' }
    $win = @($Durum.WindowsDns | Where-Object { $_ })
    $winMetin = if ($win.Count) { Dns-Etiketi $win } else { 'otomatik (modem)' }
    switch ($Durum.Mod) {
        'gdpi' { return "Asıl kullanılan DNS: $($adres), port $($Durum.MevcutPort). GoodbyeDPI bütün DNS sorgularını buraya yönlendiriyor. Windows ağ ayarlarında görünen $winMetin şu an kullanılmıyor; GoodbyeDPI kapanınca devreye girer (araçtaki ""DNS: Cloudflare"" grubu da bu yüzden şu an etkisiz). Ölçüm, GoodbyeDPI'ın yönlendirebileceği sunucularla kendi portlarından yapılır; UDP sorgusunu GoodbyeDPI'ın kendisi yanıtladığı portlar TCP ile ölçülür." }
        'gdpi-yonlendirmesiz' { return "GoodbyeDPI açık ama DNS yönlendirmesi yok. Kullanılan DNS (Windows ağ ayarları): $winMetin. Ölçüm 53. porttan yapılır." }
        default { return "Kullanılan DNS (Windows ağ ayarları): $winMetin. Ölçüm 53. porttan yapılır." }
    }
}

function Kontrol-Hepsi([switch]$DetayGoster) {
    [void](Kontrol-HepsiDurum -DetayGoster:$DetayGoster)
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
    $fareDegisti = $false; $agDegisti = $false
    foreach ($g in $Secilen) {
        Yaz-Log "> $($g.Ad)" 'DeepSkyBlue'
        $sayi = 0
        foreach ($o in $g.Ogeler) {
            try {
                if (Uygula-Oge $o $yedek) {
                    $sayi++
                    if ($o.Tur -eq 'Reg' -and $o.Yol -eq 'HKCU:\Control Panel\Mouse') { $fareDegisti = $true }
                    if ($o.Tur -eq 'AgKarti') { $agDegisti = $true }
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
    if ($agDegisti) { Yeniden-BaslatAg }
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
                    if (Test-Path $yol) {
                        Set-ItemProperty $yol -Name Start -Value $k.Start -Type DWord
                        if ($null -ne $k.DelayedAutostart) { Set-ItemProperty $yol -Name DelayedAutostart -Value $k.DelayedAutostart -Type DWord }
                        if ($k.Calisiyordu -eq $true) { Start-Service -Name $k.Ad -ErrorAction SilentlyContinue }
                    }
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
                'AgRss' {
                    Set-NetAdapterRss -Name $k.Kart -BaseProcessorNumber ([int]$k.Taban) -MaxProcessorNumber ([int]$k.Tavan) -MaxProcessors ([int]$k.Maks) -NumberOfReceiveQueues ([int]$k.Kuyruk) -NoRestart -ErrorAction SilentlyContinue
                    $agYenile = $true
                }
                'UsbAskiya'     { powercfg /setacvalueindex SCHEME_CURRENT $UsbGrup $UsbAyar $k.Deger | Out-Null; powercfg /setactive SCHEME_CURRENT | Out-Null }
                'PcieAspm'      { powercfg /setacvalueindex SCHEME_CURRENT $PcieGrup $PcieAyar $k.Deger | Out-Null; powercfg /setactive SCHEME_CURRENT | Out-Null }
                'GucAyari'      { powercfg /setacvalueindex SCHEME_CURRENT $k.Grup $k.Ayar $k.Deger | Out-Null; powercfg /setactive SCHEME_CURRENT | Out-Null }
                'GizliGucAyari' {
                    if ($k.Vardi) {
                        powercfg /setacvalueindex $k.Plan $k.Grup $k.Ayar ([int]$k.Deger) | Out-Null
                    } else {
                        $gyol = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\$($k.Plan)\$($k.Grup)\$($k.Ayar)"
                        if (Test-Path -LiteralPath $gyol) { Remove-Item -LiteralPath $gyol -Recurse -Force -ErrorAction SilentlyContinue }
                    }
                    powercfg /setactive SCHEME_CURRENT | Out-Null
                }
                'SurecCfg' {
                    if (Get-Command Set-ProcessMitigation -ErrorAction SilentlyContinue) {
                        if ($k.Once -eq 'ON') { Set-ProcessMitigation -Name $k.Ad -Enable CFG -ErrorAction SilentlyContinue }
                        else { Set-ProcessMitigation -Name $k.Ad -Reset -ErrorAction SilentlyContinue }
                    }
                }
                'QosIlke' {
                    if (Get-Command Remove-NetQosPolicy -ErrorAction SilentlyContinue) {
                        Remove-NetQosPolicy -Name $k.Ad -Confirm:$false -ErrorAction SilentlyContinue
                        if ($k.Vardi) {
                            New-NetQosPolicy -Name $k.Ad -AppPathNameMatchCondition $k.Uygulama -IPProtocolMatchCondition $k.Protokol -DSCPAction ([int]$k.Dscp) -NetworkProfile All -ErrorAction SilentlyContinue | Out-Null
                        }
                    }
                }
                'CihazGuc' {
                    if ($cihazHaritasi -and $cihazHaritasi.ContainsKey($k.Ornek)) {
                        $cihazHaritasi[$k.Ornek] | Set-CimInstance -Property @{ Enable = $true } -ErrorAction SilentlyContinue
                    }
                }
                'Bcd' {
                    if ($BcdAdlari -ccontains $k.Ad) {
                        $r = Calistir-Komut 'bcdedit.exe' "/set {current} $($k.Ad) yes"
                        if ($r.Kod -ne 0) { Yaz-Log "    $($k.Ad) geri yazılamadı: $($r.Cikti.Trim())" 'Salmon' }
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
                'GdpiCmd' {
                    if (Test-Path -LiteralPath $k.Kopya) {
                        Copy-Item -LiteralPath $k.Kopya -Destination $k.Yol -Force
                        Yaz-Log "    $(Split-Path $k.Yol -Leaf) eski haline döndü." 'Gray'
                        if (Get-Process goodbyedpi -ErrorAction SilentlyContinue) {
                            if (Yeniden-BaslatGdpi $k.Yol) { Yaz-Log '    GoodbyeDPI eski DNS ile yeniden başlatıldı.' 'Gray' }
                            else { Yaz-Log "    GoodbyeDPI yeniden başlatılamadı; $(Split-Path $k.Yol -Leaf) dosyasını elle çalıştır." 'Salmon' }
                        }
                    } else { Yaz-Log "    Yedek kopyası bulunamadı: $($k.Kopya)" 'Salmon' }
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
#  Arayuz (WPF): kenar menu + kartlar + ayrinti paneli
# ---------------------------------------------------------------------
try {
    # DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 (-4); eski Windows'ta SetProcessDPIAware fallback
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

# Arkadaki PowerShell konsolunu gizle
if (-not $ArayuzTesti) { [void][OyunAyarlari.Win32]::ShowWindow([OyunAyarlari.Win32]::GetConsoleWindow(), 0) }

$ScriptYolu = $MyInvocation.MyCommand.Path

[xml]$PencereXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Oyun ve Gizlilik Ayarları" Width="1180" Height="760" MinWidth="880" MinHeight="560"
        WindowStartupLocation="CenterScreen" Background="#16181D" Foreground="#E6E8EB"
        FontFamily="Segoe UI" FontSize="13" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <Style x:Key="Dugme" TargetType="Button">
      <Setter Property="Background" Value="#262B34"/>
      <Setter Property="Foreground" Value="#E6E8EB"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Kutu" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Kutu" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Kutu" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Kutu" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BirincilDugme" TargetType="Button" BasedOn="{StaticResource Dugme}">
      <Setter Property="Background" Value="#2F7D4F"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0"/>
    </Style>
    <Style x:Key="Anahtar" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="VerticalAlignment" Value="Top"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="Yol" Width="38" Height="20" CornerRadius="10" Background="#3A404B">
              <Ellipse x:Name="Top" Width="14" Height="14" Fill="#C9CED6" HorizontalAlignment="Left" Margin="3,0,0,0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Yol" Property="Background" Value="#3B82F6"/>
                <Setter TargetName="Top" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="Top" Property="Margin" Value="0,0,3,0"/>
                <Setter TargetName="Top" Property="Fill" Value="#FFFFFF"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Yol" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="MenuOgesi" TargetType="ListBoxItem">
      <Setter Property="Foreground" Value="#B8BEC8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="Kutu" Background="Transparent" CornerRadius="6" Padding="12,9" Margin="0,1">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Kutu" Property="Background" Value="#1F232B"/></Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="Kutu" Property="Background" Value="#262C38"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BolumBasligi" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#6B7380"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="12,0,0,8"/>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/>
      <Setter Property="MinWidth" Value="8"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb"><Border Background="#3A404B" CornerRadius="4" Margin="1,2"/></ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid Background="#16181D">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- Ust serit -->
    <Border Grid.Row="0" Background="#1B1E24" BorderBrush="#262A32" BorderThickness="0,0,0,1" Padding="22,14">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="Oyun ve Gizlilik Ayarları" FontSize="18" FontWeight="SemiBold"/>
          <TextBlock x:Name="AltBaslik" Foreground="#8B93A1" FontSize="12" Margin="0,2,0,0"/>
        </StackPanel>
        <TextBlock x:Name="OzetMetni" Grid.Column="1" VerticalAlignment="Center" FontSize="14" Margin="0,0,18,0" Text="Durum kontrol ediliyor…"/>
        <Button x:Name="BtnKontrol" Grid.Column="2" Style="{StaticResource Dugme}" Margin="0" Content="Kontrol et"/>
      </Grid>
    </Border>

    <!-- Orta: menu, kartlar, ayrinti -->
    <Grid Grid.Row="1">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="190"/>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="320"/>
      </Grid.ColumnDefinitions>

      <Border Grid.Column="0" Background="#1B1E24" BorderBrush="#262A32" BorderThickness="0,0,1,0" Padding="10,16">
        <DockPanel>
          <ListBox x:Name="ProfilGirisi" DockPanel.Dock="Top" Background="Transparent" BorderThickness="0"
                   ItemContainerStyle="{StaticResource MenuOgesi}" Margin="0,0,0,14"
                   ScrollViewer.HorizontalScrollBarVisibility="Disabled">
            <ListBoxItem>
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="★" Foreground="#FBBF24" Margin="0,0,8,0"/>
                <TextBlock Text="Benim ayarlarım"/>
              </StackPanel>
            </ListBoxItem>
            <ListBoxItem x:Name="AraclarGirisi">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="⚙" Foreground="#9DB0D0" Margin="0,0,8,0"/>
                <TextBlock Text="Araçlar"/>
              </StackPanel>
            </ListBoxItem>
          </ListBox>
          <TextBlock DockPanel.Dock="Top" Style="{StaticResource BolumBasligi}" Text="KATEGORİLER"/>
          <ListBox x:Name="KategoriListesi" Background="Transparent" BorderThickness="0"
                   ItemContainerStyle="{StaticResource MenuOgesi}"
                   ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
        </DockPanel>
      </Border>

      <ScrollViewer x:Name="KartKaydirici" Grid.Column="1" HorizontalScrollBarVisibility="Disabled"
                    VerticalScrollBarVisibility="Auto" Padding="18,16,6,4">
        <WrapPanel x:Name="KartKabi"/>
      </ScrollViewer>

      <ScrollViewer x:Name="ProfilSayfasi" Grid.Column="1" Grid.ColumnSpan="2" Visibility="Collapsed"
                    VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="36,28,24,20">
        <StackPanel MaxWidth="760" HorizontalAlignment="Left">
          <TextBlock Text="Benim ayarlarım" FontSize="24" FontWeight="SemiBold"/>
          <TextBlock Foreground="#A8AFBA" TextWrapping="Wrap" Margin="0,6,0,20" LineHeight="19"
                     Text="Kendi bilgisayarında uygulanmış her ayar tek tek bu profile kaydedilir. Başka bir bilgisayarda tek tuşla yalnız bunlar uygulanır; profilde olmayan ayarlara (ör. bilerek kapalı tuttukların) dokunulmaz. Uygulamadan önce yedek alınır, Geri al ile dönülebilir."/>
          <Border Background="#21252D" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="10" Padding="22,18">
            <StackPanel>
              <TextBlock x:Name="ProfilBilgi" FontSize="15" FontWeight="SemiBold"/>
              <TextBlock x:Name="ProfilDurum" Foreground="#8B93A1" Margin="0,4,0,0"/>
              <TextBlock x:Name="ProfilEksikler" Foreground="#FBBF24" FontSize="12.5" LineHeight="19" TextWrapping="Wrap" Margin="0,8,0,0" Visibility="Collapsed"/>
              <WrapPanel Margin="0,16,0,0">
                <Button x:Name="BtnProfilUygula" Style="{StaticResource BirincilDugme}" Padding="22,11" FontSize="14" Margin="0,0,10,6" Content="Benim ayarlarımı uygula"/>
                <Button x:Name="BtnProfilYenile" Style="{StaticResource Dugme}" Padding="16,11" Margin="0,0,0,6" Content="Bu bilgisayardan profili yenile"/>
              </WrapPanel>
            </StackPanel>
          </Border>
          <TextBlock Style="{StaticResource BolumBasligi}" Margin="0,24,0,8" Text="PROFİLDEKİ AYARLAR"/>
          <TextBlock x:Name="ProfilGrupOzeti" Foreground="#C9CED6" LineHeight="22" TextWrapping="Wrap"/>
        </StackPanel>
      </ScrollViewer>

      <ScrollViewer x:Name="AraclarSayfasi" Grid.Column="1" Grid.ColumnSpan="2" Visibility="Collapsed"
                    VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="36,28,24,20">
        <StackPanel MaxWidth="820" HorizontalAlignment="Left">
          <TextBlock Text="Araçlar" FontSize="24" FontWeight="SemiBold"/>
          <TextBlock Foreground="#A8AFBA" TextWrapping="Wrap" Margin="0,6,0,20" LineHeight="19"
                     Text="Ayar değiştirmeyen DNS hız testi ve tek tuşla bakım işlemleri. Her işlemin ayrıntısı alttaki Kayıt bölümüne yazılır."/>
          <Border Background="#21252D" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="10" Padding="22,18">
            <StackPanel>
              <DockPanel>
                <Button x:Name="BtnDnsOlc" DockPanel.Dock="Right" Style="{StaticResource BirincilDugme}" Padding="20,9" VerticalAlignment="Top" Content="Ölç"/>
                <StackPanel Margin="0,0,16,0">
                  <TextBlock Text="DNS hız testi" FontSize="15" FontWeight="SemiBold"/>
                  <TextBlock x:Name="DnsModMetni" Foreground="#8B93A1" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="18"/>
                </StackPanel>
              </DockPanel>
              <StackPanel x:Name="DnsSonucListesi" Margin="0,14,0,0"/>
              <TextBlock x:Name="DnsOneriMetni" TextWrapping="Wrap" Margin="0,12,0,0" Foreground="#C9CED6" LineHeight="19"/>
              <DockPanel Margin="0,10,0,0">
                <Button x:Name="BtnDnsUygula" DockPanel.Dock="Right" Style="{StaticResource BirincilDugme}" Margin="8,0,0,0" VerticalAlignment="Top" Visibility="Collapsed" Content="Uygula"/>
                <Button x:Name="BtnDnsKopyala" DockPanel.Dock="Right" Style="{StaticResource Dugme}" Margin="8,0,0,0" VerticalAlignment="Top" Visibility="Collapsed" Content="Kopyala"/>
                <TextBox x:Name="DnsOneriKomutu" IsReadOnly="True" Background="#0D0F12" Foreground="Gainsboro" BorderThickness="0"
                         FontFamily="Consolas" FontSize="12" Padding="8,6" TextWrapping="Wrap" Visibility="Collapsed"/>
              </DockPanel>
            </StackPanel>
          </Border>
          <TextBlock Style="{StaticResource BolumBasligi}" Margin="0,24,0,8" Text="BAKIM"/>
          <UniformGrid Columns="2">
            <Border Background="#21252D" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="10" Padding="18,14" Margin="0,0,12,12">
              <DockPanel>
                <Button x:Name="BtnOnarSistem" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,10,0,0" Content="Sistem dosyalarını onar"/>
                <StackPanel>
                  <TextBlock Text="Sistem dosyası onarımı" FontWeight="SemiBold"/>
                  <TextBlock Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="DISM bileşen deposunu, ardından SFC sistem dosyalarını denetleyip onarır. 10-30 dakika sürer."/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Background="#21252D" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="10" Padding="18,14" Margin="0,0,12,12">
              <DockPanel>
                <Button x:Name="BtnOnarPerf" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,10,0,0" Content="Performans sayacı ve WMI onarımı"/>
                <StackPanel>
                  <TextBlock Text="Performans sayaçları ve WMI" FontWeight="SemiBold"/>
                  <TextBlock Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Görev Yöneticisi'nde boş görünen CPU / disk grafikleri ve izleme araçlarının hataları için sayaçları yeniden oluşturur."/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Background="#21252D" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="10" Padding="18,14" Margin="0,0,12,12">
              <DockPanel>
                <Button x:Name="BtnSaat" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,10,0,0" Content="Saati eşitle"/>
                <StackPanel>
                  <TextBlock Text="Saat eşitleme" FontWeight="SemiBold"/>
                  <TextBlock Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Zaman servisini geçici olarak başlatıp saati eşitler, sonra servisi eski haline bırakır. Zaman sunucusu ayarı değişmez."/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Background="#21252D" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="10" Padding="18,14" Margin="0,0,12,12">
              <DockPanel>
                <Button x:Name="BtnTemizleGecici" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,10,0,0" Content="Geçici dosyaları temizle"/>
                <StackPanel>
                  <TextBlock Text="Geçici dosya temizliği" FontWeight="SemiBold"/>
                  <TextBlock Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Temp, Windows\Temp ve çökme dökümleri silinir; kullanımdaki dosyalar atlanır. Geri alınamaz."/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Background="#21252D" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="10" Padding="18,14" Margin="0,0,12,12">
              <DockPanel>
                <Button x:Name="BtnDnsOnbellek" DockPanel.Dock="Bottom" Style="{StaticResource Dugme}" HorizontalAlignment="Left" Margin="0,10,0,0" Content="DNS önbelleğini temizle"/>
                <StackPanel>
                  <TextBlock Text="DNS önbelleği" FontWeight="SemiBold"/>
                  <TextBlock Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Bir site eski adrese gidiyor ya da açılmıyorsa Windows'un DNS önbelleğini temizler."/>
                </StackPanel>
              </DockPanel>
            </Border>
          </UniformGrid>
        </StackPanel>
      </ScrollViewer>

      <Border x:Name="AyrintiPaneli" Grid.Column="2" Background="#1B1E24" BorderBrush="#262A32" BorderThickness="1,0,0,0" Padding="20,16">
        <DockPanel>
          <StackPanel DockPanel.Dock="Top">
            <TextBlock x:Name="AyrintiBaslik" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap" Text="Bir kart seç"/>
            <TextBlock x:Name="AyrintiAciklama" Foreground="#A8AFBA" FontSize="12.5" TextWrapping="Wrap" Margin="0,8,0,14" LineHeight="18"
                       Text="Bir karta tıklayınca grubun ne yaptığı ve içindeki ayarların durumu burada görünür."/>
            <TextBlock Style="{StaticResource BolumBasligi}" Margin="0,0,0,8" Text="AYARLAR"/>
          </StackPanel>
          <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel x:Name="AyrintiOgeler"/>
          </ScrollViewer>
        </DockPanel>
      </Border>
    </Grid>

    <!-- Alt arac cubugu -->
    <Border Grid.Row="2" Background="#1B1E24" BorderBrush="#262A32" BorderThickness="0,1,0,0" Padding="22,12">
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
          <CheckBox x:Name="ChkGeriYukleme" IsChecked="True" VerticalAlignment="Center" Foreground="#B8BEC8" Margin="0,0,18,0"
                    Content="Önce geri yükleme noktası oluştur"/>
          <Button x:Name="BtnGeriAl" Style="{StaticResource Dugme}" Content="Geri al"/>
          <Button x:Name="BtnUygula" Style="{StaticResource BirincilDugme}" Content="Seçilenleri uygula"/>
        </StackPanel>
      </Grid>
    </Border>

    <!-- Kayit ve ilerleme -->
    <Grid Grid.Row="3" Background="#121418">
      <Expander x:Name="LogAlani" Header="Kayıt" IsExpanded="False" Foreground="#B8BEC8" Margin="22,6,22,6">
        <RichTextBox x:Name="LogKutusu" Height="170" IsReadOnly="True" Background="#0D0F12" Foreground="Gainsboro"
                     BorderThickness="0" FontFamily="Consolas" FontSize="12" Margin="0,6,0,2" Padding="6"
                     VerticalScrollBarVisibility="Auto"/>
      </Expander>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,9,22,0">
        <TextBlock x:Name="DurumMetni" Foreground="#8B93A1" FontSize="12" Margin="0,0,10,0" Text="Hazır."/>
        <ProgressBar x:Name="Ilerleme" Width="160" Height="4" IsIndeterminate="True" Visibility="Collapsed"
                     Foreground="#3B82F6" Background="#262B34" BorderThickness="0" VerticalAlignment="Center"/>
      </StackPanel>
    </Grid>
  </Grid>
</Window>
'@

$pencere = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $PencereXaml))
$pencere.Title = "Oyun ve Gizlilik Ayarları  v$($script:Surum)"
foreach ($ad in 'AltBaslik','OzetMetni','BtnKontrol','KategoriListesi','KartKaydirici','KartKabi','AyrintiBaslik','AyrintiAciklama',
                'AyrintiOgeler','BtnVarsayilan','BtnTumu','BtnTemizle','ChkGeriYukleme','BtnGeriAl','BtnUygula',
                'LogAlani','LogKutusu','DurumMetni','Ilerleme','ProfilGirisi','ProfilSayfasi','ProfilBilgi','ProfilDurum',
                'ProfilGrupOzeti','ProfilEksikler','BtnProfilUygula','BtnProfilYenile','SecimDugmeleri','AyrintiPaneli',
                'AraclarGirisi','AraclarSayfasi','DnsModMetni','DnsSonucListesi','DnsOneriMetni','DnsOneriKomutu','BtnDnsOlc',
                'BtnDnsKopyala','BtnDnsUygula','BtnOnarSistem','BtnOnarPerf','BtnSaat','BtnTemizleGecici','BtnDnsOnbellek') {
    Set-Variable -Name $ad -Value $pencere.FindName($ad)
}
$AltBaslik.Text = "Sürüm $($script:Surum) · her uygulamadan önce mevcut değerler Yedekler klasörüne kaydedilir"

# ---------------------------------------------------------------------
#  Durum, cizim ve log
# ---------------------------------------------------------------------
$script:Firca = New-Object Windows.Media.BrushConverter
$script:Secili = @{}
foreach ($g in $Gruplar) { $script:Secili[$g.Id] = [bool]$g.Varsayilan }
$script:SonDurum = @{}
$script:SeciliKart = $null
$script:Kilitli = $false
$script:GrupHaritasi = @{}
foreach ($g in $Gruplar) { $script:GrupHaritasi[$g.Id] = $g }

$Renkler = @{ Yesil = '#4ADE80'; Sari = '#FBBF24'; Gri = '#8B93A1'; Vurgu = '#3B82F6'; Kart = '#21252D'; KartKenar = '#2C313A' }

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
    if ($ilk.Length -gt 70) { $ilk = $ilk.Substring(0, 69).TrimEnd() + '…' }
    return $ilk
}

function Kart-DurumBilgisi([string]$Id) {
    $d = $script:SonDurum[$Id]
    if ($null -eq $d)          { return @{ Metin = 'Kontrol edilmedi';     Renk = $Renkler.Gri } }
    if ($d.Toplam -eq 0)       { return @{ Metin = 'bu bilgisayarda yok';  Renk = $Renkler.Gri } }
    if ($d.Tamam -eq $d.Toplam){ return @{ Metin = "$($d.Tamam)/$($d.Toplam) uygulanmış"; Renk = $Renkler.Yesil } }
    return @{ Metin = "$($d.Tamam)/$($d.Toplam) uygulanmış"; Renk = $Renkler.Sari }
}

$RozetRenkleri = @{
    'riskli'     = @{ Yazi = '#F87171'; Zemin = '#3A1F24' }
    'ölçülmemiş' = @{ Yazi = '#FBBF24'; Zemin = '#3A3220' }
    'tercih'     = @{ Yazi = '#9DB0D0'; Zemin = '#262C38' }
}

function Yeni-Kart($Grup) {
    $db = Kart-DurumBilgisi $Grup.Id
    $rozet = Al-Rozet $Grup.Id
    $rozetXaml = ''
    if ($rozet) {
        $rr = $RozetRenkleri[$rozet]
        $rozetXaml = "<Border Background='$($rr.Zemin)' CornerRadius='4' Padding='6,1' Margin='10,0,0,0' VerticalAlignment='Center'><TextBlock Text='$(Kac $rozet)' Foreground='$($rr.Yazi)' FontSize='11'/></Border>"
    }
    $kenar = if ($script:SeciliKart -eq $Grup.Id) { $Renkler.Vurgu } else { $Renkler.KartKenar }
    $xaml = @"
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="290" Margin="0,0,12,12" Padding="16,14"
        CornerRadius="10" Background="$($Renkler.Kart)" BorderBrush="$kenar" BorderThickness="1" Cursor="Hand">
  <Grid>
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <TextBlock Text="$(Kac $Grup.Ad)" FontSize="14" FontWeight="SemiBold" Foreground="#E6E8EB" TextWrapping="Wrap" Margin="0,0,10,0"/>
    <CheckBox Name="KartAnahtar" Grid.Column="1"/>
    <TextBlock Grid.Row="1" Grid.ColumnSpan="2" Text="$(Kac (Kisa-Ozet $Grup.Aciklama))" Foreground="#8B93A1" FontSize="12"
               TextTrimming="CharacterEllipsis" Margin="0,6,0,10"/>
    <StackPanel Grid.Row="2" Grid.ColumnSpan="2" Orientation="Horizontal">
      <Ellipse Width="8" Height="8" Fill="$($db.Renk)" VerticalAlignment="Center" Margin="0,0,7,0"/>
      <TextBlock Name="KartDurum" Text="$(Kac $db.Metin)" Foreground="$($db.Renk)" FontSize="12" VerticalAlignment="Center"/>
      $rozetXaml
    </StackPanel>
  </Grid>
</Border>
"@
    $kart = [Windows.Markup.XamlReader]::Parse($xaml)
    $kart.Tag = $Grup.Id
    $anahtar = $kart.FindName('KartAnahtar')
    $anahtar.Style = $pencere.Resources['Anahtar']
    $anahtar.Tag = $Grup.Id
    $anahtar.IsChecked = [bool]$script:Secili[$Grup.Id]
    $anahtar.IsEnabled = -not $script:Kilitli
    $anahtar.ToolTip = 'Uygulanacaklara ekle / çıkar'
    $anahtar.Add_Click({ $script:Secili[$this.Tag] = [bool]$this.IsChecked })
    $kart.Add_MouseLeftButtonUp({ Goster-Ayrinti $this.Tag })
    return $kart
}

function Ciz-Kartlar([string]$KategoriAdi) {
    $KartKabi.Children.Clear()
    $idler = if ($KategoriAdi -eq 'Tümü' -or -not $KategoriAdi) { @($Kategoriler | ForEach-Object { $_.Idler }) }
             else { @(($Kategoriler | Where-Object { $_.Ad -eq $KategoriAdi }).Idler) }
    foreach ($id in $idler) {
        if ($script:GrupHaritasi.ContainsKey($id)) { [void]$KartKabi.Children.Add((Yeni-Kart $script:GrupHaritasi[$id])) }
    }
}

function Goster-Ayrinti([string]$Id) {
    $g = $script:GrupHaritasi[$Id]
    if (-not $g) { return }
    $script:SeciliKart = $Id
    foreach ($c in $KartKabi.Children) {
        $c.BorderBrush = $script:Firca.ConvertFromString($(if ($c.Tag -eq $Id) { $Renkler.Vurgu } else { $Renkler.KartKenar }))
    }
    $AyrintiBaslik.Text = $g.Ad
    $ek = if ($g.Varsayilan) { 'Varsayılan olarak seçili.' } else { 'İsteğe bağlı: varsayılan olarak seçili değil.' }
    $AyrintiAciklama.Text = "$($g.Aciklama)`n`n$ek"
    $AyrintiOgeler.Children.Clear()
    $d = $script:SonDurum[$Id]
    if ($null -eq $d -or $d.Toplam -eq 0) {
        $t = New-Object Windows.Controls.TextBlock
        $t.Text = if ($null -eq $d) { 'Kontrol edilmedi' } else { 'Bu bilgisayarda uygulanacak bir ayar yok.' }
        $t.Foreground = $script:Firca.ConvertFromString($Renkler.Gri)
        [void]$AyrintiOgeler.Children.Add($t)
        return
    }
    foreach ($o in $d.Ogeler) {
        $t = New-Object Windows.Controls.TextBlock
        $t.Text = $(if ($o.Durum) { '✓  ' } else { '○  ' }) + $o.Etiket
        $t.TextWrapping = 'Wrap'; $t.FontSize = 12.5; $t.Margin = New-Object Windows.Thickness(0, 2, 0, 2)
        $t.Foreground = $script:Firca.ConvertFromString($(if ($o.Durum) { '#C9F7D9' } else { $Renkler.Sari }))
        [void]$AyrintiOgeler.Children.Add($t)
    }
}

function Guncelle-Ozet {
    $gecerli = @($script:SonDurum.Values | Where-Object { $_.Toplam -gt 0 })
    if ($script:SonDurum.Count -eq 0) { $OzetMetni.Text = 'Durum kontrol ediliyor…'; return }
    $tamam = ($gecerli | Measure-Object Tamam -Sum).Sum
    $toplam = ($gecerli | Measure-Object Toplam -Sum).Sum
    if (-not $toplam) { $OzetMetni.Text = 'Uygulanacak ayar yok'; return }
    $yuzde = [int][Math]::Round(100.0 * $tamam / $toplam)
    $OzetMetni.Text = "%$yuzde uygulanmış · $($toplam - $tamam) eksik"
}

$KategoriListesi.SelectedIndex = 0
Ciz-Kartlar 'Tümü'

# ---------------------------------------------------------------------
#  Arka plan calistirici (UI is parcacigini kilitlemeden calisir)
# ---------------------------------------------------------------------
$script:AktifIslem = $null
$script:Kilitli = $false
$script:Zamanlayici = New-Object Windows.Threading.DispatcherTimer
$script:Zamanlayici.Interval = [TimeSpan]::FromMilliseconds(50)

function Kilitle([bool]$k, [string]$Durum = 'Hazır.') {
    $script:Kilitli = $k
    foreach ($b in $BtnUygula, $BtnKontrol, $BtnGeriAl, $BtnVarsayilan, $BtnTumu, $BtnTemizle, $ChkGeriYukleme, $BtnProfilUygula, $BtnProfilYenile, $BtnDnsOlc, $BtnDnsUygula, $BtnOnarSistem, $BtnOnarPerf, $BtnSaat, $BtnTemizleGecici, $BtnDnsOnbellek) { $b.IsEnabled = -not $k }
    foreach ($c in $KartKabi.Children) { $c.FindName('KartAnahtar').IsEnabled = -not $k }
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

# $Kod arka planda calisir; arayuze donecek sonucu $ArkaPlanSonuc degiskenine yazar.
# $Bitince is bitince UI is parcaciginda bu sonucla cagrilir.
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
        # Baslatilamadi: kilidi ac, yoksa pencere kapatilana kadar kullanilamaz kalir
        try { if ($ps) { $ps.Dispose() } } catch {}
        try { if ($rs) { $rs.Dispose() } } catch {}
        $script:AktifIslem = $null
        Kilitle $false 'Hazır.'
        $LogAlani.IsExpanded = $true
        Yaz-Log "İşlem başlatılamadı: $($_.Exception.Message)" 'Salmon'
    }
}

# Kontrol sonucu gelince kartlari, ozeti ve ayrintiyi yenile
$script:DurumuIsle = {
    param($sonuc)
    if (-not $sonuc) { return }
    $script:SonDurum = @{}
    foreach ($d in $sonuc) { $script:SonDurum[$d.Id] = $d }
    Ciz-Kartlar ([string]$KategoriListesi.SelectedItem)
    Guncelle-Ozet
    if ($script:SeciliKart) { Goster-Ayrinti $script:SeciliKart }
    Guncelle-ProfilSayfasi
}

function Baslat-Kontrol([string]$OnKod = '') {
    Calistir-ArkaPlan 'Mevcut durum kontrol ediliyor…' $false @{} "$OnKod`n`$ArkaPlanSonuc = Kontrol-HepsiDurum" $script:DurumuIsle
}

# ---------------------------------------------------------------------
#  Olaylar
# ---------------------------------------------------------------------
$KategoriListesi.Add_SelectionChanged({ if ($KategoriListesi.SelectedItem) { Goster-Kartlar; Ciz-Kartlar ([string]$KategoriListesi.SelectedItem) } })
$ProfilGirisi.Add_SelectionChanged({ switch ($ProfilGirisi.SelectedIndex) { 0 { Goster-ProfilSayfasi } 1 { Goster-AraclarSayfasi } } })

function Ayarla-Secim([scriptblock]$Kural) {
    foreach ($g in $Gruplar) { $script:Secili[$g.Id] = [bool](& $Kural $g) }
    Ciz-Kartlar ([string]$KategoriListesi.SelectedItem)
}
$BtnVarsayilan.Add_Click({ Ayarla-Secim { param($g) $g.Varsayilan } })
$BtnTumu.Add_Click({ Ayarla-Secim { param($g) $true } })
$BtnTemizle.Add_Click({ Ayarla-Secim { param($g) $false } })

$BtnKontrol.Add_Click({ Baslat-Kontrol })

$BtnUygula.Add_Click({
    $secilen = @($Gruplar | Where-Object { $script:Secili[$_.Id] })
    if (-not $secilen) { [void][System.Windows.MessageBox]::Show($pencere, 'Hiçbir grup seçilmedi.', 'Oyun Ayarları'); return }
    $metin = "Şu gruplar uygulanacak:`n`n- " + (($secilen | ForEach-Object { $_.Ad }) -join "`n- ") + "`n`nDevam edilsin mi?"
    if ([System.Windows.MessageBox]::Show($pencere, $metin, 'Oyun Ayarları', 'YesNo', 'Question') -ne 'Yes') { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Seçilen ayarlar uygulanıyor…' $true @{ SecilenIdler = @($secilen | ForEach-Object { $_.Id }); Grn = [bool]$ChkGeriYukleme.IsChecked } @'
$sec = @($Gruplar | Where-Object { $_.Id -in $SecilenIdler })
Uygula-Gruplar $sec $Grn
$ArkaPlanSonuc = Kontrol-HepsiDurum
'@ $script:DurumuIsle
})

$BtnGeriAl.Add_Click({
    $ac = New-Object Microsoft.Win32.OpenFileDialog
    $ac.Title = 'Geri alınacak yedeği seç'; $ac.Filter = 'Yedek (*.json)|*.json'
    $ac.InitialDirectory = $(if (Test-Path $YedekKlasoru) { $YedekKlasoru } else { $Kok })
    if (-not $ac.ShowDialog($pencere)) { return }
    $metin = "Bu yedekteki tüm değerler eski haline döndürülecek:`n$($ac.FileName)`n`nDevam edilsin mi?"
    if ([System.Windows.MessageBox]::Show($pencere, $metin, 'Oyun Ayarları', 'YesNo', 'Warning') -ne 'Yes') { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Yedekten geri alınıyor…' $true @{ YedekDosyasi = $ac.FileName } @'
GeriAl-Yedek $YedekDosyasi
$ArkaPlanSonuc = Kontrol-HepsiDurum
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
    $KartKaydirici.Visibility = 'Collapsed'; $AyrintiPaneli.Visibility = 'Collapsed'
    $SecimDugmeleri.Visibility = 'Collapsed'; $BtnUygula.Visibility = 'Collapsed'
    $AraclarSayfasi.Visibility = 'Collapsed'
    $ProfilSayfasi.Visibility = 'Visible'
    Guncelle-ProfilSayfasi
}

function Goster-Kartlar {
    if ($ProfilGirisi.SelectedIndex -ne -1) { $ProfilGirisi.SelectedIndex = -1 }
    if ($KategoriListesi.SelectedIndex -lt 0) { $KategoriListesi.SelectedIndex = 0 }
    $ProfilSayfasi.Visibility = 'Collapsed'; $AraclarSayfasi.Visibility = 'Collapsed'
    $KartKaydirici.Visibility = 'Visible'; $AyrintiPaneli.Visibility = 'Visible'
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
    # Grup ozeti: arac sirasina gore "Grup adi  N"
    $sayilar = @{}
    foreach ($e in $ogeler) { $sayilar[$e.Grup] = 1 + [int]$sayilar[$e.Grup] }
    $satirlar = foreach ($g in $Gruplar) { if ($sayilar[$g.Id]) { "$($g.Ad)  ·  $($sayilar[$g.Id])" } }
    $ProfilGrupOzeti.Text = if ($satirlar) { $satirlar -join "`n" } else { 'Profilde ayar yok.' }
    # Bu bilgisayardaki durum: son kontrolden (madde anahtarlariyla) hesaplanir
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
    $grupSayisi = @($p.Ogeler | ForEach-Object { $_.Grup } | Select-Object -Unique).Count
    $metin = "Profildeki $adet ayar ($grupSayisi grup) bu bilgisayara uygulanacak.`nProfilde olmayan ayarlara dokunulmaz; önce yedek alınır.`n`nDevam edilsin mi?"
    if ([System.Windows.MessageBox]::Show($pencere, $metin, 'Benim ayarlarım', 'YesNo', 'Question') -ne 'Yes') { return }
    $LogAlani.IsExpanded = $true
    Calistir-ArkaPlan 'Benim ayarlarım uygulanıyor…' $true @{ ProfilYolu = $ProfilDosyasi; Grn = [bool]$ChkGeriYukleme.IsChecked } @'
$pr = Oku-Profil $ProfilYolu
$r = Profil-Gruplari $pr
if ($r.Atlanan -gt 0) {
    Yaz-Log "Profildeki $($r.Atlanan) ayar bu sürümde bulunamadı, atlandı:" 'Gold'
    foreach ($a in $r.AtlananAdlar) { Yaz-Log "    $a" 'Gray' }
}
Uygula-Gruplar $r.Gruplar $Grn
$ArkaPlanSonuc = Kontrol-HepsiDurum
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
#  Araclar sayfasi
# ---------------------------------------------------------------------
function Goster-AraclarSayfasi {
    if ($ProfilGirisi.SelectedIndex -ne 1) { $ProfilGirisi.SelectedIndex = 1 }
    if ($KategoriListesi.SelectedIndex -ne -1) { $KategoriListesi.SelectedIndex = -1 }
    $KartKaydirici.Visibility = 'Collapsed'; $AyrintiPaneli.Visibility = 'Collapsed'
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

function Yeni-Metin([string]$Metin, [string]$Renk = '#E6E8EB', [double]$Boyut = 13, [string]$Kalin = 'Normal') {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Metin; $t.FontSize = $Boyut; $t.FontWeight = $Kalin; $t.VerticalAlignment = 'Center'
    $t.Foreground = $script:Firca.ConvertFromString($Renk)
    return $t
}

function Ciz-DnsSonuclari($Sonuclar, [string]$Mevcut) {
    $DnsSonucListesi.Children.Clear()
    $enHizli = Sec-EnHizli $Sonuclar
    foreach ($s in @($Sonuclar)) {
        $satir = New-Object Windows.Controls.Border
        $satir.Padding = New-Object Windows.Thickness(10, 7, 10, 7); $satir.CornerRadius = New-Object Windows.CornerRadius(6)
        $satir.Margin = New-Object Windows.Thickness(0, 0, 0, 4)
        $satir.Background = $script:Firca.ConvertFromString($(if ($enHizli -and $s.Adres -eq $enHizli.Adres -and $s.Port -eq $enHizli.Port) { '#1E3A2B' } else { '#1B1E24' }))
        $g = New-Object Windows.Controls.Grid
        foreach ($w in '*', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = (New-Object Windows.GridLengthConverter).ConvertFromString($w); $g.ColumnDefinitions.Add($cd) }
        $sol = New-Object Windows.Controls.StackPanel; $sol.Orientation = 'Horizontal'
        [void]$sol.Children.Add((Yeni-Metin $s.Ad '#E6E8EB' 13 'SemiBold'))
        [void]$sol.Children.Add((Yeni-Metin ("   {0}:{1}{2}" -f $s.Adres, $s.Port, $(if ($s.Yontem -eq 'TCP') { ' (TCP)' } else { '' })) '#6B7380' 12))
        if ($s.Adres -eq $Mevcut) { [void]$sol.Children.Add((Yeni-Metin '   · şu an kullanılan' '#FBBF24' 12)) }
        if ($s.Not) { [void]$sol.Children.Add((Yeni-Metin "   · $($s.Not)" '#9DB0D0' 12)) }
        $ms = if ($null -eq $s.Ms) { Yeni-Metin 'yanıt yok' '#F87171' 13 } else { Yeni-Metin "$($s.Ms) ms" $(if ($s.Ms -le 20) { '#4ADE80' } elseif ($s.Ms -le 60) { '#FBBF24' } else { '#F87171' }) 13 'SemiBold' }
        [Windows.Controls.Grid]::SetColumn($ms, 1)
        [void]$g.Children.Add($sol); [void]$g.Children.Add($ms)
        $satir.Child = $g
        [void]$DnsSonucListesi.Children.Add($satir)
    }
}

function Onayla([string]$Metin, [string]$Baslik = 'Araçlar') {
    return ([System.Windows.MessageBox]::Show($pencere, $Metin, $Baslik, 'YesNo', 'Question') -eq 'Yes')
}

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

# Pencereyi kullanilabilir ekran alanina sigdir ve ortala (kucuk/olcekli laptop ekranlari)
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

} # if (-not $SadeceFonksiyonlar)
