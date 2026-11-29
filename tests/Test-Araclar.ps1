# Araclar testi: GoodbyeDPI cozumleme, DNS onerisi, bakim yardimcilari. Ayar degistirmez.
# Calistir: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Araclar.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -SadeceFonksiyonlar

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }

# Aday listeleri
Dogrula (@($DnsAdaylariGdpi).Count -eq 5) 'GoodbyeDPI aday sayısı 5 olmalı'
Dogrula (@($DnsAdaylariNormal).Count -eq 5) 'normal aday sayısı 5 olmalı'
$yandex = $DnsAdaylariGdpi | Where-Object Adres -eq '77.88.8.8'
$adguard = $DnsAdaylariGdpi | Where-Object Adres -eq '94.140.14.14'
Dogrula ($yandex.Port -eq 1253 -and $adguard.Port -eq 5353) 'aday portları'
Dogrula ($adguard.V6Adres -eq '2a10:50c0::ad1:ff' -and $adguard.V6Port -eq 5353) 'AdGuard IPv6'
Dogrula ($adguard.Not -like '*reklam*') 'AdGuard notu'
Dogrula (-not ($DnsAdaylariNormal | Where-Object { $_.Port -ne 53 })) 'normal adaylar 53 olmalı'

# GoodbyeDPI cozumleme
$k = 'goodbyedpi.exe  -5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253 --blacklist ..\russia-blacklist.txt'
$c = Coz-GoodbyeDpi $k
Dogrula ($c.DnsAdres -eq '77.88.8.8' -and $c.DnsPort -eq 1253) "çözümleme: $($c.DnsAdres):$($c.DnsPort)"
Dogrula ($c.V6Adres -eq '2a02:6b8::feed:0ff' -and $c.V6Port -eq 1253) 'v6 çözümleme'
Dogrula ($null -eq (Coz-GoodbyeDpi 'goodbyedpi.exe -4 --set-ttl 5').DnsAdres) 'dns-addr yokken null olmalı'

# Oneri komutu
$yeni = Yeni-GdpiKomutu $k $adguard
Dogrula ($yeni -like '*--dns-addr 94.140.14.14 --dns-port 5353*') "yeni komut: $yeni"
Dogrula ($yeni -like '*--dnsv6-addr 2a10:50c0::ad1:ff --dnsv6-port 5353*') "yeni komut v6: $yeni"
Dogrula ($yeni -notlike '*77.88.8.8*' -and $yeni -notlike '*2a02:6b8*') 'eski adres kalmamalı'
Dogrula ($yeni -like '*-5 --set-ttl 5*' -and $yeni -like '*--blacklist ..\russia-blacklist.txt*') 'diğer argümanlar korunmalı'
$v4 = Yeni-GdpiKomutu 'goodbyedpi.exe -5 --dns-addr 77.88.8.8 --dns-port 1253' $adguard
Dogrula ($v4 -notlike '*dnsv6*') "v6 yokken eklenmemeli: $v4"

# En hizli
$s = @([pscustomobject]@{ Ad = 'Yandex'; Adres = '77.88.8.8'; Port = 1253; Ms = 78 },
       [pscustomobject]@{ Ad = 'AdGuard'; Adres = '94.140.14.14'; Port = 5353; Ms = 5 },
       [pscustomobject]@{ Ad = 'Yok'; Adres = '1.2.3.4'; Port = 5353; Ms = $null })
Dogrula ((Sec-EnHizli $s).Ms -eq 5) 'en hızlı 5 ms olmalı'
$hepsiYok = @($s | ForEach-Object { [pscustomobject]@{ Ad = $_.Ad; Adres = $_.Adres; Port = $_.Port; Ms = $null } })
Dogrula ($null -eq (Sec-EnHizli $hepsiYok)) 'hepsi yanıtsızken null olmalı'

