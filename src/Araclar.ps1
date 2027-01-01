# =====================================================================
#  src\Araclar.ps1 - DNS hiz testi, GoodbyeDPI, Ping/Jitter, Saglik Denetimi, Bakim
# =====================================================================

function Yeni-DnsAday($Ad, $Adres, $Port, $V6Adres, $V6Port, $Not = '') {
    [pscustomobject]@{ Ad = $Ad; Adres = $Adres; Port = $Port; V6Adres = $V6Adres; V6Port = $V6Port; Not = $Not }
}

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

function Yeni-GdpiCmdSatirlari([string[]]$Satirlar, $Aday) {
    $degisti = $false
    $yeni = foreach ($s in $Satirlar) {
        if (-not $degisti -and $s -match '(?i)goodbyedpi\.exe' -and $s -match '--dns-addr\s+\S+') { $degisti = $true; Degistir-GdpiDns $s $Aday }
        else { $s }
    }
    return [pscustomobject]@{ Satirlar = @($yeni); Degisti = $degisti }
}

function Gecerli-DnsYaniti([byte[]]$Yanit, [int]$Kimlik) {
    if (-not $Yanit -or $Yanit.Length -lt 4) { return $false }
    if ($Yanit[0] -ne ($Kimlik -shr 8) -or $Yanit[1] -ne ($Kimlik -band 255)) { return $false }
    return ((($Yanit[2] -band 0x80) -ne 0) -and (($Yanit[3] -band 0x0F) -eq 0))
}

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

function Yonlendirilmis-Port([int]$Port) {
    return ($null -ne (Sor-Dns '192.0.2.1' $Port 'www.google.com' 400))
}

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
    $sunucular = @(@($Sonuclar | Where-Object { $null -ne $_.Ms -and $_.Port -eq 53 } | Sort-Object Ms | ForEach-Object { $_.Adres }) | Select-Object -Unique -First 2)
    if (-not $sunucular -or $sunucular[0] -ne $en.Adres) {
        return [pscustomobject]@{ Metin = "En hızlısı $($en.Ad) ($($en.Ms) ms)$not.$mevcutMetin"; Komut = $null; Mod = $null; Aday = $en; Sunucular = $null }
    }
    $ikinci = if ($sunucular.Count -gt 1) { " (yedek: $($sunucular[1]))" } else { '' }
    $metin = "En hızlısı $($en.Ad) ($($en.Ms) ms)$not.$mevcutMetin Uygula: bağlı ağ kartlarının DNS'i $($sunucular[0])$ikinci yapılır; eski ayar Yedekler klasörüne kaydedilir, Geri al ile dönülür."
    return [pscustomobject]@{ Metin = $metin; Komut = $null; Mod = 'windows'; Aday = $en; Sunucular = $sunucular }
}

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

