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
Dogrula ($kab.Children.Count -eq 9) "Ağ: $($kab.Children.Count) kart"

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

# Benim ayarlarim sayfasi
foreach ($a in 'ProfilGirisi','ProfilSayfasi','ProfilBilgi','ProfilDurum','ProfilGrupOzeti','BtnProfilUygula','BtnProfilYenile','SecimDugmeleri','AyrintiPaneli') {
    Dogrula ($null -ne $pencere.FindName($a)) "$a bulunamadı"
}
function Gorunur($ad) { $pencere.FindName($ad).Visibility -eq 'Visible' }
$ProfilDosyasi = Join-Path $env:TEMP 'oa-test-profil.json'
Remove-Item $ProfilDosyasi -ErrorAction SilentlyContinue
Goster-ProfilSayfasi
Dogrula (Gorunur 'ProfilSayfasi') 'profil sayfası görünmeli'
Dogrula (-not (Gorunur 'KartKaydirici') -and -not (Gorunur 'AyrintiPaneli')) 'kartlar ve ayrıntı gizlenmeli'
Dogrula (-not (Gorunur 'BtnProfilUygula')) 'profil yokken uygula gizli olmalı'
Dogrula ($pencere.FindName('BtnProfilYenile').Content -eq 'Bu bilgisayardan profil oluştur') "yenile metni: $($pencere.FindName('BtnProfilYenile').Content)"
Dogrula ($pencere.FindName('ProfilBilgi').Text -eq 'Profil bulunamadı') "profil bilgisi: $($pencere.FindName('ProfilBilgi').Text)"
Dogrula (-not (Gorunur 'SecimDugmeleri') -and -not (Gorunur 'BtnUygula')) 'seçim butonları gizlenmeli'
Dogrula ((Gorunur 'BtnGeriAl') -and (Gorunur 'ChkGeriYukleme')) 'Geri al ve geri yükleme kutusu görünmeli'
Set-Content $ProfilDosyasi '{bozuk' -Encoding UTF8
Guncelle-ProfilSayfasi
Dogrula ($pencere.FindName('ProfilBilgi').Text -eq 'Profil okunamadı') 'bozuk profil metni'

$oyunGrubu = $Gruplar | Where-Object Id -eq 'oyun'
Kaydet-Profil ([pscustomobject]@{ Surum = '1.1'; Tarih = '2026-11-21 10:00'; Bilgisayar = 'TEST-PC'; Ogeler = @(
    [pscustomobject]@{ Grup = 'oyun'; Anahtar = (Oge-Anahtari $oyunGrubu.Ogeler[0]) },
    [pscustomobject]@{ Grup = 'oyun'; Anahtar = (Oge-Anahtari $oyunGrubu.Ogeler[1]) }) }) $ProfilDosyasi
Guncelle-ProfilSayfasi
Dogrula (Gorunur 'BtnProfilUygula') 'profil varken uygula görünmeli'
Dogrula ($pencere.FindName('ProfilBilgi').Text -like '*2 ayar*') "profil bilgisi: $($pencere.FindName('ProfilBilgi').Text)"
Dogrula ($pencere.FindName('ProfilGrupOzeti').Text -like '*Oyun ayarları*2*') "grup özeti: $($pencere.FindName('ProfilGrupOzeti').Text)"
Dogrula ($pencere.FindName('BtnProfilYenile').Content -eq 'Bu bilgisayardan profili yenile') 'yenile metni'

Kaydet-Profil ([pscustomobject]@{ Surum = '1.1'; Tarih = 'x'; Bilgisayar = 'TEST-PC'; Ogeler = @() }) $ProfilDosyasi
Guncelle-ProfilSayfasi
$pencere.FindName('BtnProfilUygula').RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent)))
Dogrula ($null -eq $script:AktifIslem) 'boş profil iş başlatmamalı'
Remove-Item $ProfilDosyasi

Goster-Kartlar
Dogrula (-not (Gorunur 'ProfilSayfasi')) 'profil sayfası gizlenmeli'
Dogrula ((Gorunur 'SecimDugmeleri') -and (Gorunur 'BtnUygula') -and (Gorunur 'KartKaydirici')) 'kart görünümü geri gelmeli'

# Araclar sayfasi
foreach ($a in 'AraclarGirisi','AraclarSayfasi','DnsModMetni','DnsSonucListesi','DnsOneriMetni','DnsOneriKomutu','BtnDnsOlc','BtnDnsKopyala',
               'BtnOnarSistem','BtnOnarPerf','BtnSaat','BtnTemizleGecici','BtnDnsOnbellek') {
    Dogrula ($null -ne $pencere.FindName($a)) "$a bulunamadı"
}
Goster-AraclarSayfasi
Dogrula (Gorunur 'AraclarSayfasi') 'araçlar sayfası görünmeli'
foreach ($a in 'ProfilSayfasi','KartKaydirici','AyrintiPaneli','SecimDugmeleri','BtnUygula') { Dogrula (-not (Gorunur $a)) "araçlar sayfasında $a gizli olmalı" }
Dogrula (Gorunur 'BtnGeriAl') 'Geri al görünmeli'
$sahteSonuc = @([pscustomobject]@{ Ad = 'AdGuard'; Adres = '94.140.14.14'; Port = 5353; Ms = 5; Not = 'reklam ve izleyici engeller' },
                [pscustomobject]@{ Ad = 'Yandex'; Adres = '77.88.8.8'; Port = 1253; Ms = 78; Not = '' },
                [pscustomobject]@{ Ad = 'Quad9'; Adres = '9.9.9.9'; Port = 9953; Ms = $null; Not = '' })
