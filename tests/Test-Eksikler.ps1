# Ag karti ve acilis zamanlayicisi gruplari, profil eksik listesi, kayit hatasi. Sistem ayari DEGISTIRMEZ:
# ag karti ve bcdedit cagrilari taklit edilir.
# Calistir: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Eksikler.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -SadeceFonksiyonlar

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }
function Grup($Id) { $Gruplar | Where-Object Id -eq $Id }
function Kategori-Idleri($Ad) { ($Kategoriler | Where-Object Ad -eq $Ad).Idler }

# --- Taklitler (once kurulur: testte gercek kart / acilis ayari asla degismesin)
$script:Yazilan = @(); $script:Bcd = @(); $script:BcdKod = 0; $script:BcdCikti = ''
function Set-NetAdapterAdvancedProperty { param($Name, $RegistryKeyword, $RegistryValue, $DisplayValue, [switch]$NoRestart, $ErrorAction) $script:Yazilan += "$Name|$RegistryKeyword|$RegistryValue" }
function Restart-NetAdapter { throw 'testte kart yeniden başlatılmamalı' }
function Calistir-Komut([string]$Exe, [string]$Argumanlar, $Kodlama = $null) { $script:Bcd += "$Exe $Argumanlar"; @{ Kod = $script:BcdKod; Cikti = $script:BcdCikti } }
function Ozellik($Anahtar, $Deger, $Gecerli = @(), $Min = $null, $Maks = $null, $Adim = $null) {
    [pscustomobject]@{ RegistryKeyword = $Anahtar; DisplayName = $Anahtar; DisplayValue = "$Deger"; RegistryValue = @("$Deger"); ValidRegistryValues = $Gecerli
                       NumericParameterMinValue = $Min; NumericParameterMaxValue = $Maks; NumericParameterStepValue = $Adim }
}

# --- Gruplar
$ak = Grup 'agkarti'; $ac = Grup 'acilis'
Dogrula ($null -ne $ak -and $null -ne $ac) 'agkarti / acilis grubu yok'
Dogrula (-not $ak.Varsayilan -and -not $ac.Varsayilan) 'yeni gruplar varsayılan seçili olmamalı'
Dogrula ((Kategori-Idleri 'Ağ') -contains 'agkarti' -and (Kategori-Idleri 'Sistem') -contains 'acilis') 'yeni grupların kategorisi'
Dogrula ((Al-Rozet 'agkarti') -eq 'tercih' -and (Al-Rozet 'acilis') -eq 'ölçülmemiş') 'yeni rozetler'
$akA = @($ak.Ogeler | ForEach-Object { Oge-Anahtari $_ })
foreach ($k in '*InterruptModeration', '*FlowControl', '*LsoV2IPv4', '*LsoV2IPv6', '*ReceiveBuffers', '*TransmitBuffers', '*WakeOnMagicPacket', '*WakeOnPattern') {
    Dogrula ($akA -ccontains "AgKarti|$k") "agkarti içinde yok: $k"
}
$acA = @($ac.Ogeler | ForEach-Object { Oge-Anahtari $_ })
Dogrula (($acA -join ',') -ceq 'Bcd|useplatformtick,Bcd|disabledynamictick,Bcd|useplatformclock') "acilis anahtarları: $($acA -join ',')"
foreach ($o in @($ak.Ogeler) + @($ac.Ogeler)) { Dogrula (-not [string]::IsNullOrEmpty((Oge-Etiketi $o))) 'etiketsiz öğe' }