function Al-DnsDurumu {
    $g = Al-GoodbyeDpi
    $c = if ($g.Calisiyor) { Coz-GoodbyeDpi $g.KomutSatiri } else { @{} }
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

# ---------------------------------------------------------------------
#  Yeni Arac 1: Ping & Jitter olcumu (ICMP, salt okunur)
# ---------------------------------------------------------------------
function Hesapla-PingIstatistik([int[]]$Ornekler, [int]$Toplam) {
    $basarili = @($Ornekler | Where-Object { $null -ne $_ })
    $kayip = if ($Toplam -gt 0) { [math]::Round(100.0 * ($Toplam - $basarili.Count) / $Toplam, 1) } else { 100.0 }
    if ($basarili.Count -eq 0) {
        return [pscustomobject]@{ MinMs = $null; OrtMs = $null; MaksMs = $null; JitterMs = $null; KayipYuzde = $kayip; Durum = 'Kritik' }
    }
    $m = $basarili | Measure-Object -Minimum -Maximum -Average
    $farklar = @()
    for ($i = 1; $i -lt $basarili.Count; $i++) { $farklar += [math]::Abs($basarili[$i] - $basarili[$i - 1]) }
    $jitter = if ($farklar.Count -gt 0) { [math]::Round(($farklar | Measure-Object -Average).Average, 1) } else { 0.0 }
    $durum = if ($kayip -gt 2 -or $jitter -gt 8 -or $m.Average -gt 80) { 'Kritik' }
             elseif ($kayip -gt 0 -or $jitter -gt 3 -or $m.Average -gt 45) { 'Uyari' }
             else { 'Iyi' }
    [pscustomobject]@{
        MinMs = [int]$m.Minimum; OrtMs = [math]::Round($m.Average, 1); MaksMs = [int]$m.Maximum
        JitterMs = $jitter; KayipYuzde = $kayip; Durum = $durum
    }
}

function Olc-PingJitter([int]$PaketSayisi = 15) {
    $hedefler = @(
        @{ Ad = 'Cloudflare'; Adres = '1.1.1.1' },
        @{ Ad = 'Google';     Adres = '8.8.8.8' }
    )
    $ping = New-Object System.Net.NetworkInformation.Ping
    try {
        foreach ($h in $hedefler) {
            $ornekler = New-Object System.Collections.Generic.List[int]
            for ($i = 0; $i -lt $PaketSayisi; $i++) {
                try {
                    $r = $ping.Send($h.Adres, 1000)
                    if ($r.Status -eq 'Success') { $ornekler.Add([int]$r.RoundtripTime) }
                } catch {}
                Start-Sleep -Milliseconds 25
            }
            $st = Hesapla-PingIstatistik $ornekler.ToArray() $PaketSayisi
            [pscustomobject]@{
                Ad = $h.Ad; Adres = $h.Adres
                MinMs = $st.MinMs; OrtMs = $st.OrtMs; MaksMs = $st.MaksMs
                JitterMs = $st.JitterMs; KayipYuzde = $st.KayipYuzde; Durum = $st.Durum
            }
        }
    } finally { $ping.Dispose() }
}

# ---------------------------------------------------------------------
#  Yeni Arac 2: Sistem & Gecikme Saglik Denetimi (salt okunur)
# ---------------------------------------------------------------------
function Yeni-SaglikMaddesi([string]$Baslik, [string]$Durum, [string]$Ozet, [string]$Oneri = '') {
    [pscustomobject]@{ Baslik = $Baslik; Durum = $Durum; Ozet = $Ozet; Oneri = $Oneri }
}

function Oku-ZamanlayiciMs {
    try {
        [uint32]$min = 0; [uint32]$max = 0; [uint32]$cur = 0
        $null = [OyunAyarlari.Win32]::NtQueryTimerResolution([ref]$min, [ref]$max, [ref]$cur)
        if ($cur -gt 0) { return [math]::Round($cur / 10000.0, 2) }
    } catch {}
    return $null
}

function Olc-SistemSagligi {
    $liste = New-Object System.Collections.ArrayList

    # 1. Monitor Hz ve VRR FPS siniri
    $gpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.CurrentHorizontalResolution -gt 0 } | Select-Object -First 1
    if ($gpu -and $gpu.CurrentRefreshRate) {
        $hz = [int]$gpu.CurrentRefreshRate; $maks = [int]$gpu.MaxRefreshRate
        $vrrAlt = [math]::Max(30, $hz - [int][math]::Max(3, [math]::Round(($hz * $hz) / 3600.0)))
        $vrrUst = [math]::Max(30, $hz - 3)
        if ($maks -gt $hz) {
            [void]$liste.Add((Yeni-SaglikMaddesi 'Monitör yenileme hızı' 'Kritik' "$($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution) @ $hz Hz (maksimum $maks Hz)" "Windows Ekran Ayarları'ndan $maks Hz seç — şu an düşük Hz'de kullanıyorsun."))
        } else {
            [void]$liste.Add((Yeni-SaglikMaddesi 'Monitör yenileme hızı' 'Iyi' "$($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution) @ $hz Hz (tam hız)" "G-Sync/VRR için ideal FPS tavanı: $vrrAlt-$vrrUst FPS (Blur Busters)."))
        }
    }

    # 2. GPU PCIe link genisligi ve Resizable BAR
    $disp = Get-PnpDevice -Class Display -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\*' } | Select-Object -First 1
    if ($disp) {
        $props = @{}
        Get-PnpDeviceProperty -InstanceId $disp.InstanceId -KeyName 'DEVPKEY_PciDevice_CurrentLinkSpeed','DEVPKEY_PciDevice_CurrentLinkWidth','DEVPKEY_PciDevice_MaxLinkWidth' -ErrorAction SilentlyContinue |
            ForEach-Object { $props[$_.KeyName] = $_.Data }
        $w = $props['DEVPKEY_PciDevice_CurrentLinkWidth']; $mw = $props['DEVPKEY_PciDevice_MaxLinkWidth']; $gen = $props['DEVPKEY_PciDevice_CurrentLinkSpeed']
        $rebarMetin = ''
        if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
            $b1 = (nvidia-smi -q 2>$null | Select-String -Pattern 'BAR1 Memory Usage' -Context 0,1 | Out-String)
            if ($b1 -match 'Total\s*:\s*(\d+)\s*MiB') {
                $mb = [int]$Matches[1]
                $rebarMetin = if ($mb -gt 256) { " · ReBAR: Aktif (${mb} MiB)" } else { ' · ReBAR: Kapalı (256 MiB)' }
            }
        }
        $ozet = "$($disp.FriendlyName) · PCIe Gen$gen x$w$rebarMetin"
        if ($w -and $mw -and $w -lt $mw -and $w -lt 16) {
            [void]$liste.Add((Yeni-SaglikMaddesi 'Ekran kartı PCIe & ReBAR' 'Kritik' $ozet "Kart x$mw yerine x$w yuvada/hatta çalışıyor! Üst x16 yuvasını ve oturmasını kontrol et."))
        } elseif ($rebarMetin -like '*Kapalı*') {
            [void]$liste.Add((Yeni-SaglikMaddesi 'Ekran kartı PCIe & ReBAR' 'Uyari' $ozet 'PCIe x16 sağlam; BIOS üzerinden Above 4G Decoding + Re-Size BAR açabilirsin.'))
        } else {
            $rebarNot = if ($rebarMetin) { 'PCIe hattı tam genişlikte ve Resizable BAR aktif.' } else { 'PCIe hattı tam genişlikte çalışıyor.' }
            [void]$liste.Add((Yeni-SaglikMaddesi 'Ekran kartı PCIe & ReBAR' 'Iyi' $ozet $rebarNot))
        }
    }

    # 3. RAM cift kanal, hiz ve voltaj
    $ramler = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
    if ($ramler.Count -gt 0) {
        $topGb = [math]::Round((($ramler | Measure-Object Capacity -Sum).Sum / 1GB), 0)
        $hiz = ($ramler | Select-Object -First 1).ConfiguredClockSpeed
        $volt = ($ramler | Select-Object -First 1).ConfiguredVoltage
        $kanal = if ($ramler.Count -ge 2) { 'Çift kanal' } else { 'Tek kanal' }
        if ($ramler.Count -eq 1) {
            [void]$liste.Add((Yeni-SaglikMaddesi 'Bellek (RAM)' 'Uyari' "$topGb GB · $hiz MHz · $kanal" 'Tek modül RAM bant genişliğini yarıya düşürür; çift kanal 1% low FPS için kritiktir.'))
        } elseif ($hiz -le 2133) {
            [void]$liste.Add((Yeni-SaglikMaddesi 'Bellek (RAM)' 'Uyari' "$topGb GB ($($ramler.Count) modül) · $hiz MHz · $kanal" 'RAM 2133 MHz taban hızda çalışıyor — BIOS''ta XMP/EXPO profilini aç.'))
        } else {
            $not = if ($volt -eq 1200 -and $hiz -ge 2933) { 'Hız iyi; CPU-Z Memory sekmesinden CL zamanlamasının XMP ile uyumlu olduğunu doğrula.' } else { 'Çift kanal ve yüksek frekansta çalışıyor.' }
            [void]$liste.Add((Yeni-SaglikMaddesi 'Bellek (RAM)' 'Iyi' "$topGb GB ($($ramler.Count) modül) · $hiz MHz · $kanal" $not))
        }
    }

    # 4. Sistem SSD doluluk ve SMART saglik
    $sysSurucu = ($env:SystemDrive -replace ':', '')
    $drv = Get-PSDrive -Name $sysSurucu -ErrorAction SilentlyContinue
    $diskler = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
    $bozuk = @($diskler | Where-Object { $_.HealthStatus -ne 'Healthy' })
    if ($drv) {
        $top = $drv.Used + $drv.Free
        $doluPct = if ($top -gt 0) { [math]::Round(100.0 * $drv.Used / $top, 1) } else { 0 }
        $bosGb = [math]::Round($drv.Free / 1GB, 1)
        if ($bozuk.Count -gt 0) {
            [void]$liste.Add((Yeni-SaglikMaddesi 'SSD sağlık & doluluk' 'Kritik' "$($env:SystemDrive) %$doluPct dolu ($bosGb GB boş) · Disk sağlık uyarısı!" 'En az bir fiziksel disk Healthy değil; verilerini yedekle.'))
        } elseif ($doluPct -ge 90) {
            [void]$liste.Add((Yeni-SaglikMaddesi 'SSD sağlık & doluluk' 'Kritik' "$($env:SystemDrive) %$doluPct dolu (yalnızca $bosGb GB boş) · SMART: Healthy" 'SSD %90 üzeri dolduğunda SLC yazma önbelleği daralır ve takılma yapabilir; en az 50-60 GB yer aç.'))
        } elseif ($doluPct -ge 85) {
            [void]$liste.Add((Yeni-SaglikMaddesi 'SSD sağlık & doluluk' 'Uyari' "$($env:SystemDrive) %$doluPct dolu ($bosGb GB boş) · SMART: Healthy" 'Boş alanı %15-20 üzerinde tutmak SSD ömrü ve yazma gecikmesi için daha sağlıklıdır.'))
        } else {
            [void]$liste.Add((Yeni-SaglikMaddesi 'SSD sağlık & doluluk' 'Iyi' "$($env:SystemDrive) %$doluPct dolu ($bosGb GB boş) · SMART: Healthy" 'Depolama kapasitesi ve disk sağlığı iyi durumda.'))
        }
    }

    # 5. Islemci topolojisi, cihaz turu, guc plani ve zamanlayici
    $topo = Al-IslemciTopoloji
    $cihaz = if (Test-Laptop) { 'Dizüstü' } else { 'Masaüstü' }
    $planAd = ((powercfg /getactivescheme 2>$null) -join ' ') -replace '.*\(([^)]+)\).*', '$1'
    $timerMs = Oku-ZamanlayiciMs
    $timerMetin = if ($null -ne $timerMs) { " · Zamanlayıcı: $timerMs ms" } else { '' }
    $mimari = if ($topo.Hibrit) { "Hibrit ($($topo.PCekirdek)P)" } elseif ($topo.CiftCcdX3D) { 'Çift CCD X3D' } else { "$($topo.Fiziksel)C/$($topo.Mantiksal)T" }
    [void]$liste.Add((Yeni-SaglikMaddesi 'İşlemci & güç planı' 'Iyi' "$($topo.Ad) ($mimari · $cihaz)" "Plan: $planAd$timerMetin"))

    # 6. Ag & IRQ durumu
    $kart = DNS-Kartlari | Select-Object -First 1
    if ($kart) {
        $irqGpu = Kontrol-Oge $OzelIrqGpu
        $rsc = Kontrol-Oge $OzelAgRsc
        $rscMetin = if ($null -eq $rsc) { 'RSC: Yok' } elseif ($rsc) { 'RSC: Kapalı' } else { 'RSC: Açık' }
        $irqMetin = if ($irqGpu -eq $true) { 'Aktif' } else { 'Varsayılan' }
        $ozet = "$($kart.Name) ($($kart.LinkSpeed)) · $rscMetin · IRQ Pinning: $irqMetin"
        $dur = if ($rsc -eq $false) { 'Uyari' } else { 'Iyi' }
        $onr = if ($rsc -eq $false) { 'Ağ kategorisinden "Ağ kartı paket birleştirme (RSC) kapalı" kartını açmak online oyun jitter''ını düşürebilir.' } else { 'Ağ bağlantısı ve kesme yapılandırması temiz.' }
        [void]$liste.Add((Yeni-SaglikMaddesi 'Ağ & kesme yapılandırması' $dur $ozet $onr))
    }

    # 7. Son 7 gun donanim/surucu kararliligi
    $t7 = (Get-Date).AddDays(-7)
    $olaylar = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 17, 18, 19, 1001, 4101; StartTime = $t7 } -ErrorAction SilentlyContinue)
    $whea = @($olaylar | Where-Object { $_.ProviderName -like '*WHEA*' }).Count
    $tdr  = @($olaylar | Where-Object { $_.Id -eq 4101 }).Count
    $bsod = @($olaylar | Where-Object { $_.Id -eq 1001 -and $_.ProviderName -match 'WER|BugCheck' }).Count
    if ($whea -gt 0 -or $tdr -gt 0 -or $bsod -gt 0) {
        [void]$liste.Add((Yeni-SaglikMaddesi 'Son 7 gün kararlılık' 'Kritik' "WHEA: $whea · GPU zaman aşımı (TDR): $tdr · Mavi ekran: $bsod" 'Donanım/sürücü hatası tespit edildi; RAM zamanlamalarını (TestMem5/OCCT) ve GPU sürücüsünü kontrol et.'))
    } else {
        [void]$liste.Add((Yeni-SaglikMaddesi 'Son 7 gün kararlılık' 'Iyi' 'WHEA: 0 · GPU zaman aşımı: 0 · Mavi ekran: 0' 'Son 7 günde kritik donanım veya sürücü hatası kaydedilmedi.'))
    }

    # 8. PCI donanim MSI modu (GPU, NVMe, USB, Ag, HD Audio)
    $pciKontrol = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
        $_.InstanceId -like 'PCI\*' -and ($_.Class -in 'Display','SCSIAdapter','USB','Net' -or $_.FriendlyName -match 'Audio|Ses')
    })
    $msiKapali = @()
    foreach ($d in $pciKontrol) {
        $mp = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
        if (Test-Path -LiteralPath $mp) {
            if ((Get-ItemProperty -LiteralPath $mp -ErrorAction SilentlyContinue).MSISupported -ne 1) { $msiKapali += $d.FriendlyName }
        }
    }
    if ($msiKapali.Count -gt 0) {
        [void]$liste.Add((Yeni-SaglikMaddesi 'PCI kesme modu (MSI)' 'Uyari' ("MSI kapalı ($($msiKapali.Count)): " + (($msiKapali | Select-Object -Unique) -join ', ')) 'Oyun ve gecikme kategorisindeki MSI kartları ile paylaşımlı kesme hattından çıkarabilirsin.'))
    } elseif ($pciKontrol.Count -gt 0) {
        [void]$liste.Add((Yeni-SaglikMaddesi 'PCI kesme modu (MSI)' 'Iyi' "Tüm temel PCI aygıtları ($($pciKontrol.Count)) MSI modunda" 'GPU, NVMe, USB, ağ ve HD Audio denetleyicileri paylaşımlı IRQ hattında değil.'))
    }

    # 9. Arka plan stutter kaynaklari (Cift GameInput + SSD'de SysMain)
    $giSvc = Get-Service -Name 'GameInputRedistService' -ErrorAction SilentlyContinue
    $smSvc = Get-Service -Name 'SysMain' -ErrorAction SilentlyContinue
    $uyarilar = @()
    if ($giSvc -and $giSvc.StartType -ne 'Disabled') { $uyarilar += 'GameInputRedistService aktif' }
    if ($smSvc -and $smSvc.StartType -ne 'Disabled' -and (Test-NvmeVar)) { $uyarilar += 'NVMe üzerinde SysMain açık' }
    if ($uyarilar.Count -gt 0) {
        [void]$liste.Add((Yeni-SaglikMaddesi 'Arka plan takılma servisleri' 'Uyari' ($uyarilar -join ' · ') 'Oyun ve gecikme / Sistem kategorilerinden ilgili tekil kartlarla kapatabilirsin.'))
    } else {
        [void]$liste.Add((Yeni-SaglikMaddesi 'Arka plan takılma servisleri' 'Iyi' 'Çift GameInput ve NVMe SysMain kapalı' 'Bilinen arka plan stutter servisleri temiz.'))
    }

    # 10. Sanal bellek (Pagefile)
    $pf = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
    if ($pf.Count -eq 0) {
        [void]$liste.Add((Yeni-SaglikMaddesi 'Sanal bellek (Pagefile)' 'Kritik' 'Sayfa dosyası devre dışı görünüyor' 'Pagefile tamamen kapatıldığında modern oyunlar anlık masaüstüne atabilir (CTD); sistem yönetimli veya sabit boyut aç.'))
    } else {
        $pfMb = ($pf | Measure-Object AllocatedBaseSize -Sum).Sum
        [void]$liste.Add((Yeni-SaglikMaddesi 'Sanal bellek (Pagefile)' 'Iyi' ("Aktif ({0:N0} MB ayrılmış)" -f $pfMb) 'Sanal bellek tanımlı; oyunlarda commit bellek hatası riski düşük.'))
    }

    # 11. Bellek Butunlugu (HVCI / VBS - bilgi)
    $hvci = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -Name Enabled -ErrorAction SilentlyContinue).Enabled
    $hvciAcik = ($hvci -eq 1)
    if ($hvciAcik) {
        [void]$liste.Add((Yeni-SaglikMaddesi 'Bellek Bütünlüğü (HVCI)' 'Iyi' 'Açık (ek güvenlik aktif)' 'CPU-limitli oyunlarda %1-5 ek yük yapabilir; ancak Vanguard/FACEIT gibi bazı hile korumaları ve güvenlik için açık tutulması tercih edilir.'))
    } else {
        [void]$liste.Add((Yeni-SaglikMaddesi 'Bellek Bütünlüğü (HVCI)' 'Iyi' 'Kapalı (ek sanallaştırma yükü yok)' 'Ham oyun performansı için ek çekirdek yükü yok; hile koruması isterse Windows Güvenliği''nden açabilirsin.'))
    }

    return @($liste.ToArray())
}