# Oneri
$gdpi = @{ Calisiyor = $true; KomutSatiri = $k; Klasor = 'C:\x'; CmdDosyasi = '3_turkiye_dnsredir.cmd' }
$o = Al-DnsOneri $s $gdpi '77.88.8.8'
Dogrula ($o.Komut -like '*94.140.14.14*') "öneri komutu: $($o.Komut)"
Dogrula ($o.Metin -like '*AdGuard*' -and $o.Metin -like '*3_turkiye_dnsredir.cmd*') "öneri metni: $($o.Metin)"
$gdpi.CmdDosyasi = $null
Dogrula ((Al-DnsOneri $s $gdpi '77.88.8.8').Metin -like '*başlattığın .cmd dosyasında*') 'cmd bulunamayınca genel ifade'
$zaten = Al-DnsOneri $s $gdpi '94.140.14.14'
Dogrula ($null -eq $zaten.Komut -and $zaten.Metin -like '*zaten en hızlısını*') "zaten en hızlı: $($zaten.Metin)"
Dogrula ((Al-DnsOneri $hepsiYok $gdpi '77.88.8.8').Metin -like '*ölçüm yapılamadı*') 'ölçüm yapılamadı'
$normal = Al-DnsOneri $s @{ Calisiyor = $false } '8.8.8.8'
Dogrula ($null -eq $normal.Komut -and $normal.Metin -like '*AdGuard*') "normal mod önerisi: $($normal.Metin)"

# Uygulama modlari
$gdpi.CmdDosyasi = '3_turkiye_dnsredir.cmd'
$og = Al-DnsOneri $s $gdpi '77.88.8.8'
Dogrula ($og.Mod -eq 'gdpi' -and $og.Aday.Adres -eq '94.140.14.14' -and $og.Aday.V6Adres) "gdpi uygulama modu: $($og.Mod)"
$gdpi.CmdDosyasi = $null
Dogrula ($null -eq (Al-DnsOneri $s $gdpi '77.88.8.8').Mod) 'cmd yokken otomatik uygulama olmamalı'
Dogrula ($null -eq $zaten.Mod) 'zaten en hızlıyken uygulama olmamalı'
$s53 = @([pscustomobject]@{ Ad = 'Google'; Adres = '8.8.8.8'; Port = 53; Ms = 30 },
         [pscustomobject]@{ Ad = 'Cloudflare'; Adres = '1.1.1.1'; Port = 53; Ms = 9 },
         [pscustomobject]@{ Ad = 'Quad9'; Adres = '9.9.9.9'; Port = 53; Ms = $null })
$ow = Al-DnsOneri $s53 @{ Calisiyor = $false } '192.168.1.1'
Dogrula ($ow.Mod -eq 'windows' -and ($ow.Sunucular -join ',') -eq '1.1.1.1,8.8.8.8') "windows sunucuları: $($ow.Sunucular -join ',')"
$tek = Al-DnsOneri @($s53[1]) @{ Calisiyor = $false } '192.168.1.1'
Dogrula ($tek.Mod -eq 'windows' -and @($tek.Sunucular).Count -eq 1) 'tek yanıt verende tek sunucu'

$yakin = @([pscustomobject]@{ Ad = 'Quad9'; Adres = '9.9.9.9'; Port = 9953; Ms = 2 },
           [pscustomobject]@{ Ad = 'AdGuard filtresiz'; Adres = '94.140.14.140'; Port = 5353; Ms = 4 })
$gdpi.CmdDosyasi = '3_turkiye_dnsredir.cmd'
$yo = Al-DnsOneri $yakin $gdpi '94.140.14.140'
Dogrula ($null -eq $yo.Mod -and $yo.Metin -like '*ölçüm hatası*') "küçük farkta değişiklik önerilmemeli: $($yo.Metin)"
$gdpi.CmdDosyasi = $null

# Durum metni: asil kullanilan ve Windows'ta gorunen DNS ayri yazilmali
$dm = Dns-ModMetni @{ Mod = 'gdpi'; MevcutAdres = '94.140.14.140'; MevcutPort = 5353; WindowsDns = @('1.1.1.1', '1.0.0.1') }
Dogrula ($dm -like '*AdGuard filtresiz (94.140.14.140)*' -and $dm -like '*Cloudflare (1.1.1.1, 1.0.0.1)*' -and $dm -like '*kullanılmıyor*') "gdpi durum metni: $dm"
Dogrula ((Dns-Etiketi @('192.168.1.1', '8.8.8.8', '8.8.4.4')) -eq '192.168.1.1, Google (8.8.8.8, 8.8.4.4)') 'etiket gruplama'
$dn = Dns-ModMetni @{ Mod = 'normal'; MevcutAdres = $null; MevcutPort = 53; WindowsDns = @() }
Dogrula ($dn -like '*otomatik (modem)*') "otomatik DNS metni: $dn"