# --- Kartin destekledigi hedef deger
Dogrula ((Ag-HedefDeger (Ozellik 'x' 1 @('0', '1')) 0) -eq 0) 'seçenekli ayar'
Dogrula ($null -eq (Ag-HedefDeger (Ozellik 'x' 1 @('1', '2')) 0)) '0 desteklenmiyorsa dokunulmamalı'
Dogrula ((Ag-HedefDeger (Ozellik 'x' 256 @() 80 2048 8) 2048) -eq 2048) 'sayısal ayar'
Dogrula ((Ag-HedefDeger (Ozellik 'x' 32 @() 32 128 1) 2048) -eq 128) 'kartın üst sınırı aşılmamalı'
Dogrula ((Ag-HedefDeger (Ozellik 'x' 100 @() 80 2045 8) 2048) -eq 2040) 'adıma yuvarlanmalı'
Dogrula ($null -eq (Ag-HedefDeger (Ozellik 'x' 100) 2048)) 'sınırı bilinmeyen ayara dokunulmamalı'

# --- Ag karti ogesi: kontrol / uygula / yedek
$im = $ak.Ogeler | Where-Object { $_.Ad -eq '*InterruptModeration' }
$rb = $ak.Ogeler | Where-Object { $_.Ad -eq '*ReceiveBuffers' }
function Al-AgOzellikleri { $script:SahteOzellikler }
$script:SahteOzellikler = @()
Dogrula ($null -eq (Kontrol-Oge $im)) 'desteklemeyen kart "bu bilgisayarda yok" olmalı'
$script:SahteOzellikler = @(@{ Kart = 'A'; Ozellik = (Ozellik '*InterruptModeration' 1 @('0', '1')) }, @{ Kart = 'B'; Ozellik = (Ozellik '*InterruptModeration' 0 @('0', '1')) })
Dogrula ((Kontrol-Oge $im) -eq $false) 'bir kart eksikse ○ olmalı'
$y = New-Object System.Collections.ArrayList
Dogrula ((Uygula-Oge $im $y) -eq $true) 'uygulama değişiklik bildirmeli'
Dogrula (($script:Yazilan -join ';') -eq 'A|*InterruptModeration|0') "yalnız eksik kart yazılmalı: $($script:Yazilan -join ';')"
Dogrula ($y.Count -eq 1 -and $y[0].Tur -eq 'AgOzellik' -and $y[0].Kart -eq 'A' -and $y[0].Anahtar -eq '*InterruptModeration' -and "$($y[0].RegDeger)" -eq '1') 'yedek eski değeri tutmalı'
$script:SahteOzellikler = @(@{ Kart = 'A'; Ozellik = (Ozellik '*ReceiveBuffers' 512 @() 80 2048 8) })
Dogrula ((Kontrol-Oge $rb) -eq $true) 'tampon 512 iken ✓ olmalı'
$script:Yazilan = @(); $y.Clear()
Dogrula ((Uygula-Oge $rb $y) -eq $false -and $script:Yazilan.Count -eq 0 -and $y.Count -eq 0) 'uygun ayara dokunulmamalı'
$script:SahteOzellikler = @(@{ Kart = 'A'; Ozellik = (Ozellik '*ReceiveBuffers' 2048 @() 80 2048 8) })
Dogrula ((Kontrol-Oge $rb) -eq $false) '2048 tampon 512 hedefinde ○ olmalı'
$rbEnAz = Ak '*ReceiveBuffers' 2048 'en az test' $true
$script:SahteOzellikler = @(@{ Kart = 'A'; Ozellik = (Ozellik '*ReceiveBuffers' 4096 @() 80 8192 8) })
Dogrula ((Kontrol-Oge $rbEnAz) -eq $true) 'EnAz modunda daha büyük tampon küçültülmemeli'