Ciz-DnsSonuclari $sahteSonuc '77.88.8.8'
$dl = $pencere.FindName('DnsSonucListesi')
Dogrula ($dl.Children.Count -eq 3) "DNS satır sayısı $($dl.Children.Count)"
function Tum-Metin($el) { if ($el -is [Windows.Controls.TextBlock]) { return $el.Text }; $t = @(); if ($el.Child) { $t += Tum-Metin $el.Child }; if ($el.Children) { foreach ($c in $el.Children) { $t += Tum-Metin $c } }; return ($t -join ' ') }
Dogrula ((Tum-Metin $dl.Children[2]) -like '*yanıt yok*') "yanıtsız satır: $(Tum-Metin $dl.Children[2])"
Dogrula ((Tum-Metin $dl.Children[1]) -like '*şu an*') "mevcut satır: $(Tum-Metin $dl.Children[1])"
$pencere.FindName('DnsOneriKomutu').Text = ''
Guncelle-DnsKopyala
Dogrula (-not (Gorunur 'BtnDnsKopyala')) 'komut yokken Kopyala gizli olmalı'
$pencere.FindName('DnsOneriKomutu').Text = 'goodbyedpi.exe -5'
Guncelle-DnsKopyala
Dogrula (Gorunur 'BtnDnsKopyala') 'komut varken Kopyala görünmeli'
Goster-ProfilSayfasi
Dogrula (-not (Gorunur 'AraclarSayfasi') -and (Gorunur 'ProfilSayfasi')) 'profil sayfasına geçiş'
Goster-AraclarSayfasi
Goster-Kartlar
Dogrula (-not (Gorunur 'AraclarSayfasi') -and -not (Gorunur 'ProfilSayfasi') -and (Gorunur 'KartKaydirici')) 'kartlara dönüş'

# Varsayilan boyut kucuk ekrana sigmali (1366x768 %125 ~ 1093x582 kullanilabilir alan)
$alan = New-Object Windows.Rect(0, 0, 1093, 582)
Sigdir-Pencere $alan
Dogrula ($pencere.Width -le 1093 -and $pencere.Height -le 582) "pencere sığmadı: $($pencere.Width)x$($pencere.Height)"
Dogrula ($pencere.Left -ge 0 -and $pencere.Top -ge 0) "pencere ekran dışında: $($pencere.Left),$($pencere.Top)"
Dogrula ($pencere.Width -ge $pencere.MinWidth -or $pencere.Width -eq 1093) 'genişlik alt sınır'
$pencere.Width = 1180; $pencere.Height = 760
Sigdir-Pencere (New-Object Windows.Rect(0, 0, 2560, 1400))
Dogrula ($pencere.Width -eq 1180 -and $pencere.Height -eq 760) 'büyük ekranda boyut değişmemeli'

# Kilitliyken kategori degisince yeni cizilen kartlarin anahtarlari da kilitli kalmali
Kilitle $true 'test-kilit'
Ciz-Kartlar 'Ağ'
foreach ($c in $kab.Children) {
    Dogrula (-not $c.FindName('KartAnahtar').IsEnabled) "kilitliyken kart anahtarı açık kaldı: $($c.Tag)"
}
Kilitle $false 'Hazır.'
Ciz-Kartlar 'Tümü'

# Profil sayfasi eksik ayarlari adiyla gostermeli
$eskiDurum = $script:SonDurum
$script:SonDurum = @{ oyun = [pscustomobject]@{ Id = 'oyun'; Ad = 'Oyun ayarları'; Tamam = 0; Toplam = 1; Ogeler = @([pscustomobject]@{ Etiket = 'Deneme ayarı'; Anahtar = 'Reg|X|Y'; Durum = $false }) } }
$ProfilDosyasi = Join-Path $env:TEMP 'oa-test-profil.json'
Kaydet-Profil ([pscustomobject]@{ Surum = 'x'; Tarih = 'x'; Bilgisayar = 'TEST'; Ogeler = @([pscustomobject]@{ Grup = 'oyun'; Anahtar = 'Reg|X|Y' }) }) $ProfilDosyasi
Guncelle-ProfilSayfasi
Dogrula ((Gorunur 'ProfilEksikler') -and $pencere.FindName('ProfilEksikler').Text -like '*Oyun ayarları → Deneme ayarı*') "eksik metni: $($pencere.FindName('ProfilEksikler').Text)"
$script:SonDurum['oyun'].Ogeler[0].Durum = $true
Guncelle-ProfilSayfasi
Dogrula (-not (Gorunur 'ProfilEksikler')) 'eksik yokken liste gizli olmalı'
Remove-Item $ProfilDosyasi
$script:SonDurum = $eskiDurum

# Arka plan isi baslatilamazsa pencere kilitli kalmamali ('true' salt okunur bir degisken: SetVariable hata verir)
Calistir-ArkaPlan 'bozuk' $false @{ 'true' = 1 } '1' $null
Dogrula ($null -eq $script:AktifIslem -and $BtnUygula.IsEnabled) 'başlatma hatasında kilit açılmalı'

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