# ---------------------------------------------------------------------
#  Bakim islemleri + Yeni Shader Cache Temizleyici
# ---------------------------------------------------------------------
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
    $null = Calistir-Komut 'lodctr.exe' '/r'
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

function Gecici-SaatStart([string]$Tur) { if ($Tur -eq 'Disabled') { return 'Manual' } else { return $Tur } }

function Geri-ServisDurumu([string]$Ad, [string]$Tur, [bool]$Calisiyordu, [bool]$TurDegisti) {
    if (-not $Calisiyordu) { Stop-Service -Name $Ad -Force -ErrorAction SilentlyContinue }
    if ($TurDegisti) { Set-Service -Name $Ad -StartupType $Tur -ErrorAction SilentlyContinue }
}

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
        foreach ($d in @(Get-ChildItem -LiteralPath $k -Recurse -Directory -Force -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending)) {
            if (-not (Get-ChildItem -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue)) { Remove-Item -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue }
        }
    }
    return $toplam
}

function Temizle-ShaderOnbellegi([string[]]$Klasorler = @(
    "$env:LOCALAPPDATA\D3DSCache",
    "$env:LOCALAPPDATA\NVIDIA\DXCache",
    "$env:LOCALAPPDATA\NVIDIA\GLCache",
    "$env:LOCALAPPDATA\AMD\DxCache",
    "$env:LOCALAPPDATA\AMD\GLCache"
)) {
    return (Temizle-GeciciDosyalar $Klasorler)
}

