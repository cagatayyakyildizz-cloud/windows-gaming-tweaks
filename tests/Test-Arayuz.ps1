# Arayuz testi: pencereyi gostermeden kurar ve dogrular. Hicbir ayari degistirmez.
# Calistir: powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-Arayuz.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -ArayuzTesti

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }

# Ogeler
$adlar = 'KategoriListesi','KartKabi','KartKaydirici','AyrintiBaslik','AyrintiAciklama','AyrintiOgeler','OzetMetni',
         'BtnKontrol','BtnUygula','BtnGeriAl','BtnVarsayilan','BtnTumu','BtnTemizle','ChkGeriYukleme',
         'LogKutusu','LogAlani','Ilerleme','DurumMetni'
foreach ($a in $adlar) { Dogrula ($null -ne $pencere.FindName($a)) "$a bulunamadı" }

# Kategori menusu
$k = $pencere.FindName('KategoriListesi')
Dogrula ($k.Items.Count -eq 6) "kategori sayısı $($k.Items.Count)"
Dogrula ((@($k.Items) -join '|') -eq 'Tümü|Gizlilik|Oyun ve gecikme|Ağ|Sistem|İleri ve tercihler') "kategori metinleri: $(@($k.Items) -join '|')"

# Kartlar
$kab = $pencere.FindName('KartKabi')
Ciz-Kartlar 'Tümü'
Dogrula ($kab.Children.Count -eq $Gruplar.Count) "Tümü: $($kab.Children.Count) kart"
Ciz-Kartlar 'Ağ'
Dogrula ($kab.Children.Count -eq 2) "Ağ: $($kab.Children.Count) kart"

# Durum metinleri ve ozet (sahte durum)
function Kart-Durumu($Id) { ($kab.Children | Where-Object { $_.Tag -eq $Id }).FindName('KartDurum').Text }
$script:SonDurum = @{
    gpumsi = [pscustomobject]@{ Id = 'gpumsi'; Tamam = 0; Toplam = 0; Ogeler = @() }
    oyun   = [pscustomobject]@{ Id = 'oyun'; Tamam = 3; Toplam = 3; Ogeler = @() }
    ag     = [pscustomobject]@{ Id = 'ag'; Tamam = 1; Toplam = 4; Ogeler = @() }
}
Ciz-Kartlar 'Tümü'
Dogrula ((Kart-Durumu 'gpumsi') -eq 'bu bilgisayarda yok') "gpumsi: $(Kart-Durumu 'gpumsi')"
Dogrula ((Kart-Durumu 'oyun') -eq '3/3 uygulanmış') "oyun: $(Kart-Durumu 'oyun')"
Dogrula ((Kart-Durumu 'ag') -eq '1/4 uygulanmış') "ag: $(Kart-Durumu 'ag')"
Dogrula ((Kart-Durumu 'dns') -eq 'Kontrol edilmedi') "dns: $(Kart-Durumu 'dns')"
Guncelle-Ozet
$oz = $pencere.FindName('OzetMetni').Text
Dogrula ($oz -eq '%57 uygulanmış · 3 eksik') "özet: $oz"

# Ayrinti paneli
$script:SonDurum['oyun'] = [pscustomobject]@{ Id = 'oyun'; Tamam = 1; Toplam = 2; Ogeler = @(
    [pscustomobject]@{ Etiket = 'A'; Durum = $true }, [pscustomobject]@{ Etiket = 'B'; Durum = $false }) }
Goster-Ayrinti 'oyun'
$og = $pencere.FindName('AyrintiOgeler')
Dogrula ($og.Children.Count -eq 2) "ayrıntı öğe sayısı $($og.Children.Count)"
Dogrula ($og.Children[0].Text -eq '✓  A' -and $og.Children[1].Text -eq '○  B') "ayrıntı metinleri: $($og.Children[0].Text) / $($og.Children[1].Text)"
Goster-Ayrinti 'dns'
Dogrula ($og.Children[0].Text -eq 'Kontrol edilmedi') 'durumsuz ayrıntı'

# Kucuk pencerede kartlar tasmamali
$pencere.Left = -20000; $pencere.Top = -20000; $pencere.ShowActivated = $false
$pencere.Width = 900; $pencere.Height = 600
$pencere.Show(); $pencere.UpdateLayout()
$kay = $pencere.FindName('KartKaydirici')
Dogrula ($kay.ComputedHorizontalScrollBarVisibility -ne 'Visible') 'yatay kaydırma çubuğu göründü'
foreach ($c in $kab.Children) {
    $sag = $c.TranslatePoint((New-Object Windows.Point($c.ActualWidth, 0)), $kay).X
    Dogrula ($sag -le $kay.ActualWidth + 0.5) "kart taşıyor: $($c.Tag) sağ kenar $sag > $($kay.ActualWidth)"
}
$pencere.Close()

# Varsayilan boyut kucuk ekrana sigmali (1366x768 %125 ~ 1093x582 kullanilabilir alan)
$alan = New-Object Windows.Rect(0, 0, 1093, 582)
Sigdir-Pencere $alan
Dogrula ($pencere.Width -le 1093 -and $pencere.Height -le 582) "pencere sığmadı: $($pencere.Width)x$($pencere.Height)"
Dogrula ($pencere.Left -ge 0 -and $pencere.Top -ge 0) "pencere ekran dışında: $($pencere.Left),$($pencere.Top)"
Dogrula ($pencere.Width -ge $pencere.MinWidth -or $pencere.Width -eq 1093) 'genişlik alt sınır'
$pencere.Width = 1180; $pencere.Height = 760
Sigdir-Pencere (New-Object Windows.Rect(0, 0, 2560, 1400))
Dogrula ($pencere.Width -eq 1180 -and $pencere.Height -eq 760) 'büyük ekranda boyut değişmemeli'

# Arka plan calistirma: sonuc UI is parcaciginda Bitince'ye gelmeli, kilit acilmali
$script:TestSonuc = $null
Calistir-ArkaPlan 'test' $false @{} '$ArkaPlanSonuc = Al-Durum' { param($sonuc) $script:TestSonuc = $sonuc }
Dogrula (-not $BtnUygula.IsEnabled) 'çalışırken Uygula kilitli olmalı'
Dogrula ($pencere.FindName('DurumMetni').Text -eq 'test') "durum metni: $($pencere.FindName('DurumMetni').Text)"
Dogrula ($pencere.FindName('Ilerleme').Visibility -eq 'Visible') 'ilerleme çubuğu görünmeli'
$sure = [Diagnostics.Stopwatch]::StartNew()
$cerceve = New-Object Windows.Threading.DispatcherFrame
$bekci = New-Object Windows.Threading.DispatcherTimer
$bekci.Interval = [TimeSpan]::FromMilliseconds(100)
$bekci.Add_Tick({ if ((-not $script:AktifIslem) -or $sure.Elapsed.TotalSeconds -gt 60) { $bekci.Stop(); $cerceve.Continue = $false } })
$bekci.Start()
[Windows.Threading.Dispatcher]::PushFrame($cerceve)
Dogrula ($null -ne $script:TestSonuc) 'Bitince sonuç almadı'
Dogrula (@($script:TestSonuc).Count -eq $Gruplar.Count) "arka plan sonucu $(@($script:TestSonuc).Count) grup"
Dogrula ($BtnUygula.IsEnabled) 'iş bitince kilit açılmalı'

'TAMAM'
