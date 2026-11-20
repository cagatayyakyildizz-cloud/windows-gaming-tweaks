# Motor testi: kategori, rozet ve Al-Durum. Hicbir ayari degistirmez.
# Calistir: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Motor.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -SadeceFonksiyonlar

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }

# Kategoriler
Dogrula ($Kategoriler.Count -eq 5) "5 kategori olmalı, $($Kategoriler.Count) var"
$adlar = @($Kategoriler | ForEach-Object { $_.Ad })
Dogrula (($adlar -join '|') -eq 'Gizlilik|Oyun ve gecikme|Ağ|Sistem|İleri ve tercihler') "kategori adları/sırası: $($adlar -join '|')"
$hepsi = @($Kategoriler | ForEach-Object { $_.Idler })
Dogrula ($hepsi.Count -eq (@($hepsi | Select-Object -Unique)).Count) 'kategorilerde tekrar eden Id var'
$fark = Compare-Object @($hepsi) @($Gruplar | ForEach-Object { $_.Id })
Dogrula (-not $fark) "kategori Id'leri gruplarla eşleşmiyor: $($fark | ForEach-Object { $_.InputObject })"

# Rozetler
Dogrula ((Al-Rozet 'gpumsi') -eq 'riskli') 'gpumsi rozeti'
Dogrula ((Al-Rozet 'ileri') -eq 'ölçülmemiş') 'ileri rozeti'
Dogrula ((Al-Rozet 'dns') -eq 'tercih') 'dns rozeti'
Dogrula ((Al-Rozet 'gorunum') -eq 'tercih') 'gorunum rozeti'
Dogrula ((Al-Rozet 'oyun') -eq '') 'oyun rozetsiz olmalı'

# Al-Durum
$d = @(Al-Durum)
Dogrula ($d.Count -eq $Gruplar.Count) "Al-Durum $($d.Count) grup döndürdü, $($Gruplar.Count) bekleniyordu"
foreach ($x in $d) {
    Dogrula ($x.Tamam -le $x.Toplam) "$($x.Id): Tamam > Toplam"
    Dogrula (@($x.Ogeler).Count -eq $x.Toplam) "$($x.Id): Ogeler sayısı Toplam'a eşit değil"
    Dogrula (@($x.Ogeler | Where-Object { $_.Durum }).Count -eq $x.Tamam) "$($x.Id): ✓ sayısı Tamam'a eşit değil"
    Dogrula (-not [string]::IsNullOrEmpty($x.Ad)) "$($x.Id): Ad boş"
}

# Toplam 0 olan grup
$bos = @{ Id = 'bos'; Ad = 'Boş'; Ogeler = @(@{ Tur = 'Ozel'; Etiket = 'x'; Kontrol = { $null }; Uygula = {} }) }
Dogrula ((Kontrol-Grup $bos).Toplam -eq 0) 'boş grup Toplam 0 olmalı'

# Kontrol tek gecis olmali: Kontrol-HepsiDurum her ogeyi bir kez kontrol eder ve durumu dondurur
$orjinal = ${function:Kontrol-Oge}
$script:Sayac = 0
function Kontrol-Oge($Oge) { $script:Sayac++; & $orjinal $Oge }
$script:LogYazici = { param($m, $r) }
$sonuc = @(Kontrol-HepsiDurum)
$ogeSayisi = ($Gruplar | ForEach-Object { @($_.Ogeler).Count } | Measure-Object -Sum).Sum
Dogrula ($script:Sayac -eq $ogeSayisi) "Kontrol-HepsiDurum $($script:Sayac) kontrol yaptı, $ogeSayisi bekleniyordu"
Dogrula ($sonuc.Count -eq $Gruplar.Count) "Kontrol-HepsiDurum $($sonuc.Count) grup döndürdü"
$script:LogYazici = $null
Set-Item function:Kontrol-Oge $orjinal

'TAMAM'