function Temizle-DnsOnbellegi {
    $r = Calistir-Komut 'ipconfig.exe' '/flushdns'
    Yaz-Log ('> DNS önbelleği temizlendi.' + $(if ($r.Kod -ne 0) { " (çıkış kodu $($r.Kod))" } else { '' })) $(if ($r.Kod -eq 0) { 'LightGreen' } else { 'Gold' })
}

# ---------------------------------------------------------------------
#  Yeni Arac 3 (v3.2): Disk Alani Rontgeni (salt okunur)
# ---------------------------------------------------------------------
function Olc-KlasorBayt([string]$Yol) {
    if (-not $Yol -or -not (Test-Path -LiteralPath $Yol -PathType Container)) { return [long]0 }
    [long]$toplam = 0
    $yigin = New-Object 'System.Collections.Generic.Stack[string]'
    $yigin.Push($Yol)
    while ($yigin.Count -gt 0) {
        $mevcut = $yigin.Pop()
        try {
            $di = New-Object System.IO.DirectoryInfo($mevcut)
            if (($di.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
            foreach ($f in $di.EnumerateFiles()) {
                try { $toplam += $f.Length } catch {}
            }
            foreach ($alt in $di.EnumerateDirectories()) {
                if (($alt.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0) { $yigin.Push($alt.FullName) }
            }
        } catch {}
    }
    return $toplam
}

function Analiz-DiskAlani([string]$Surucu = $env:SystemDrive) {
    $harf = $Surucu -replace '[:\\]', ''
    $drv = Get-PSDrive -Name $harf -ErrorAction SilentlyContinue
    $toplamGb = if ($drv) { [math]::Round(($drv.Used + $drv.Free) / 1GB, 1) } else { 0 }
    $doluGb   = if ($drv) { [math]::Round($drv.Used / 1GB, 1) } else { 0 }
    $bosGb    = if ($drv) { [math]::Round($drv.Free / 1GB, 1) } else { 0 }
    $yuzde    = if ($drv -and ($drv.Used + $drv.Free) -gt 0) { [math]::Round(100.0 * $drv.Used / ($drv.Used + $drv.Free), 1) } else { 0 }

    $onbellekAdaylari = @(
        @{ Ad = 'Kullanıcı Temp (%TEMP%)';        Yol = $env:TEMP },
        @{ Ad = 'Windows Temp';                   Yol = "$env:SystemRoot\Temp" },
        @{ Ad = 'Windows Update indirme önbelleği'; Yol = "$env:SystemRoot\SoftwareDistribution\Download" },
        @{ Ad = 'DirectX & GPU Shader önbelleği'; Yollar = @("$env:LOCALAPPDATA\D3DSCache","$env:LOCALAPPDATA\NVIDIA\DXCache","$env:LOCALAPPDATA\NVIDIA\GLCache","$env:LOCALAPPDATA\AMD\DxCache","$env:LOCALAPPDATA\AMD\GLCache") },
        @{ Ad = 'NVIDIA kurulum paketi artıkları'; Yol = "${harf}:\NVIDIA" },
        @{ Ad = 'Çökme dökümleri (CrashDumps)';   Yol = "$env:LOCALAPPDATA\CrashDumps" }
    )
    $onbellekler = foreach ($a in $onbellekAdaylari) {
        [long]$b = 0
        if ($a.Yollar) { foreach ($y in $a.Yollar) { $b += Olc-KlasorBayt $y } }
        else { $b = Olc-KlasorBayt $a.Yol }
        if ($b -ge 1MB) {
            [pscustomobject]@{ Ad = $a.Ad; Yol = $(if ($a.Yol) { $a.Yol } else { 'AppData\Local\...Cache' }); Bayt = $b; Mb = [math]::Round($b / 1MB, 1) }
        }
    }

    $adayKlasorler = @(
        "${harf}:\Program Files (x86)\Steam\steamapps\common",
        "${harf}:\Program Files\Epic Games",
        "${harf}:\Riot Games",
        "${harf}:\XboxGames",
        "$env:USERPROFILE\Downloads",
        "$env:USERPROFILE\Videos",
        "$env:USERPROFILE\Desktop",
        "$env:LOCALAPPDATA",
        "$env:APPDATA",
        "${harf}:\Program Files",
        "${harf}:\Program Files (x86)",
        "${harf}:\ProgramData"
    )
    $buyukler = foreach ($y in ($adayKlasorler | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $y -PathType Container)) { continue }
        $b = Olc-KlasorBayt $y
        if ($b -ge 500MB) {
            [pscustomobject]@{ Yol = $y; Bayt = $b; Gb = [math]::Round($b / 1GB, 2) }
        }
    }

    [pscustomobject]@{
        Surucu      = "${harf}:"
        ToplamGb    = $toplamGb; DoluGb = $doluGb; BosGb = $bosGb; Yuzde = $yuzde
        Onbellekler = @($onbellekler | Sort-Object Bayt -Descending)
        Buyukler    = @($buyukler | Sort-Object Bayt -Descending | Select-Object -First 8)
    }
}

# ---------------------------------------------------------------------
#  Yeni Arac 4 (v3.3): Surucu Deposu (DriverStore) Tarayici & Temizleyici
# ---------------------------------------------------------------------
function Coz-SurucuSurum([string]$Metin) {
    if ([string]::IsNullOrWhiteSpace($Metin)) { return [version]'0.0.0.0' }
    $temiz = ($Metin -replace '[^0-9.]', '').Trim('.')
    $parcalar = @($temiz -split '\.' | Where-Object { $_ -ne '' } | Select-Object -First 4)
    if ($parcalar.Count -eq 0) { return [version]'0.0.0.0' }
    while ($parcalar.Count -lt 4) { $parcalar += '0' }
    try { return [version]($parcalar -join '.') } catch { return [version]'0.0.0.0' }
}

function Sec-EskiSuruculer($Suruculer, [string[]]$AktifOemler = @()) {
    $aktifSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($a in @($AktifOemler)) {
        if (-not [string]::IsNullOrWhiteSpace($a)) { [void]$aktifSet.Add($a.Trim()) }
    }
    $zengin = foreach ($s in @($Suruculer)) {
        if (-not $s -or -not $s.Oem -or -not $s.OrigInf) { continue }
        [pscustomobject]@{
            Oem       = [string]$s.Oem
            OrigInf   = [string]$s.OrigInf
            Sinif     = [string]$s.Sinif
            Saglayici = [string]$s.Saglayici
            Surum     = [string]$s.Surum
            SurumObj  = (Coz-SurucuSurum ([string]$s.Surum))
            Tarih     = [string]$s.Tarih
            Bayt      = [long]$s.Bayt
            Mb        = [math]::Round(([long]$s.Bayt) / 1MB, 1)
            Aktif     = $aktifSet.Contains([string]$s.Oem)
        }
    }
    $eskiler = New-Object System.Collections.ArrayList
    foreach ($g in (@($zengin) | Group-Object { $_.OrigInf.ToLowerInvariant() })) {
        if ($g.Count -lt 2) { continue }
        $sirali = @($g.Group | Sort-Object @{ Expression = { $_.SurumObj }; Descending = $true },
                                           @{ Expression = { $_.Tarih }; Descending = $true },
                                           @{ Expression = { if ($_.Aktif) { 1 } else { 0 } }; Descending = $true })
        $enYeni = $sirali[0]
        for ($i = 1; $i -lt $sirali.Count; $i++) {
            $x = $sirali[$i]
            if ($x.Aktif) { continue }
            if ($x.Oem -notmatch '(?i)^oem\d+\.inf$') { continue }
            $dahaYeniVar = ($enYeni.SurumObj -gt $x.SurumObj) -or (($enYeni.SurumObj -eq $x.SurumObj) -and ($enYeni.Aktif -or ($enYeni.Tarih -gt $x.Tarih)))
            if (-not $dahaYeniVar) { continue }
            [void]$eskiler.Add([pscustomobject]@{
                Oem       = $x.Oem
                OrigInf   = $x.OrigInf
                Sinif     = $x.Sinif
                Saglayici = $x.Saglayici
                Surum     = $x.Surum
                YeniSurum = $enYeni.Surum
                YeniOem   = $enYeni.Oem
                Tarih     = $x.Tarih
                Bayt      = $x.Bayt
                Mb        = $x.Mb
            })
        }
    }
    return @($eskiler.ToArray() | Sort-Object Bayt -Descending)
}

function Tara-SurucuDeposu {
    $depoYolu = "$env:SystemRoot\System32\DriverStore\FileRepository"
    $toplamBayt = Olc-KlasorBayt $depoYolu
    $ham = @(Get-WindowsDriver -Online -All:$false -ErrorAction SilentlyContinue)
    $aktifOemler = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue |
        Where-Object { $_.InfName } | Select-Object -ExpandProperty InfName -Unique)
    $aktifSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($a in $aktifOemler) { [void]$aktifSet.Add([string]$a) }

    $suruculer = foreach ($d in $ham) {
        $origInf = if ($d.OriginalFileName) { [IO.Path]::GetFileName([string]$d.OriginalFileName) } else { '' }
        $klasor  = if ($d.OriginalFileName) { Split-Path -Path ([string]$d.OriginalFileName) -Parent } else { '' }
        $bayt = if ($klasor -and (Test-Path -LiteralPath $klasor -PathType Container)) { Olc-KlasorBayt $klasor } else { [long]0 }
        [pscustomobject]@{
            Oem       = [string]$d.Driver
            OrigInf   = $origInf
            Sinif     = [string]$d.ClassName
            Saglayici = [string]$d.ProviderName
            Surum     = [string]$d.Version
            Tarih     = if ($d.Date) { ([datetime]$d.Date).ToString('yyyy-MM-dd') } else { '' }
            Bayt      = $bayt
            Mb        = [math]::Round($bayt / 1MB, 1)
            Aktif     = $aktifSet.Contains([string]$d.Driver)
        }
    }
    $suruculer = @($suruculer)
    $eskiler = @(Sec-EskiSuruculer $suruculer $aktifOemler)
    [long]$eskiBayt = if ($eskiler.Count -gt 0) { [long](($eskiler | Measure-Object Bayt -Sum).Sum) } else { 0 }
    $enBuyukler = @($suruculer | Sort-Object Bayt -Descending | Select-Object -First 5)

    [pscustomobject]@{
        ToplamBayt  = $toplamBayt
        ToplamGb    = [math]::Round($toplamBayt / 1GB, 2)
        PaketSayisi = $suruculer.Count
        AktifSayisi = @($suruculer | Where-Object { $_.Aktif }).Count
        Eskiler     = $eskiler
        EskiSayisi  = $eskiler.Count
        EskiBayt    = $eskiBayt
        EskiMb      = [math]::Round($eskiBayt / 1MB, 1)
        EnBuyukler  = $enBuyukler
    }
}

function Temizle-EskiSuruculer([string[]]$OemAdlari) {
    $aktifOemler = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue |
        Where-Object { $_.InfName } | Select-Object -ExpandProperty InfName -Unique)
    $aktifSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($a in $aktifOemler) { [void]$aktifSet.Add([string]$a) }

    $depoYolu = "$env:SystemRoot\System32\DriverStore\FileRepository"
    $onceBayt = Olc-KlasorBayt $depoYolu
    $silinen = 0; $atlanan = 0; $basarisiz = 0
    foreach ($oem in @($OemAdlari | Where-Object { $_ } | Select-Object -Unique)) {
        $temiz = $oem.Trim()
        if ($temiz -notmatch '(?i)^oem\d+\.inf$') {
            Yaz-Log "    Atlandı (geçersiz paket adı): $temiz" 'Gold'
            $atlanan++; continue
        }
        if ($aktifSet.Contains($temiz)) {
            Yaz-Log "    Atlandı (aktif donanıma bağlı): $temiz" 'Gold'
            $atlanan++; continue
        }
        # Zorlamasiz (/force olmadan) siler: Windows cihaza bagli paketi korur
        $r = Calistir-Komut 'pnputil.exe' "/delete-driver $temiz"
        if ($r.Kod -eq 0) {
            Yaz-Log "    Silindi: $temiz" 'LightGreen'
            $silinen++
        } else {
            Yaz-Log "    Silinemedi ($temiz, kod $($r.Kod)) — kullanımda olabilir." 'Gold'
            $basarisiz++
        }
    }
    $sonraBayt = Olc-KlasorBayt $depoYolu
    [long]$acilan = [Math]::Max([long]0, ($onceBayt - $sonraBayt))
    [pscustomobject]@{ Silinen = $silinen; Atlanan = $atlanan; Basarisiz = $basarisiz; AcilanBayt = $acilan; AcilanMb = [math]::Round($acilan / 1MB, 1) }
}
