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

# Canli ag (hata firlatmamali)
$ms = Sor-Dns '94.140.14.14' 5353 'www.google.com'
Dogrula ($null -eq $ms -or $ms -is [int] -or $ms -is [long]) "Sor-Dns dönüşü: $ms"
Dogrula ($null -eq (Sor-Dns '192.0.2.1' 5353 'www.google.com' 300)) 'yanıtsız sunucu null olmalı'

'TAMAM'
