# =====================================================================
#  src\Motor.ps1 - Cekirdek motor, ozel donanim ogeleri, yedek/geri al ve profil
# =====================================================================

function Test-Yonetici {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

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
$script:IslemciOnbellek = $null
$script:LaptopOnbellek = $null
$script:NvmeOnbellek = $null
$script:TopluUygulama = $false
$script:AgDegistiOzel = $false
$script:SonUygulamaYenidenBaslat = $false

function Sifirla-Onbellek {
    $script:GorevOnbellek = $null
    $script:OzellikOnbellek = $null
    $script:AgOnbellek = $null
    $script:BcdOnbellek = $null
    $script:IslemciOnbellek = $null
    $script:LaptopOnbellek = $null
    $script:NvmeOnbellek = $null
}

function Test-NvmeVar {
    if ($null -eq $script:NvmeOnbellek) {
        $script:NvmeOnbellek = (@(Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.BusType -eq 'NVMe' }).Count -gt 0)
    }
    return [bool]$script:NvmeOnbellek
}

function Test-Win11 { return ([Environment]::OSVersion.Version.Build -ge 22000) }

function Test-Laptop {
    if ($null -eq $script:LaptopOnbellek) {
        $pil = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
        $script:LaptopOnbellek = ($pil.Count -gt 0)
    }
    return [bool]$script:LaptopOnbellek
}

function Al-IslemciTopoloji {
    if ($null -eq $script:IslemciOnbellek) {
        $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        $fiz = if ($cpu -and $cpu.NumberOfCores) { [int]$cpu.NumberOfCores } else { [Environment]::ProcessorCount }
        $man = if ($cpu -and $cpu.NumberOfLogicalProcessors) { [int]$cpu.NumberOfLogicalProcessors } else { [Environment]::ProcessorCount }
        $ad  = if ($cpu -and $cpu.Name) { $cpu.Name.Trim() } else { '' }
        # Intel 12-14. nesil hibrit mimari: 2*P + E = mantiksal, P + E = fiziksel => P = mantiksal - fiziksel
        $hibrit = ($man -gt $fiz -and $man -lt (2 * $fiz))
        $pCekirdek = if ($hibrit) { $man - $fiz } else { $fiz }
        $pIzlek = if ($hibrit) { $pCekirdek * 2 } else { $man }
        $ciftCcdX3d = [bool]($ad -match 'Ryzen\s+9\s+(7900X3D|7950X3D|9900X3D|9950X3D)')
        $script:IslemciOnbellek = [pscustomobject]@{
            Ad = $ad; Fiziksel = $fiz; Mantiksal = $man
            Hibrit = $hibrit; PCekirdek = $pCekirdek; PIzlek = $pIzlek
            CiftCcdX3D = $ciftCcdX3d
        }
    }
    return $script:IslemciOnbellek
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
        try {
            $g | Disable-ScheduledTask -ErrorAction Stop | Out-Null
            $Yedek.Add(@{ Tur = 'Gorev'; Yol = $g.TaskPath; Ad = $g.TaskName }) | Out-Null
            $degisti = $true
        } catch {
            Yaz-Log "    Görev atlandı ($($g.TaskName)): $($_.Exception.Message)" 'Gold'
        }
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

function Oge-Detayi($Oge) {
    if ($Oge.Detay -is [scriptblock]) {
        try { return [string](& $Oge.Detay) } catch { return '' }
    }
    if ($Oge.Tur -eq 'AgKarti') {
        $h = @(AgKarti-Hedefler $Oge)
        if ($h.Count -gt 0) { return (($h | ForEach-Object { "$($_.Simdi) → $($_.Hedef)" } | Select-Object -Unique) -join ', ') }
    }
    return ''
}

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
        'Ozel'    { return (& $Oge.Kontrol) }
        'AgKarti' { return (Kontrol-AgKarti $Oge) }
        'Bcd'     { return (Kontrol-Bcd $Oge) }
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

# Toplu uygulama sirasinda ag karti yeniden baslatmayi yedek sonrasina erteler; tekil cagrida hemen baslatir
function Bildir-AgYenidenBaslat {
    if ($script:TopluUygulama) { $script:AgDegistiOzel = $true }
    else { Yeniden-BaslatAg }
}

# ---------------------------------------------------------------------
#  Ag karti guc tasarrufu, gelismis surucu ayarlari ve acilis zamanlayicisi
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
                    Kart = $a.Name; Ozellik = $p; KapaliDisplay = $kapaliDisplay
                    KapaliReg = $kapaliReg; MevcutReg = $mevcutReg; ZatenKapali = $zatenKapali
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
        $h = @(AgGuc-Hedefler); $pm = @(AgGucYonetimi-Hedefler)
        if (-not $h -and -not $pm) { return $null }
        return (@($h | Where-Object { -not $_.ZatenKapali }).Count -eq 0 -and @($pm | Where-Object { $_.Acik }).Count -eq 0)
    }
    Uygula = {
        param($Yedek)
        $degisti = $false
        foreach ($h in @(AgGuc-Hedefler)) {
            if ($h.ZatenKapali) { continue }
            $Yedek.Add(@{ Tur = 'AgOzellik'; Kart = $h.Kart; Anahtar = $h.Ozellik.RegistryKeyword; Deger = $h.Ozellik.DisplayValue; RegDeger = $h.MevcutReg }) | Out-Null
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
        if ($degisti) { Bildir-AgYenidenBaslat }
        return $degisti
    }
}

function Ak($Ad, $Hedef, $Etiket, [bool]$EnAz = $false) { @{ Tur = 'AgKarti'; Ad = $Ad; Hedef = $Hedef; Etiket = $Etiket; EnAz = $EnAz } }

function Al-AgOzellikleri {
    if ($null -eq $script:AgOnbellek) {
        $script:AgOnbellek = @(foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)) {
            foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue)) { @{ Kart = $a.Name; Ozellik = $p } }
        })
    }
    return $script:AgOnbellek
}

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