# .cmd satiri degisimi
$satirlar = @('@ECHO OFF', 'PUSHD "%_arch%"', '', 'start "" goodbyedpi.exe -5 --set-ttl 5 --dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253', 'POPD')
$cs = Yeni-GdpiCmdSatirlari $satirlar $adguard
Dogrula ($cs.Degisti -and $cs.Satirlar.Count -eq 5) 'cmd değişti, satır sayısı aynı'
Dogrula ($cs.Satirlar[3] -eq 'start "" goodbyedpi.exe -5 --set-ttl 5 --dns-addr 94.140.14.14 --dns-port 5353 --dnsv6-addr 2a10:50c0::ad1:ff --dnsv6-port 5353') "cmd satırı: $($cs.Satirlar[3])"
Dogrula ($cs.Satirlar[0] -eq '@ECHO OFF' -and $cs.Satirlar[4] -eq 'POPD') 'diğer satırlar korunmalı'
Dogrula (-not (Yeni-GdpiCmdSatirlari @('start "" goodbyedpi.exe -9') $adguard).Degisti) 'dns-addr yoksa değişmemeli'
$portsuz = Degistir-GdpiDns 'goodbyedpi.exe -5 --dns-addr 77.88.8.8 --blacklist x.txt' $adguard
Dogrula ($portsuz -eq 'goodbyedpi.exe -5 --dns-addr 94.140.14.14 --dns-port 5353 --blacklist x.txt') "port eklenmeli: $portsuz"

# Canli ag (hata firlatmamali)
$ms = Sor-Dns '94.140.14.14' 5353 'www.google.com'
Dogrula ($null -eq $ms -or $ms -is [int] -or $ms -is [long]) "Sor-Dns dönüşü: $ms"
$tm = Sor-DnsTcp '1.1.1.1' 53 'www.google.com'
Dogrula ($null -eq $tm -or $tm -is [int]) "Sor-DnsTcp dönüşü: $tm"
Dogrula ($null -eq (Sor-DnsTcp '192.0.2.1' 5353 'www.google.com' 300)) 'TCP: yanıtsız sunucu null olmalı'
Dogrula ((Yonlendirilmis-Port 5354) -eq $false) 'kullanılmayan port yönlendirilmiş sayılmamalı'
# GoodbyeDPI --dns-addr ile DNS'i yonlendirirken her adrese giden sorguyu kendisi yanitlar; o zaman bu kontrol anlamsiz
if (Get-Process goodbyedpi -ErrorAction SilentlyContinue) {
    Write-Output 'ATLANDI: GoodbyeDPI çalışıyor, DNS sorgularını yanıtladığı için "yanıtsız sunucu" kontrolü yapılamaz'
} else {
    Dogrula ($null -eq (Sor-Dns '192.0.2.1' 5353 'www.google.com' 300)) 'yanıtsız sunucu null olmalı'
}

# Bakim: gecici dosya temizligi (kilitli dosya atlanir, klasor kalir)
$klasor = Join-Path $env:TEMP 'oa-temizlik-test'
Remove-Item $klasor -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Path (Join-Path $klasor 'alt') -Force | Out-Null
[IO.File]::WriteAllBytes((Join-Path $klasor 'a.bin'), (New-Object byte[] 1024))
[IO.File]::WriteAllBytes((Join-Path $klasor 'b.bin'), (New-Object byte[] 2048))
[IO.File]::WriteAllBytes((Join-Path $klasor 'alt\c.bin'), (New-Object byte[] 512))
$kilit = [IO.File]::Open((Join-Path $klasor 'b.bin'), 'Open', 'Read', 'None')
try {
    $silinen = Temizle-GeciciDosyalar @($klasor)
    Dogrula ($silinen -eq 1536) "silinen bayt $silinen, 1536 bekleniyordu"
    Dogrula (Test-Path (Join-Path $klasor 'b.bin')) 'kilitli dosya kalmalı'
    Dogrula (-not (Test-Path (Join-Path $klasor 'a.bin')) -and -not (Test-Path (Join-Path $klasor 'alt\c.bin'))) 'kilitsiz dosyalar silinmeli'
    Dogrula (Test-Path $klasor) 'klasörün kendisi kalmalı'
} finally { $kilit.Close(); Remove-Item $klasor -Recurse -Force -ErrorAction SilentlyContinue }
Dogrula ((Temizle-GeciciDosyalar @((Join-Path $env:TEMP 'oa-olmayan-klasor'))) -eq 0) 'olmayan klasör 0 döndürmeli'

