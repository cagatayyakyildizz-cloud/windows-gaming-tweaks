# Profil testi: anahtar, olusturma, kaydet/oku, suzme. Sistem ayarlarini degistirmez.
# Calistir: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Profil.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -SadeceFonksiyonlar

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }

# Anahtarlar
Dogrula ((Oge-Anahtari (Rk 'HKCU:\X' 'Y' 1)) -eq 'Reg|HKCU:\X|Y') 'Reg anahtarı'
Dogrula ((Oge-Anahtari (Sk 'DiagTrack' 4)) -eq 'Servis|DiagTrack') 'Servis anahtarı'
Dogrula ((Oge-Anahtari (Gk 'A' '\B\')) -eq 'Gorev|\B\|A') 'Görev anahtarı'
Dogrula ((Oge-Anahtari (Ok 'F')) -eq 'Ozellik|F') 'Özellik anahtarı'
Dogrula ((Oge-Anahtari @{ Tur = 'Ozel'; Kimlik = 'K'; Etiket = 'E' }) -eq 'Ozel|K') 'Özel anahtarı etikete değil kimliğe bağlı olmalı'
$ozeller = @($Gruplar | ForEach-Object { $_.Ogeler } | Where-Object { $_.Tur -eq 'Ozel' })
Dogrula (-not ($ozeller | Where-Object { -not $_.Kimlik })) "kimliği olmayan özel öğe: $(($ozeller | Where-Object { -not $_.Kimlik }).Etiket)"
$kimlikler = @($ozeller | ForEach-Object { $_.Kimlik } | Select-Object -Unique)
Dogrula ($kimlikler.Count -eq $ozeller.Count -and $kimlikler.Count -eq @($ozeller | ForEach-Object { $_.Etiket } | Select-Object -Unique).Count) 'özel kimlikler tekil olmalı'
Dogrula (-not ($kimlikler | Where-Object { $_ -cnotmatch '^[A-Za-z0-9]+$' })) 'kimlik yalnız ASCII harf/rakam olmalı'
$anahtarlar = foreach ($g in $Gruplar) { foreach ($o in $g.Ogeler) { "$($g.Id)#$(Oge-Anahtari $o)" } }
Dogrula (@($anahtarlar).Count -eq @($anahtarlar | Select-Object -Unique).Count) 'grup+anahtar tekil değil'
$tumAnahtarlar = foreach ($g in $Gruplar) { foreach ($o in $g.Ogeler) { Oge-Anahtari $o } }
Dogrula (@($tumAnahtarlar).Count -eq @($tumAnahtarlar | Select-Object -Unique).Count) 'farklı gruplarda tekrar eden ayar anahtarı var'

# Olusturma
$p = Olustur-Profil
$tik = (Al-Durum | ForEach-Object { $_.Tamam } | Measure-Object -Sum).Sum
Dogrula (@($p.Ogeler).Count -eq $tik) "profil $(@($p.Ogeler).Count) öğe, ✓ sayısı $tik"
$idler = @($Gruplar | ForEach-Object { $_.Id })
Dogrula (-not ($p.Ogeler | Where-Object { $_.Grup -notin $idler })) 'profilde bilinmeyen grup'
Dogrula (-not [string]::IsNullOrEmpty($p.Bilgisayar) -and -not [string]::IsNullOrEmpty($p.Tarih)) 'profil üst bilgisi'

# Kaydet / Oku
$dosya = Join-Path $env:TEMP 'oa-test-profil-motor.json'
Kaydet-Profil $p $dosya
$q = Oku-Profil $dosya
Dogrula (@($q.Ogeler).Count -eq @($p.Ogeler).Count) 'gidiş-dönüş öğe sayısı'
Dogrula ($q.Ogeler[0].Anahtar -eq $p.Ogeler[0].Anahtar) 'gidiş-dönüş anahtar'
Remove-Item $dosya
Dogrula ($null -eq (Oku-Profil $dosya)) 'olmayan dosya $null olmalı'
Set-Content $dosya '{bozuk' -Encoding UTF8
Dogrula ($null -eq (Oku-Profil $dosya)) 'bozuk dosya $null olmalı'
Remove-Item $dosya

# Suzme
$oyun = $Gruplar | Where-Object Id -eq 'oyun'
$guv = $Gruplar | Where-Object Id -eq 'guvenlik'
$sahte = [pscustomobject]@{ Ogeler = @(
    [pscustomobject]@{ Grup = 'oyun'; Anahtar = (Oge-Anahtari $oyun.Ogeler[0]) },
    [pscustomobject]@{ Grup = 'guvenlik'; Anahtar = (Oge-Anahtari $guv.Ogeler[0]) },
    [pscustomobject]@{ Grup = 'oyun'; Anahtar = 'Reg|HKLM:\Yok|Yok' }) }
$r = Profil-Gruplari $sahte
Dogrula (@($r.Gruplar).Count -eq 2) "süzülmüş grup sayısı $(@($r.Gruplar).Count)"
foreach ($g in $r.Gruplar) { Dogrula (@($g.Ogeler).Count -eq 1) "$($g.Id) süzülmüş öğe sayısı" }
Dogrula ($r.Atlanan -eq 1) "atlanan $($r.Atlanan)"
Dogrula (@($oyun.Ogeler).Count -gt 1) 'asıl grup değişmemeli'

# Durum
$d = Profil-Durumu $p
Dogrula ($d.Toplam -gt 0 -and $d.Tamam -eq $d.Toplam) "profil durumu $($d.Tamam)/$($d.Toplam)"

'TAMAM'