function Uygula-AgKarti($Oge, $Yedek) {
    $degisti = $false
    foreach ($h in @(AgKarti-Hedefler $Oge | Where-Object { -not $_.Uygun })) {
        try { Set-NetAdapterAdvancedProperty -Name $h.Kart -RegistryKeyword $h.Ozellik.RegistryKeyword -RegistryValue $h.Hedef -NoRestart -ErrorAction Stop }
        catch { Yaz-Log "    $($h.Kart): $($h.Ozellik.DisplayName) yazılamadı: $($_.Exception.Message)" 'Salmon'; continue }
        $Yedek.Add(@{ Tur = 'AgOzellik'; Kart = $h.Kart; Anahtar = $h.Ozellik.RegistryKeyword; Deger = $h.Ozellik.DisplayValue; RegDeger = $h.Simdi }) | Out-Null
        Yaz-Log "    $($h.Kart): $($h.Ozellik.DisplayName) -> $($h.Hedef)" 'Gray'
        $degisti = $true
    }
    return $degisti
}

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

$BcdAdlari = @('useplatformtick', 'disabledynamictick', 'useplatformclock')
function Bk($Ad, $Etiket) { @{ Tur = 'Bcd'; Ad = $Ad; Etiket = $Etiket } }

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
        $ifler = @(NetBIOS-Arabirimleri); if (-not $ifler) { return $null }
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

# ---------------------------------------------------------------------
#  Guc plani yardimcilari (normal + gizli ayarlar)
# ---------------------------------------------------------------------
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

function Aktif-GucPlaniBilgisi {
    $c = (powercfg /getactivescheme 2>$null) -join ' '
    if ($c -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
        $guid = $Matches[1].ToLowerInvariant()
        $ad = if ($c -match '\(([^)]+)\)') { $Matches[1] } else { '' }
        return @{ Guid = $guid; Ad = $ad }
    }
    return $null
}
function Aktif-GucPlaniGuid {
    $b = Aktif-GucPlaniBilgisi
    if ($b) { return $b.Guid }
    return $null
}
function Oku-GizliGucAyari([string]$Grup, [string]$Ayar) {
    $temel = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$Grup\$Ayar"
    if (-not (Test-Path $temel)) { return $null }
    $pb = Aktif-GucPlaniBilgisi
    if (-not $pb) { return $null }
    $plan = $pb.Guid
    $yol = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\$plan\$Grup\$Ayar"
    $o = Oku-Reg $yol 'ACSettingIndex'
    if ($o.Vardi) { return @{ Plan = $plan; Vardi = $true; Deger = [int]$o.Deger } }
    $v = Oku-GucAyari $Grup $Ayar
    if ($null -eq $v) {
        $def = Oku-Reg "$temel\DefaultPowerSchemeValues\$plan" 'AcSettingIndex'
        if ($def.Vardi) { $v = [int]$def.Deger }
        else {
            $sablon = if ($pb.Ad -match 'Ultra|High|Ultimate|Yüksek|Nihai|Revision') { '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' } else { '381b4222-f694-41f0-9685-ff5bb260df2e' }
            $def2 = Oku-Reg "$temel\DefaultPowerSchemeValues\$sablon" 'AcSettingIndex'
            if ($def2.Vardi) { $v = [int]$def2.Deger }
        }
    }
    return @{ Plan = $plan; Vardi = $false; Deger = $v }
}