# --- Bir kart hata verirse digeri yine uygulanir ve bildirilir
$script:SahteOzellikler = @(@{ Kart = 'A'; Ozellik = (Ozellik '*InterruptModeration' 1 @('0', '1')) }, @{ Kart = 'BOZUK'; Ozellik = (Ozellik '*InterruptModeration' 1 @('0', '1')) })
function Set-NetAdapterAdvancedProperty { param($Name, $RegistryKeyword, $RegistryValue, $DisplayValue, [switch]$NoRestart, $ErrorAction) if ($Name -eq 'BOZUK') { throw 'kart hatası' }; $script:Yazilan += "$Name|$RegistryKeyword|$RegistryValue" }
$y.Clear(); $script:Yazilan = @()
Dogrula ((Uygula-Oge $im $y 6>$null) -eq $true -and $script:Yazilan.Count -eq 1) 'bir kartın hatası diğerini engellememeli'
Dogrula ($y.Count -eq 1 -and $y[0].Kart -eq 'A') 'yazılamayan kart yedeğe girmemeli'

# --- Kart bir kez, yedek dosyasi kaydedildikten SONRA yeniden baslatilmali
$YedekKlasoru = Join-Path $env:TEMP 'oa-test-yedekler'; Remove-Item $YedekKlasoru -Recurse -Force -ErrorAction SilentlyContinue
$script:Baslatma = @()
function Yeniden-BaslatAg { $script:Baslatma += @(Get-ChildItem $YedekKlasoru -Filter *.json -ErrorAction SilentlyContinue).Count }
$script:SahteOzellikler = @(@{ Kart = 'A'; Ozellik = (Ozellik '*InterruptModeration' 1 @('0', '1')) }, @{ Kart = 'A'; Ozellik = (Ozellik '*FlowControl' 3 @('0', '3')) })
Uygula-Gruplar @($ak) $false 6>$null
Dogrula ($script:Baslatma.Count -eq 1 -and $script:Baslatma[0] -eq 1) "yeniden başlatma: $($script:Baslatma -join ',')"
$script:SahteOzellikler = @(@{ Kart = 'A'; Ozellik = (Ozellik '*InterruptModeration' 0 @('0', '1')) }); $script:Baslatma = @()
Uygula-Gruplar @($ak) $false 6>$null
Dogrula ($script:Baslatma.Count -eq 0) 'değişiklik yokken kart yeniden başlatılmamalı'
Remove-Item $YedekKlasoru -Recurse -Force

# --- Eski "guc tasarrufu" ogesi de karti bekleyerek baslatmali (yoksa sonraki ag ayarlari sessizce atlanir)
function AgGuc-Hedefler { [pscustomobject]@{ Kart = 'A'; Ozellik = (Ozellik 'EEE' 1 @('0', '1')); KapaliDisplay = 'Off'; KapaliReg = '0'; MevcutReg = '1'; ZatenKapali = $false } }
function AgGucYonetimi-Hedefler { }
$script:Baslatma = @(); $y.Clear()
Dogrula ((& $OzelAgGuc.Uygula $y 6>$null) -eq $true -and $script:Baslatma.Count -eq 1) 'güç tasarrufu öğesi bekleyen yeniden başlatmayı kullanmalı'