# Bakim: saat servisi yardimcilari (servis baslatilmaz)
# Baslangic turu SCM uzerinden (Get-Service/Set-Service) okunup yazilmali; kayit defterine dogrudan yazilmamali
Dogrula ((Gecici-SaatStart 'Disabled') -eq 'Manual' -and (Gecici-SaatStart 'Manual') -eq 'Manual' -and (Gecici-SaatStart 'Automatic') -eq 'Automatic') 'Gecici-SaatStart'
Dogrula ((Al-ServisDurumu 'w32time').BaslangicTuru -in 'Automatic', 'Manual', 'Disabled') "w32time başlangıç türü: $((Al-ServisDurumu 'w32time').BaslangicTuru)"
foreach ($f in 'Esitle-Saat', 'Geri-ServisDurumu') {
    Dogrula ((Get-Command $f).Definition -notmatch 'Set-ItemProperty') "$f kayıt defterine doğrudan yazmamalı"
    Dogrula ((Get-Command $f).Definition -match 'Set-Service') "$f Set-Service kullanmalı"
}

# Saat esitleme: ilk deneme basarisizsa bir kez yeniden dener (komutlar taklit edilir)
$script:SaatCagri = @()
function Calistir-Komut([string]$Exe, [string]$Argumanlar, $Kodlama = $null) { $script:SaatCagri += $Argumanlar; if ($script:SaatCagri.Count -eq 1) { @{ Kod = 1; Cikti = 'no time data was available' } } else { @{ Kod = 0; Cikti = 'ok' } } }
function Start-Sleep { param([int]$Seconds) }
$sr = Senkronize-Saat
Dogrula ($sr.Kod -eq 0 -and $script:SaatCagri.Count -eq 2) "yeniden deneme: kod $($sr.Kod), çağrı $($script:SaatCagri.Count)"
Dogrula ($script:SaatCagri[1] -like '*rediscover*') "ikinci deneme: $($script:SaatCagri[1])"
$script:SaatCagri = @('dolu')
Dogrula ((Senkronize-Saat).Kod -eq 0 -and $script:SaatCagri.Count -eq 2) 'ilk deneme başarılıysa tekrar denememeli'
Remove-Item function:Calistir-Komut, function:Start-Sleep
. $betik -SadeceFonksiyonlar

# DNS yaniti: hata kodu (REFUSED/SERVFAIL) veya sorgu bayragi tasiyan yanit basari sayilmamali
Dogrula (Gecerli-DnsYaniti ([byte[]](0x12, 0x34, 0x81, 0x80)) 0x1234) 'NOERROR yanıt geçerli olmalı'
Dogrula (-not (Gecerli-DnsYaniti ([byte[]](0x12, 0x34, 0x81, 0x85)) 0x1234)) 'REFUSED geçersiz olmalı'
Dogrula (-not (Gecerli-DnsYaniti ([byte[]](0x12, 0x34, 0x81, 0x82)) 0x1234)) 'SERVFAIL geçersiz olmalı'
Dogrula (-not (Gecerli-DnsYaniti ([byte[]](0x12, 0x34, 0x01, 0x00)) 0x1234)) 'yanıt bayrağı olmayan paket geçersiz olmalı'
Dogrula (-not (Gecerli-DnsYaniti ([byte[]](0x12, 0x35, 0x81, 0x80)) 0x1234)) 'kimliği uyuşmayan geçersiz olmalı'
Dogrula (-not (Gecerli-DnsYaniti ([byte[]](0x12)) 0x1234)) 'kısa paket geçersiz olmalı'
foreach ($f in 'Onar-SistemDosyalari', 'Onar-PerfSayaclari', 'Esitle-Saat', 'Geri-ServisDurumu', 'Temizle-DnsOnbellegi') {
    Dogrula ($null -ne (Get-Command $f -ErrorAction SilentlyContinue)) "$f tanımlı değil"
}

'TAMAM'