$UsbGrup = '2a737441-1930-4402-8d77-b2bebba308a3'; $UsbAyar = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
function Oku-UsbAskiya { Oku-GucAyari $UsbGrup $UsbAyar }
$OzelUsb = @{
    Tur = 'Ozel'; Kimlik = 'UsbAskiya'; Etiket = 'USB seçmeli askıya alma (AC) kapalı'
    Kontrol = { $v = Oku-UsbAskiya; if ($null -eq $v) { return $null }; return ($v -eq 0) }
    Uygula = {
        param($Yedek)
        $v = Oku-UsbAskiya; if ($null -eq $v -or $v -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'UsbAskiya'; Deger = $v }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $UsbGrup $UsbAyar 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

$PcieGrup = '501a4d13-42af-4429-9fd1-a8218c268e20'; $PcieAyar = 'ee12f906-d277-404b-b6da-e5fa1a576df5'
function Oku-PcieAspm { Oku-GucAyari $PcieGrup $PcieAyar }
$OzelPcie = @{
    Tur = 'Ozel'; Kimlik = 'PcieAspm'; Etiket = 'PCIe bağlantı durumu güç yönetimi (ASPM, AC) kapalı'
    Kontrol = { $v = Oku-PcieAspm; if ($null -eq $v) { return $null }; return ($v -eq 0) }
    Uygula = {
        param($Yedek)
        $v = Oku-PcieAspm; if ($null -eq $v -or $v -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'PcieAspm'; Deger = $v }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $PcieGrup $PcieAyar 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

$IslemciGrup      = '54533251-82be-4824-96c1-47b60b740d00'
$MinIslemciAyar   = '893dee8e-2bef-41e0-89c6-b55d0929964c'
$CoreParkAyar     = '0cc5b647-c1df-4637-891a-dec35c318583'
$EppAyar          = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'
$PerfBoostAyar    = 'be337238-0d82-4146-a960-4f3749d470c7'
$HeteroPolicyAyar = '7f2f5cfa-f10c-4823-b5e1-e93ae85f46b5'
$DiskGrup         = '0012ee47-9041-4b5d-9b77-535fba8b1442'
$DiskUykuAyar     = '6738e2c4-e8a5-4a42-b16a-e040e769756e'
$NvmePriLatAyar   = 'fc95af4d-40e7-4b6d-835a-56d131dbc80e'
$NvmeSecLatAyar   = 'dbc9e238-6de9-49e3-92cd-8c2b4946b472'
$AhciLpmAyar      = '0b2d69d7-a2a1-449c-9680-f91c70521c60'
$Usb3LpmAyar      = 'd4e98f31-5ffe-4ce1-be31-1b38b384c009'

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

function AudioMsi-Yollari {
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -like 'PCI\*' -and $_.FriendlyName -match 'Audio|Ses' } |
        ForEach-Object {
            $yol = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
            if (Test-Path -LiteralPath $yol) { [pscustomobject]@{ Ad = $_.FriendlyName; InstanceId = $_.InstanceId; Yol = $yol } }
        }
}
$OzelAudioMsi = @{
    Tur = 'Ozel'; Kimlik = 'AudioMsi'; Etiket = 'HD Audio denetleyicileri MSI modu (MSISupported = 1)'
    Detay   = { $y = @(AudioMsi-Yollari); if ($y.Count -gt 0) { "$($y.Count) aygıt" } else { '' } }
    Kontrol = {
        $y = @(AudioMsi-Yollari); if (-not $y) { return $null }
        return (-not ($y | Where-Object { (Get-ItemProperty -LiteralPath $_.Yol -ErrorAction SilentlyContinue).MSISupported -ne 1 }))
    }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($g in @(AudioMsi-Yollari)) {
            if (Uygula-Reg (Rk $g.Yol 'MSISupported' 1) $Yedek) { Yaz-Log "    $($g.Ad): MSI modu açıldı" 'Gray'; $d = $true }
        }
        return $d
    }
}

# NVMe uyku gecis gecikme toleransi = 0 ms (StorNVMe resmi anahtarlari: Primary + Secondary = 0)
$OzelNvmeGuc = @{
    Tur = 'Ozel'; Kimlik = 'NvmeGucYonetimi'; Etiket = 'NVMe güç geçiş toleransı 0 ms (PS3/PS4 uykusu kapalı, AC)'
    Detay   = {
        $p1 = Oku-GizliGucAyari $DiskGrup $NvmePriLatAyar
        if ($p1 -and $null -ne $p1.Deger) { "Tolerans: $($p1.Deger) ms" } else { '' }
    }
    Kontrol = {
        if (-not (Test-NvmeVar)) { return $null }
        $p1 = Oku-GizliGucAyari $DiskGrup $NvmePriLatAyar
        $p2 = Oku-GizliGucAyari $DiskGrup $NvmeSecLatAyar
        if ($null -eq $p1 -and $null -eq $p2) { return $null }
        $ok1 = ($null -eq $p1 -or $p1.Deger -eq 0)
        $ok2 = ($null -eq $p2 -or $p2.Deger -eq 0)
        return ($ok1 -and $ok2)
    }
    Uygula = {
        param($Yedek)
        if (-not (Test-NvmeVar)) { return $false }
        $degisti = $false
        foreach ($id in $NvmePriLatAyar, $NvmeSecLatAyar) {
            $o = Oku-GizliGucAyari $DiskGrup $id
            if ($null -eq $o -or $o.Deger -eq 0) { continue }
            $Yedek.Add(@{ Tur = 'GizliGucAyari'; Plan = $o.Plan; Grup = $DiskGrup; Ayar = $id; Vardi = $o.Vardi; Deger = $o.Deger }) | Out-Null
            powercfg /setacvalueindex SCHEME_CURRENT $DiskGrup $id 0 | Out-Null
            $degisti = $true
        }
        if ($degisti) { powercfg /setactive SCHEME_CURRENT | Out-Null }
        return $degisti
    }
}

# USB 3 Baglanti Guc Yonetimi kapali (AC)
$OzelUsb3Lpm = @{
    Tur = 'Ozel'; Kimlik = 'Usb3Lpm'; Etiket = 'USB 3 bağlantı güç yönetimi (LPM) kapalı (AC)'
    Kontrol = {
        $o = Oku-GizliGucAyari $UsbGrup $Usb3LpmAyar
        if ($null -eq $o) { return $null }
        return ($o.Deger -eq 0)
    }
    Uygula = {
        param($Yedek)
        $o = Oku-GizliGucAyari $UsbGrup $Usb3LpmAyar
        if ($null -eq $o -or $o.Deger -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'GizliGucAyari'; Plan = $o.Plan; Grup = $UsbGrup; Ayar = $Usb3LpmAyar; Vardi = $o.Vardi; Deger = $o.Deger }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $UsbGrup $Usb3LpmAyar 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

# USB aygit duzeyi guc yonetimi (Enum\USB\...\Device Parameters: EnhancedPowerManagementEnabled / SelectiveSuspendEnabled)
function UsbAygitGuc-Hedefler {
    $liste = New-Object System.Collections.ArrayList
    foreach ($k in @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Enum\USB' -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -eq 'Device Parameters' })) {
        $yol = $k.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::', 'Registry::'
        $pr = Get-ItemProperty -LiteralPath $yol -ErrorAction SilentlyContinue
        if (-not $pr) { continue }
        if ($null -ne $pr.EnhancedPowerManagementEnabled -and $pr.EnhancedPowerManagementEnabled -is [int]) {
            [void]$liste.Add([pscustomobject]@{ Yol = $yol; Ad = 'EnhancedPowerManagementEnabled'; Deger = [int]$pr.EnhancedPowerManagementEnabled })
        }
        if ($null -ne $pr.SelectiveSuspendEnabled -and $pr.SelectiveSuspendEnabled -is [int]) {
            [void]$liste.Add([pscustomobject]@{ Yol = $yol; Ad = 'SelectiveSuspendEnabled'; Deger = [int]$pr.SelectiveSuspendEnabled })
        }
    }
    return @($liste.ToArray())
}
$OzelUsbAygitGuc = @{
    Tur = 'Ozel'; Kimlik = 'UsbAygitGuc'; Etiket = 'USB aygıt düzeyi güç yönetimi (EnhancedPower / SelectiveSuspend) kapalı'
    Detay   = { $h = @(UsbAygitGuc-Hedefler); $a = @($h | Where-Object { $_.Deger -ne 0 }).Count; if ($h.Count -gt 0) { if ($a -gt 0) { "$a açık / $($h.Count)" } else { "$($h.Count)/$($h.Count) kapalı" } } else { '' } }
    Kontrol = {
        $h = @(UsbAygitGuc-Hedefler); if ($h.Count -eq 0) { return $null }
        return (@($h | Where-Object { $_.Deger -ne 0 }).Count -eq 0)
    }
    Uygula = {
        param($Yedek)
        $degisti = $false
        foreach ($x in @(UsbAygitGuc-Hedefler | Where-Object { $_.Deger -ne 0 })) {
            if (Uygula-Reg (Rk $x.Yol $x.Ad 0) $Yedek) { $degisti = $true }
        }
        return $degisti
    }
}

# Hibrit Intel (12-14. nesil) P-Core zamanlama politikasi (hibrit olmayan islemcide $null)
$OzelHeteroPolicy = @{
    Tur = 'Ozel'; Kimlik = 'HibritHeteroPolicy'; Etiket = 'Hibrit Intel P-Core öncelik politikası (HeteroPolicy = 3, AC)'
    Kontrol = {
        if (-not (Al-IslemciTopoloji).Hibrit) { return $null }
        $o = Oku-GizliGucAyari $IslemciGrup $HeteroPolicyAyar
        if ($null -eq $o) { return $null }
        return ($o.Deger -eq 3)
    }
    Uygula = {
        param($Yedek)
        if (-not (Al-IslemciTopoloji).Hibrit) { return $false }
        $o = Oku-GizliGucAyari $IslemciGrup $HeteroPolicyAyar
        if ($null -eq $o -or $o.Deger -eq 3) { return $false }
        $Yedek.Add(@{ Tur = 'GizliGucAyari'; Plan = $o.Plan; Grup = $IslemciGrup; Ayar = $HeteroPolicyAyar; Vardi = $o.Vardi; Deger = $o.Deger }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $IslemciGrup $HeteroPolicyAyar 3 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

# Islemci Turbo Boost Modu Agresif (PERFBOOSTMODE = 2, AC)
$OzelPerfBoost = @{
    Tur = 'Ozel'; Kimlik = 'IslemciTurboAgresif'; Etiket = 'İşlemci Turbo Boost modu Agresif (PERFBOOSTMODE = 2, AC)'
    Kontrol = {
        $o = Oku-GizliGucAyari $IslemciGrup $PerfBoostAyar
        if ($null -eq $o) { return $null }
        return ($o.Deger -eq 2)
    }
    Uygula = {
        param($Yedek)
        $o = Oku-GizliGucAyari $IslemciGrup $PerfBoostAyar
        if ($null -eq $o -or $o.Deger -eq 2) { return $false }
        $Yedek.Add(@{ Tur = 'GizliGucAyari'; Plan = $o.Plan; Grup = $IslemciGrup; Ayar = $PerfBoostAyar; Vardi = $o.Vardi; Deger = $o.Deger }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $IslemciGrup $PerfBoostAyar 2 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

# AHCI SATA Baglanti Guc Yonetimi (HIPM/DIPM = Active / 0, AC)
$OzelAhciLpm = @{
    Tur = 'Ozel'; Kimlik = 'AhciLpmKapali'; Etiket = 'AHCI SATA bağlantı güç yönetimi (HIPM/DIPM) kapalı (AC)'
    Kontrol = {
        $o = Oku-GizliGucAyari $DiskGrup $AhciLpmAyar
        if ($null -eq $o) { return $null }
        return ($o.Deger -eq 0)
    }
    Uygula = {
        param($Yedek)
        $o = Oku-GizliGucAyari $DiskGrup $AhciLpmAyar
        if ($null -eq $o -or $o.Deger -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'GizliGucAyari'; Plan = $o.Plan; Grup = $DiskGrup; Ayar = $AhciLpmAyar; Vardi = $o.Vardi; Deger = $o.Deger }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $DiskGrup $AhciLpmAyar 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

# NVMe ve USB xHCI MSI Modu
function NvmeMsi-Yollari {
    Get-PnpDevice -Class SCSIAdapter -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\*' } | ForEach-Object {
        $yol = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
        if (Test-Path -LiteralPath $yol) { [pscustomobject]@{ Ad = $_.FriendlyName; Yol = $yol } }
    }
}
$OzelNvmeMsi = @{
    Tur = 'Ozel'; Kimlik = 'NvmeMsi'; Etiket = 'NVMe depolama denetleyicisi MSI modu (MSISupported = 1)'
    Kontrol = {
        $y = @(NvmeMsi-Yollari); if (-not $y) { return $null }
        return (-not ($y | Where-Object { (Get-ItemProperty -LiteralPath $_.Yol -ErrorAction SilentlyContinue).MSISupported -ne 1 }))
    }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($g in @(NvmeMsi-Yollari)) {
            if (Uygula-Reg (Rk $g.Yol 'MSISupported' 1) $Yedek) { Yaz-Log "    $($g.Ad): MSI modu açıldı" 'Gray'; $d = $true }
        }
        return $d
    }
}

function UsbMsi-Yollari {
    Get-PnpDevice -Class USB -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\*' -and $_.FriendlyName -match 'xHCI|eXtensible Host Controller' } | ForEach-Object {
        $yol = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
        if (Test-Path -LiteralPath $yol) { [pscustomobject]@{ Ad = $_.FriendlyName; Yol = $yol } }
    }
}
$OzelUsbMsi = @{
    Tur = 'Ozel'; Kimlik = 'UsbXhciMsi'; Etiket = 'USB 3.1 xHCI denetleyicisi MSI modu (MSISupported = 1)'
    Kontrol = {
        $y = @(UsbMsi-Yollari); if (-not $y) { return $null }
        return (-not ($y | Where-Object { (Get-ItemProperty -LiteralPath $_.Yol -ErrorAction SilentlyContinue).MSISupported -ne 1 }))
    }
    Uygula = {
        param($Yedek)
        $d = $false
        foreach ($g in @(UsbMsi-Yollari)) {
            if (Uygula-Reg (Rk $g.Yol 'MSISupported' 1) $Yedek) { Yaz-Log "    $($g.Ad): MSI modu açıldı" 'Gray'; $d = $true }
        }
        return $d
    }
}

# TrustedInstaller sahipli tek bir HKLM alt anahtarina yonetici yazma izni verir
function Ac-KayitYetkisi([string]$AltYol) {
    [void][OyunAyarlari.Win32]::EnablePrivilege('SeTakeOwnershipPrivilege')
    [void][OyunAyarlari.Win32]::EnablePrivilege('SeRestorePrivilege')
    $admin = New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-544')
    $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($AltYol, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]::TakeOwnership)
    if (-not $k) { return }
    try {
        $acl = $k.GetAccessControl([System.Security.AccessControl.AccessControlSections]::Owner)
        $acl.SetOwner($admin); $k.SetAccessControl($acl)
    } finally { $k.Close() }
    $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($AltYol, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]::ChangePermissions)
    if (-not $k) { return }
    try {
        $acl = $k.GetAccessControl()
        $rule = New-Object System.Security.AccessControl.RegistryAccessRule($admin, [System.Security.AccessControl.RegistryRights]::FullControl, 'Allow')
        $acl.SetAccessRule($rule); $k.SetAccessControl($acl)
    } finally { $k.Close() }
}

$GameBarPresenceAlt = 'SOFTWARE\Microsoft\WindowsRuntime\ActivatableClassId\Windows.Gaming.GameBar.PresenceServer.Internal.PresenceWriter'
$GameBarPresenceYol = "HKLM:\$GameBarPresenceAlt"
$OzelGameBarPresence = @{
    Tur = 'Ozel'; Kimlik = 'GameBarPresence'; Etiket = 'GameBarPresenceWriter aktivasyonu kapalı (ActivationType = 0)'
    Kontrol = {
        if (-not (Test-Path -LiteralPath $GameBarPresenceYol)) { return $null }
        return (Esit-Reg (Oku-Reg $GameBarPresenceYol 'ActivationType') (Rk $GameBarPresenceYol 'ActivationType' 0))
    }
    Uygula = {
        param($Yedek)
        if (-not (Test-Path -LiteralPath $GameBarPresenceYol)) { return $false }
        if (Esit-Reg (Oku-Reg $GameBarPresenceYol 'ActivationType') (Rk $GameBarPresenceYol 'ActivationType' 0)) { return $false }
        Ac-KayitYetkisi $GameBarPresenceAlt
        return (Uygula-Reg (Rk $GameBarPresenceYol 'ActivationType' 0) $Yedek)
    }
}

# Hazirda bekletme kapali (powercfg /h off — hiberfil.sys silinir)
$GucAnahtarYolu = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power'
$OzelHibernation = @{
    Tur = 'Ozel'; Kimlik = 'HazirdaBekletmeKapali'; Etiket = 'Hazırda bekletme kapalı (powercfg /h off, hiberfil.sys yok)'
    Kontrol = {
        $o = Oku-Reg $GucAnahtarYolu 'HibernateEnabled'
        if (-not $o.Vardi) { return $null }
        return ([int]$o.Deger -eq 0)
    }
    Uygula = {
        param($Yedek)
        $o = Oku-Reg $GucAnahtarYolu 'HibernateEnabled'
        if (-not $o.Vardi -or [int]$o.Deger -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'HazirdaBekletme'; Once = [int]$o.Deger }) | Out-Null
        powercfg /h off | Out-Null
        return $true
    }
}

# Windows Defender oyun klasoru istisnasi (Defender kapatilmaz; yalniz mevcut oyun klasorleri eklenir)
function Bul-OyunKlasorleri {
    $adaylar = @(
        'Program Files (x86)\Steam\steamapps\common',
        'Program Files\Steam\steamapps\common',
        'SteamLibrary\steamapps\common',
        'Program Files\Epic Games',
        'Epic Games',
        'Riot Games',
        'XboxGames'
    )
    $bulunan = New-Object System.Collections.ArrayList
    $suruculer = @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Root -match '^[A-Z]:\\$' })
    foreach ($s in $suruculer) {
        foreach ($a in $adaylar) {
            $tam = Join-Path $s.Root $a
            if (Test-Path -LiteralPath $tam -PathType Container) { [void]$bulunan.Add($tam) }
        }
    }
    return @($bulunan | Select-Object -Unique)
}
$OzelDefenderOyun = @{
    Tur = 'Ozel'; Kimlik = 'DefenderOyunIstisna'; Etiket = 'Windows Defender oyun klasörleri tarama dışı (Steam/Epic/Riot)'
    Kontrol = {
        if (-not (Get-Command Get-MpPreference -ErrorAction SilentlyContinue)) { return $null }
        try { $pref = Get-MpPreference -ErrorAction Stop } catch { return $null }
        if ($null -eq $pref) { return $null }
        $klasorler = @(Bul-OyunKlasorleri)
        if ($klasorler.Count -eq 0) { return $null }
        $mevcut = @($pref.ExclusionPath | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\').ToLowerInvariant() })
        foreach ($k in $klasorler) {
            if ($mevcut -notcontains $k.TrimEnd('\').ToLowerInvariant()) { return $false }
        }
        return $true
    }
    Uygula = {
        param($Yedek)
        if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) { return $false }
        try { $pref = Get-MpPreference -ErrorAction Stop } catch { return $false }
        $mevcut = @($pref.ExclusionPath | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\').ToLowerInvariant() })
        $eklenen = New-Object System.Collections.ArrayList
        foreach ($k in @(Bul-OyunKlasorleri)) {
            if ($mevcut -contains $k.TrimEnd('\').ToLowerInvariant()) { continue }
            Add-MpPreference -ExclusionPath $k -ErrorAction Stop
            [void]$eklenen.Add($k)
            Yaz-Log "    Defender istisnası eklendi: $k" 'Gray'
        }
        if ($eklenen.Count -eq 0) { return $false }
        $Yedek.Add(@{ Tur = 'DefenderIstisna'; Yollar = @($eklenen.ToArray()) }) | Out-Null
        return $true
    }
}

# ---------------------------------------------------------------------
#  Ileri gecikme ogeleri: IRQ Pinning (hibrit P-Core korumali), RSS, RSC,
#  CS2 CFG, Speed Shift EPP, Core Parking (X3D korumali), Win11 Flip/Timer, Nagle, QoS
# ---------------------------------------------------------------------
function Cekirdek-Maskesi([int]$Cpu) {
    $v = [uint32]([uint32]1 -shl $Cpu)
    [byte[]]@(($v -band 0xFF), (($v -shr 8) -band 0xFF), (($v -shr 16) -band 0xFF), (($v -shr 24) -band 0xFF))
}

# Hibrit Intel islemcilerde (12-14. nesil) yalniz P-Core izlek araligi kullanilir; E-Core'a IRQ atanmaz.
function Irq-Plan([int]$IslemciSayisi = 0) {
    if ($IslemciSayisi -le 0) {
        $topo = Al-IslemciTopoloji
        $IslemciSayisi = [int]$topo.PIzlek
    }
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
        if (-not (Esit-Reg (Oku-Reg $yol 'DevicePolicy')          (Rk $yol 'DevicePolicy' 4)))                      { return $false }
        if (-not (Esit-Reg (Oku-Reg $yol 'DevicePriority')        (Rk $yol 'DevicePriority' $Oncelik)))             { return $false }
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
    Detay   = { $p = Irq-Plan; if ($p) { "CPU $($p.Gpu)" } else { '' } }
    Kontrol = { Kontrol-Irq 'Gpu' 3 }
    Uygula  = { param($Yedek) Uygula-Irq 'Gpu' 3 $Yedek }
}
$OzelIrqUsb = @{
    Tur = 'Ozel'; Kimlik = 'IrqUsbXhci'; Etiket = 'USB 3.1 xHCI kesmesi ayrı çekirdekte (High öncelik)'
    Detay   = { $p = Irq-Plan; if ($p) { "CPU $($p.Usb)" } else { '' } }
    Kontrol = { Kontrol-Irq 'Usb' 3 }
    Uygula  = { param($Yedek) Uygula-Irq 'Usb' 3 $Yedek }
}
$OzelIrqAg = @{
    Tur = 'Ozel'; Kimlik = 'IrqAgKarti'; Etiket = 'Ethernet kartı kesmesi ayrı çekirdekte (Normal öncelik)'
    Detay   = { $p = Irq-Plan; if ($p) { "CPU $($p.Ag)" } else { '' } }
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
    Detay   = { $p = Irq-Plan; if ($p) { "CPU $($p.RssTaban)-$($p.RssTavan)" } else { '' } }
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
        if ($degisti) { Bildir-AgYenidenBaslat }
        return $degisti
    }
}

# Ag karti RSC (Receive Segment Coalescing) kapali
function AgRsc-Hedefler {
    foreach ($k in @(DNS-Kartlari)) {
        $r = Get-NetAdapterRsc -Name $k.Name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($r) { [pscustomobject]@{ Kart = $k.Name; IPv4 = [bool]$r.IPv4Enabled; IPv6 = [bool]$r.IPv6Enabled } }
    }
}
$OzelAgRsc = @{
    Tur = 'Ozel'; Kimlik = 'AgRscKapali'; Etiket = 'Ağ kartı paket birleştirme (RSC) kapalı'
    Kontrol = {
        $h = @(AgRsc-Hedefler); if (-not $h) { return $null }
        return (@($h | Where-Object { $_.IPv4 -or $_.IPv6 }).Count -eq 0)
    }
    Uygula = {
        param($Yedek)
        $degisti = $false
        foreach ($h in @(AgRsc-Hedefler | Where-Object { $_.IPv4 -or $_.IPv6 })) {
            try { Disable-NetAdapterRsc -Name $h.Kart -IPv4 -IPv6 -NoRestart -ErrorAction Stop | Out-Null }
            catch { Yaz-Log "    $($h.Kart): RSC kapatılamadı: $($_.Exception.Message)" 'Salmon'; continue }
            $Yedek.Add(@{ Tur = 'AgRsc'; Kart = $h.Kart; IPv4 = $h.IPv4; IPv6 = $h.IPv6 }) | Out-Null
            Yaz-Log "    $($h.Kart): RSC kapatıldı" 'Gray'
            $degisti = $true
        }
        if ($degisti) { Bildir-AgYenidenBaslat }
        return $degisti
    }
}

$OzelSpeedShiftEpp = @{
    Tur = 'Ozel'; Kimlik = 'SpeedShiftEpp'; Etiket = 'İşlemci Speed Shift tepki önceliği (PERFEPP = 0, AC)'
    Detay   = { $o = Oku-GizliGucAyari $IslemciGrup $EppAyar; if ($o -and $o.Vardi) { "EPP: $($o.Deger)" } else { 'Varsayılan' } }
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

# CPU Core Parking kapali (cift CCD AMD X3D islemcilerde otomatik atlanir)
$OzelCoreParking = @{
    Tur = 'Ozel'; Kimlik = 'CoreParkingKapali'; Etiket = 'CPU çekirdek park etme kapalı (CPMINCORES = 100, X3D korumalı)'
    Kontrol = {
        if ((Al-IslemciTopoloji).CiftCcdX3D) { return $null }
        $o = Oku-GizliGucAyari $IslemciGrup $CoreParkAyar
        if ($null -eq $o) { return $null }
        return ($o.Deger -eq 100)
    }
    Uygula = {
        param($Yedek)
        if ((Al-IslemciTopoloji).CiftCcdX3D) { return $false }
        $o = Oku-GizliGucAyari $IslemciGrup $CoreParkAyar
        if ($null -eq $o -or $o.Deger -eq 100) { return $false }
        $Yedek.Add(@{ Tur = 'GizliGucAyari'; Plan = $o.Plan; Grup = $IslemciGrup; Ayar = $CoreParkAyar; Vardi = $o.Vardi; Deger = $o.Deger }) | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT $IslemciGrup $CoreParkAyar 100 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        return $true
    }
}

# Masaustu guc kismasi kapali (laptopta pil nedeniyle otomatik atlanir)
$PowerThrottlingYolu = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'
$OzelPowerThrottling = @{
    Tur = 'Ozel'; Kimlik = 'GucKismasiKapali'; Etiket = 'Windows güç kısması (PowerThrottlingOff = 1, masaüstü)'
    Kontrol = {
        if (Test-Laptop) { return $null }
        return (Esit-Reg (Oku-Reg $PowerThrottlingYolu 'PowerThrottlingOff') (Rk $PowerThrottlingYolu 'PowerThrottlingOff' 1))
    }
    Uygula = {
        param($Yedek)
        if (Test-Laptop) { return $false }
        return (Uygula-Reg (Rk $PowerThrottlingYolu 'PowerThrottlingOff' 1) $Yedek)
    }
}

# Windows 11 ozel: GlobalTimerResolutionRequests + Flip Model & VRR (Win10'da $null doner, gorunmez)
$KernelYolu = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'
$OzelWin11Timer = @{
    Tur = 'Ozel'; Kimlik = 'Win11GlobalTimerRes'; Etiket = 'Win11 genel zamanlayıcı hassasiyeti (GlobalTimerResolutionRequests = 1)'
    Kontrol = {
        if (-not (Test-Win11)) { return $null }
        return (Esit-Reg (Oku-Reg $KernelYolu 'GlobalTimerResolutionRequests') (Rk $KernelYolu 'GlobalTimerResolutionRequests' 1))
    }
    Uygula = {
        param($Yedek)
        if (-not (Test-Win11)) { return $false }
        return (Uygula-Reg (Rk $KernelYolu 'GlobalTimerResolutionRequests' 1) $Yedek)
    }
}

$DxPrefYolu = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
function Birlesik-DxAyari([string]$Mevcut) {
    $parcalar = [System.Collections.Specialized.OrderedDictionary]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($p in @($Mevcut -split ';')) {
        if ($p -match '^([^=]+)=(.*)$') { $parcalar[$Matches[1].Trim()] = $Matches[2].Trim() }
    }
    $parcalar['SwapEffectUpgradeEnable'] = '1'
    $parcalar['VRROptimizeEnable'] = '1'
    $cikti = foreach ($k in $parcalar.Keys) { "$k=$($parcalar[$k])" }
    return (($cikti -join ';') + ';')
}
$OzelWin11FlipVrr = @{
    Tur = 'Ozel'; Kimlik = 'Win11FlipVrr'; Etiket = 'Win11 pencereli oyun optimizasyonu (Flip Model + VRR)'
    Kontrol = {
        if (-not (Test-Win11)) { return $null }
        $o = Oku-Reg $DxPrefYolu 'DirectXUserGlobalSettings'
        if (-not $o.Vardi) { return $false }
        $v = [string]$o.Deger
        return ($v -match '(?i)SwapEffectUpgradeEnable=1' -and $v -match '(?i)VRROptimizeEnable=1')
    }
    Uygula = {
        param($Yedek)
        if (-not (Test-Win11)) { return $false }
        $o = Oku-Reg $DxPrefYolu 'DirectXUserGlobalSettings'
        $mevcut = if ($o.Vardi) { [string]$o.Deger } else { '' }
        if ($mevcut -match '(?i)SwapEffectUpgradeEnable=1' -and $mevcut -match '(?i)VRROptimizeEnable=1') { return $false }
        $yeni = Birlesik-DxAyari $mevcut
        return (Uygula-Reg (Rk $DxPrefYolu 'DirectXUserGlobalSettings' $yeni 'String') $Yedek)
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

# ---------------------------------------------------------------------
#  Kontrol / Durum / Profil / Yedekleme / Geri Alma
# ---------------------------------------------------------------------
$YenidenBaslatGruplari = @('irqgpu', 'irqusb', 'irqag', 'gpumsi', 'audiomsi', 'nvmemsi', 'usbmsi', 'usbaygitguc', 'hagskapali', 'afdudp', 'nagle', 'win11timer', 'win11flip', 'acilis', 'ntfs', 'oyun', 'guvenlik', 'ileri')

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

function Al-Durum {
    Sifirla-Onbellek
    $sonuc = foreach ($g in $Gruplar) {
        $ogeler = New-Object System.Collections.ArrayList
        foreach ($o in $g.Ogeler) {
            $s = Kontrol-Oge $o
            if ($null -eq $s) { continue }
            $det = Oge-Detayi $o
            [void]$ogeler.Add([pscustomobject]@{ Etiket = (Oge-Etiketi $o); Anahtar = (Oge-Anahtari $o); Durum = [bool]$s; Detay = $det })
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

function Kontrol-HepsiDurum([switch]$DetayGoster) {
    $tum = Al-Durum
    Yaz-Log '--- Mevcut durum ---' 'DeepSkyBlue'
    foreach ($k in $tum) {
        $renk = if ($k.Toplam -eq 0) { 'Gray' } elseif ($k.Tamam -eq $k.Toplam) { 'LightGreen' } elseif ($k.Tamam -eq 0) { 'Salmon' } else { 'Gold' }
        $durum = if ($k.Toplam -eq 0) { 'bu bilgisayarda uygulanacak bir şey yok' } else { "$($k.Tamam)/$($k.Toplam) uygulanmış" }
        Yaz-Log ("  {0,-50} {1}" -f $k.Ad, $durum) $renk
        if ($DetayGoster) {
            foreach ($o in $k.Ogeler) { if (-not $o.Durum) { Yaz-Log "      [ ] $($o.Etiket)" 'DarkGray' } }
        }
    }
    return $tum
}

function Kontrol-Hepsi([switch]$DetayGoster) { [void](Kontrol-HepsiDurum -DetayGoster:$DetayGoster) }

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
        Surum = $script:Surum; Tarih = (Get-Date -Format 'yyyy-MM-dd HH:mm'); Bilgisayar = $env:COMPUTERNAME
        Ogeler = @($liste.ToArray())
    }
}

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

# Yedekler klasorundeki tum JSON yedeklerini yeni->eski sirali okur
function Al-YedekListesi([string]$Klasor = $YedekKlasoru) {
    if (-not (Test-Path -LiteralPath $Klasor)) { return @() }
    $dosyalar = @(Get-ChildItem -LiteralPath $Klasor -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    $liste = foreach ($f in $dosyalar) {
        try {
            $ham = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
            if ($ham -and ($ham.PSObject.Properties.Name -contains 'Kayitlar')) {
                $kayitlar = @($ham.Kayitlar)
                $gruplar = if ($ham.Gruplar) { (@($ham.Gruplar) -join ', ') } else { '—' }
                $tarih = if ($ham.Tarih) { [string]$ham.Tarih } else { $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') }
                $pc = if ($ham.Bilgisayar) { [string]$ham.Bilgisayar } else { '—' }
            } else {
                $kayitlar = @($ham); $gruplar = 'v1.0 yedek'; $tarih = $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'); $pc = '—'
            }
            [pscustomobject]@{
                Dosya = $f.FullName; DosyaAdi = $f.Name; Tarih = $tarih; Bilgisayar = $pc
                Gruplar = $gruplar; KayitSayisi = $kayitlar.Count; IlkYedek = $false
            }
        } catch {}
    }
    $dizi = @($liste)
    if ($dizi.Count -gt 0) { $dizi[$dizi.Count - 1].IlkYedek = $true }
    return $dizi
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
    $script:SonUygulamaYenidenBaslat = $false
    if ($GeriYuklemeNoktasi) { Olustur-GeriYuklemeNoktasi }
    $yedek = New-Object System.Collections.ArrayList
    $fareDegisti = $false; $agDegisti = $false
    $script:TopluUygulama = $true; $script:AgDegistiOzel = $false
    try {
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
            if ($sayi -gt 0 -and ($YenidenBaslatGruplari -contains $g.Id)) { $script:SonUygulamaYenidenBaslat = $true }
            Yaz-Log ("    {0} değişiklik" -f $sayi) $(if ($sayi) { 'LightGreen' } else { 'Gray' })
        }
    } finally {
        $agDegisti = ($agDegisti -or $script:AgDegistiOzel)
        $script:TopluUygulama = $false; $script:AgDegistiOzel = $false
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
    if ($script:SonUygulamaYenidenBaslat) { Yaz-Log 'Bazı ayarların tam geçerli olması için bilgisayarı yeniden başlat.' 'Gold' }
}

function GeriAl-Yedek($Dosya) {
    $ham = Get-Content $Dosya -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($ham -and ($ham.PSObject.Properties.Name -contains 'Kayitlar')) {
        $kayitlar = @($ham.Kayitlar)
        $ozet = if ($ham.Tarih) { " ($($ham.Tarih))" } else { '' }
    } else {
        $kayitlar = @($ham); $ozet = ''
    }
    [array]::Reverse($kayitlar)
    Yaz-Log "Geri alınıyor: $(Split-Path $Dosya -Leaf)$ozet ($($kayitlar.Count) kayıt)" 'DeepSkyBlue'

    $cihazHaritasi = $null
    if ($kayitlar | Where-Object { $_.Tur -eq 'CihazGuc' } | Select-Object -First 1) {
        $cihazHaritasi = @{}
        foreach ($c in @(Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue)) {
            $cihazHaritasi[$c.InstanceName] = $c
        }
    }

    $agYenile = $false; $fareDegisti = $false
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
                'AgRsc' {
                    if ($k.IPv4) { Enable-NetAdapterRsc -Name $k.Kart -IPv4 -NoRestart -ErrorAction SilentlyContinue | Out-Null }
                    if ($k.IPv6) { Enable-NetAdapterRsc -Name $k.Kart -IPv6 -NoRestart -ErrorAction SilentlyContinue | Out-Null }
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
                'HazirdaBekletme' {
                    if ([int]$k.Once -ne 0) { powercfg /h on | Out-Null }
                }
                'DefenderIstisna' {
                    if (Get-Command Remove-MpPreference -ErrorAction SilentlyContinue) {
                        foreach ($y in @($k.Yollar)) { Remove-MpPreference -ExclusionPath $y -ErrorAction SilentlyContinue }
                    }
                }
            }
        } catch { Yaz-Log "    Hata ($($k.Tur) $($k.Ad)): $($_.Exception.Message)" 'Salmon' }
    }
    if ($fareDegisti) { Uygula-FareHemen }
    if ($agYenile) { Yeniden-BaslatAg }
    ipconfig /flushdns | Out-Null
    $script:SonUygulamaYenidenBaslat = $true
    Yaz-Log 'Geri alma tamamlandı. Bilgisayarı yeniden başlat.' 'LightGreen'
}