# --- Acilis zamanlayicisi
$dt = $ac.Ogeler | Where-Object { $_.Ad -eq 'disabledynamictick' }
function Bcd-Durumu([string]$Cikti, [int]$Kod = 0) { $script:BcdCikti = $Cikti; $script:BcdKod = $Kod; Sifirla-Onbellek; Kontrol-Oge $dt }
Dogrula ((Bcd-Durumu "identifier              {current}`r`ndisabledynamictick      Yes`r`n") -eq $false) 'Yes iken ○ olmalı'
Dogrula ((Bcd-Durumu "identifier              {current}`r`ndisabledynamictick      Evet`r`n") -eq $false) 'Türkçe Evet iken ○ olmalı'
Dogrula ((Bcd-Durumu "identifier              {current}`r`ndisabledynamictick      No`r`n") -eq $true) 'No iken ✓ olmalı'
Dogrula ((Bcd-Durumu "identifier              {current}`r`n") -eq $true) 'kayıt yokken ✓ olmalı'
Dogrula ($null -eq (Bcd-Durumu 'Access is denied.' 1)) 'bcdedit okunamazsa bilinmiyor olmalı'
[void](Bcd-Durumu "identifier              {current}`r`ndisabledynamictick      Yes`r`n"); $script:Bcd = @(); $y.Clear()
Dogrula ((Uygula-Oge $dt $y) -eq $true) 'açılış ayarı uygulanmalı'
Dogrula ($script:Bcd -contains 'bcdedit.exe /deletevalue {current} disabledynamictick') "bcdedit çağrısı: $($script:Bcd -join ';')"
Dogrula ($y.Count -eq 1 -and $y[0].Tur -eq 'Bcd' -and $y[0].Ad -eq 'disabledynamictick') 'açılış yedeği'
$dosya = Join-Path $env:TEMP 'oa-test-bcd.json'
@{ Tarih = 'x'; Kayitlar = @(@{ Tur = 'Bcd'; Ad = 'disabledynamictick' }, @{ Tur = 'Bcd'; Ad = 'safeboot' }) } | ConvertTo-Json -Depth 4 | Set-Content $dosya -Encoding UTF8
$script:Bcd = @(); GeriAl-Yedek $dosya 6>$null; Remove-Item $dosya
Dogrula ($script:Bcd -contains 'bcdedit.exe /set {current} disabledynamictick yes') 'geri al eski açılış ayarını yazmalı'
Dogrula (-not ($script:Bcd -match 'safeboot')) 'yedekteki tanınmayan açılış ayarı yazılmamalı'

# --- Profil: eksiklerin ve atlananlarin adi
$durum = @{ gorev = [pscustomobject]@{ Id = 'gorev'; Ad = 'Görevler'; Ogeler = @([pscustomobject]@{ Etiket = 'Görev: A'; Anahtar = 'Gorev|\|A'; Durum = $false }, [pscustomobject]@{ Etiket = 'Görev: B'; Anahtar = 'Gorev|\|B'; Durum = $true }) } }
$pr = [pscustomobject]@{ Ogeler = @([pscustomobject]@{ Grup = 'gorev'; Anahtar = 'Gorev|\|A' }, [pscustomobject]@{ Grup = 'gorev'; Anahtar = 'Gorev|\|B' }, [pscustomobject]@{ Grup = 'gorev'; Anahtar = 'Gorev|\|YOK' }) }
$ek = @(Profil-Eksikleri $pr $durum)
Dogrula ($ek.Count -eq 1 -and $ek[0] -eq 'Görevler → Görev: A') "eksik listesi: $($ek -join ';')"
$r = Profil-Gruplari $pr
Dogrula ($r.Atlanan -eq 3 -and @($r.AtlananAdlar) -contains 'gorev: Gorev|\|YOK') "atlanan adlar: $($r.AtlananAdlar -join ';')"

# --- Profil kaydi basarisizsa basari bildirilmemeli, eski dosya bozulmamali
$script:Satirlar = @(); $script:LogYazici = { param($m, $r) $script:Satirlar += $m }
function Olustur-Profil { $pr }
Dogrula ((Yenile-Profil (Join-Path $env:TEMP 'oa-olmayan-klasor\p.json')) -eq $false) 'kayıt hatası bildirilmeli'
Dogrula (($script:Satirlar -join ' ') -like '*kaydedilemedi*' -and ($script:Satirlar -join ' ') -notlike '*Profil kaydedildi*') "günlük: $($script:Satirlar -join ' ')"
$hedef = Join-Path $env:TEMP 'oa-test-yenile.json'; $script:Satirlar = @()
Dogrula ((Yenile-Profil $hedef) -eq $true -and @((Oku-Profil $hedef).Ogeler).Count -eq 3) 'başarılı kayıt'
Dogrula (($script:Satirlar -join ' ') -like '*Profil kaydedildi: 3 ayar*' -and -not (Test-Path "$hedef.tmp")) 'başarı günlüğü / geçici dosya'
Remove-Item $hedef; $script:LogYazici = $null

'TAMAM'
