# OyunAyarlari WPF Arayüzü Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `OyunAyarlari.ps1` içindeki WinForms arayüzünü, onaylanan A düzenindeki (kenar menü + kartlar + ayrıntı paneli) WPF arayüzüyle değiştirmek.

**Architecture:** Ayar motoru (gruplar, `Uygula-*`, `Kontrol-*`, `GeriAl-Yedek`, `-SadeceKontrol`) değişmez. Motora yalnızca salt-okunur, yapılandırılmış durum döndüren `Al-Durum` ve kategori/rozet bilgisi eklenir. Arayüz XAML here-string olarak aynı dosyada tanımlanır, kartlar kodla üretilir (veri bağlama yok), arka plan çalıştırma mevcut runspace yapısını `DispatcherTimer` ile sürer.

**Tech Stack:** Windows PowerShell 5.1, .NET Framework 4.x WPF (PresentationFramework), XAML.

**Spec:** `docs/superpowers/specs/2026-11-21-wpf-arayuz-design.md`

## Global Constraints

- Tek dosya: `OyunAyarlari.ps1`, UTF-8 **BOM'lu**, CRLF (`.gitattributes`). Ek kurulum/bağımlılık yok.
- Windows 10/11 + Windows PowerShell 5.1 + .NET Framework 4.x.
- Motor fonksiyonlarının imzası ve davranışı değişmez; `-SadeceKontrol`, `-Detay`, `-SadeceFonksiyonlar` aynen çalışır.
- Kategoriler (sıra ve içerik sabit): **Gizlilik** (gizlilik, ekgizlilik, tarayici, servis, gorev), **Oyun ve gecikme** (oyun, guc, tcp, gpumsi), **Ağ** (ag, dns), **Sistem** (guvenlik, surucu, trim, ntfs, kullanim), **İleri ve tercihler** (gorunum, ileri); en başta **Tümü**.
- Rozetler: `riskli` → gpumsi; `ölçülmemiş` → ileri; `tercih` → gorunum, dns.
- Durum renkleri: tam = yeşil, kısmi veya hiç = sarı, uygulanacak öğe yok (Toplam 0) = gri "bu bilgisayarda yok".
- Koyu tema; arayüz metinleri Türkçe, cümle düzeni (sentence case).

## Review Focus

- **Toplam = 0 olan grup** (ör. GPU'su MSI anahtarı olmayan bilgisayarda gpumsi): kart gri "bu bilgisayarda yok" göstermeli, yüzde hesabına katılmamalı → Task 1 testi.
- **İşlem sürerken pencereyi kapatma:** Uygula/Geri Al sırasında kapatma engellenip uyarı vermeli, Kontrol sırasında kapanabilmeli → Task 3 elle doğrulama adımı.
- **Yüksek DPI / küçük pencere:** 1280×720 ve %150 ölçekte kartlar taşmadan sarmalı (WrapPanel + ScrollViewer) → Task 2 testi pencereyi 900×600'e küçültüp kart kabının yatay kaydırma göstermediğini doğrular.
- **Yönetici değilken açma:** WPF MessageBox ile uyarıp çıkmalı → Task 2'de korunur.
- **Türkçe karakterler XAML'de:** "Ağ", "İleri", "Tümü" bozulmadan görünmeli (BOM) → Task 2 testi başlıkları okur.

---

### Task 1: Motora kategori, rozet ve yapılandırılmış durum ekle

**Files:**
- Modify: `OyunAyarlari.ps1` (`$Gruplar` tanımından sonra, `Kontrol-Grup` yanına; arayüz bölümünden önce)
- Create: `tests/Test-Motor.ps1`

**Interfaces:**
- Produces:
  - `$Kategoriler` — sıralı dizi: `@{ Ad = 'Gizlilik'; Idler = @('gizlilik','ekgizlilik','tarayici','servis','gorev') }` … (Global Constraints'teki 5 kategori, bu sırayla).
  - `Al-Rozet([string]$Id) -> [string]` — `'riskli' | 'ölçülmemiş' | 'tercih' | ''`.
  - `Al-Durum() -> [object[]]` — her grup için `[pscustomobject]@{ Id; Ad; Tamam; Toplam; Ogeler = @([pscustomobject]@{ Etiket; Durum }) }`; `Durum` = `$true` (uygulanmış) / `$false` (eksik); `Kontrol-Oge` `$null` dönen öğeler listeye girmez. Başta ve sonda `Sifirla-Onbellek` çağırır, log yazmaz, hiçbir şey değiştirmez.

- [ ] **Step 1: Testi yaz** — `tests/Test-Motor.ps1`: betiği `-SadeceFonksiyonlar` ile dot-source eder ve şunları `throw` ile doğrular:
  - `$Kategoriler.Count -eq 5`; kategorilerdeki tüm Id'lerin birleşimi, `$Gruplar.Id` kümesine **eşit** (eksik/fazla yok, tekrar yok).
  - `Al-Rozet 'gpumsi' -eq 'riskli'`, `Al-Rozet 'ileri' -eq 'ölçülmemiş'`, `Al-Rozet 'dns' -eq 'tercih'`, `Al-Rozet 'oyun' -eq ''`.
  - `$d = Al-Durum`: `$d.Count -eq $Gruplar.Count`; her `$x.Tamam -le $x.Toplam`; her `$x.Ogeler.Count -eq $x.Toplam`; `($x.Ogeler | ? Durum).Count -eq $x.Tamam`.
  - Toplam 0 durumu: sahte bir grup `@{ Id='bos'; Ad='Boş'; Ogeler=@(@{ Tur='Ozel'; Etiket='x'; Kontrol={ $null }; Uygula={} }) }` için `Kontrol-Grup` → `Toplam -eq 0`.
  - Sonunda `'TAMAM'` yazar.
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Motor.ps1` → `$Kategoriler` tanımsız hatası.
- [ ] **Step 3: `$Kategoriler`, `Al-Rozet`, `Al-Durum`'u ekle** — `Al-Durum`, `Kontrol-Oge` ve `Oge-Etiketi`'ni kullanır; `Kontrol-Grup`'u değiştirmez.
- [ ] **Step 4: Çalıştır, geçtiğini gör** — aynı komut → `TAMAM`. Ayrıca `-SadeceKontrol -Detay` çıktısı öncekiyle aynı (18 grup satırı, aynı sayılar).
- [ ] **Step 5: Commit** — `git add OyunAyarlari.ps1 tests/Test-Motor.ps1` · `git commit -m "Motor: kategori, rozet ve yapilandirilmis durum (Al-Durum)"`

---

### Task 2: WPF penceresini ve kart/ayrıntı çizimini kur (WinForms'u kaldır)

**Files:**
- Modify: `OyunAyarlari.ps1` — `# Arayuz` bölümü (şu an ~887–1063 satırları: WinForms kontrol oluşturma) tamamen WPF ile değişir.
- Create: `tests/Test-Arayuz.ps1`

**Interfaces:**
- Consumes: Task 1'deki `$Kategoriler`, `Al-Rozet`, `Al-Durum` çıktısının şekli.
- Produces (Task 3 kullanır):
  - `$pencere` (Window) ve `x:Name` ile bulunan öğeler: `KategoriListesi` (ListBox), `KartKabi` (WrapPanel, bir ScrollViewer içinde), `AyrintiBaslik`, `AyrintiAciklama`, `AyrintiOgeler` (StackPanel), `OzetMetni` (TextBlock), `BtnKontrol`, `BtnUygula`, `BtnGeriAl`, `BtnVarsayilan`, `BtnTumu`, `BtnTemizle`, `ChkGeriYukleme`, `LogKutusu` (RichTextBox), `LogAlani` (Expander), `Ilerleme` (ProgressBar, IsIndeterminate), `DurumMetni`.
  - `$script:Secili` — `[hashtable]` Id → `[bool]` (seçim durumu; başlangıç `Varsayilan`).
  - `$script:SonDurum` — Id → `Al-Durum` öğesi (yoksa `$null`).
  - `Ciz-Kartlar([string]$KategoriAdi)` — `Tümü` veya kategori adı; kartları `KartKabi`'ye yeniden üretir. Kart: başlık, ToggleButton anahtar (`$script:Secili`'yi günceller), `Aciklama`'nın ilk cümlesi (en çok 70 karakter), durum satırı (renk kuralları), rozet. Karta tıklamak `Goster-Ayrinti`'yi çağırır.
  - `Goster-Ayrinti([string]$Id)` — başlık, tam açıklama, `SonDurum.Ogeler` → her biri `✓`/`○` + `Etiket`; durum yoksa "Kontrol edilmedi".
  - `Guncelle-Ozet()` — Toplam>0 gruplardan `%{Σtamam/Σtoplam}` (tam sayıya yuvarla) ve eksik öğe sayısı; durum yoksa "Durum kontrol ediliyor…".
  - `Yaz-Log` arayüz tarafı: `LogKutusu`'na renkli satır ekler (motordaki `Yaz-Log`'un arayüz kolunu bu yapar; arka plandan gelenler kuyruk üzerinden).
  - Anahtar `-ArayuzTesti`: pencereyi oluşturur, `Ciz-Kartlar 'Tümü'` çağırır, `ShowDialog` yapmadan test için `$pencere`'yi döndürür (veya `$script:` değişkeninde bırakır).

- [ ] **Step 1: Testi yaz** — `tests/Test-Arayuz.ps1`: betiği `-ArayuzTesti` ile STA'da dot-source eder ve doğrular:
  - Tüm `Produces` listesindeki `x:Name` öğeleri `$pencere.FindName()` ile bulunur (null değil).
  - `KategoriListesi.Items.Count -eq 6` ve ilk öğe `Tümü`, metinler tam olarak `Tümü, Gizlilik, Oyun ve gecikme, Ağ, Sistem, İleri ve tercihler`.
  - `Ciz-Kartlar 'Tümü'` sonrası `KartKabi.Children.Count -eq $Gruplar.Count`; `Ciz-Kartlar 'Ağ'` sonrası `2`.
  - Sahte `$script:SonDurum` (bir grup Toplam 0, biri tam, biri kısmi) verilip `Ciz-Kartlar 'Tümü'` → ilgili kartların durum metinleri sırasıyla `bu bilgisayarda yok`, `N/N uygulanmış`, `k/N uygulanmış` içerir; `Guncelle-Ozet` Toplam 0'ı yüzdeye katmaz.
  - `$pencere.Width = 900; $pencere.Height = 600; $pencere.Measure/Arrange` sonrası kart kabının ScrollViewer'ında `ComputedHorizontalScrollBarVisibility -ne 'Visible'`.
  - `'TAMAM'` yazar.
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — `powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-Arayuz.ps1` → `-ArayuzTesti` tanınmıyor / öğe bulunamadı.
- [ ] **Step 3: WPF penceresini uygula** — `PresentationFramework, PresentationCore, WindowsBase` yüklenir; XAML here-string (`[xml]` → `XamlReader.Load`). Düzen: üst şerit (başlık + `OzetMetni` + `BtnKontrol`), üç sütun (kenar `KategoriListesi` ~170px, orta ScrollViewer>`KartKabi`, sağ ayrıntı paneli ~300px), alt çubuk (`BtnVarsayilan/BtnTumu/BtnTemizle`, `ChkGeriYukleme`, `BtnGeriAl`, birincil `BtnUygula`), en altta `LogAlani` (kapalı başlar) içinde `LogKutusu`, yanında `Ilerleme` + `DurumMetni`. Renkler: arka plan `#16181D`, kart `#21252D`, vurgu `#3B82F6`, birincil buton `#2F7D4F`, yeşil `#4ADE80`, sarı `#FBBF24`, gri `#8B93A1`. Yönetici değilse WPF `MessageBox` uyarısı ve çıkış korunur. Konsol gizleme ve DPI farkındalığı satırları korunur. WinForms oluşturma kodu silinir.
- [ ] **Step 4: Çalıştır, geçtiğini gör** — aynı komut → `TAMAM`; `tests\Test-Motor.ps1` hâlâ `TAMAM`.
- [ ] **Step 5: Commit** — `git add OyunAyarlari.ps1 tests/Test-Arayuz.ps1` · `git commit -m "Arayuz: WPF pencere, kategori menusu, kartlar ve ayrinti paneli"`

---

### Task 3: Eylemleri ve arka plan çalıştırmayı WPF'e bağla

**Files:**
- Modify: `OyunAyarlari.ps1` — `# Arka plan calistirici` bölümü ve buton olayları (şu an ~1064–1190).
- Modify: `tests/Test-Arayuz.ps1`

**Interfaces:**
- Consumes: Task 2'deki öğe adları, `$script:Secili`, `$script:SonDurum`, `Ciz-Kartlar`, `Goster-Ayrinti`, `Guncelle-Ozet`, arayüz `Yaz-Log`.
- Produces: `Calistir-ArkaPlan([string]$DurumMetni, [bool]$KapatmaEngelle, [hashtable]$Parametreler, [string]$Kod, [scriptblock]$Bitince)` — mevcut imzaya `$Bitince` eklenir; iş bitince UI iş parçacığında, runspace çıktısı (`EndInvoke` sonucu) parametre olarak verilerek çağrılır. Zamanlayıcı `System.Windows.Threading.DispatcherTimer` (50 ms). `Kilitle([bool])` tüm butonları, anahtarları, kategori listesini kilitler; `Ilerleme`'yi gösterir/gizler.

- [ ] **Step 1: Testi genişlet** — `tests/Test-Arayuz.ps1`'e ekle: `-ArayuzTesti` altında `Calistir-ArkaPlan 'test' $false @{} 'Al-Durum' { param($sonuc) $script:TestSonuc = $sonuc }` çağır, `Dispatcher` mesaj döngüsünü en fazla 60 sn pompala (`[System.Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke({}, 'Background')` döngüsü), sonra `$script:TestSonuc.Count -eq $Gruplar.Count` ve `BtnUygula.IsEnabled -eq $true` (kilit açıldı).
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — `$Bitince` parametresi yok / sonuç boş.
- [ ] **Step 3: Bağlantıları uygula**
  - Açılışta ve `BtnKontrol`: arka planda `Kontrol-Hepsi` (log) + `Al-Durum` (çıktı); `Bitince`: `$script:SonDurum` doldur, `Ciz-Kartlar <seçili kategori>`, `Guncelle-Ozet`, seçili kart varsa `Goster-Ayrinti`.
  - `BtnUygula`: seçili Id'ler (`$script:Secili`); boşsa WPF MessageBox "Hiçbir grup seçilmedi."; onay penceresinde grup adlarını listele; arka planda mevcut `Uygula-Gruplar $sec $Grn; Kontrol-Hepsi` + `Al-Durum`; `$KapatmaEngelle = $true`.
  - `BtnGeriAl`: `Microsoft.Win32.OpenFileDialog` (Yedekler klasörü), onay, arka planda `GeriAl-Yedek; Kontrol-Hepsi` + `Al-Durum`; `$KapatmaEngelle = $true`.
  - `BtnVarsayilan/BtnTumu/BtnTemizle`: `$script:Secili`'yi güncelle, `Ciz-Kartlar` yeniden.
  - `KategoriListesi.SelectionChanged` → `Ciz-Kartlar`.
  - `Closing`: kritik iş sürüyorsa uyarı + `e.Cancel = $true`; kritik değilse runspace'i durdur.
  - Pencere `ShowDialog()`; açılışta öne getirme korunur.
- [ ] **Step 4: Çalıştır, geçtiğini gör** — `tests\Test-Arayuz.ps1` ve `tests\Test-Motor.ps1` → `TAMAM`.
- [ ] **Step 5: Elle doğrulama** — `Baslat.cmd` ile aç: (a) açılışta kartlar ve özet dolar, (b) "Ağ" kategorisi 2 kart gösterir, (c) "Güvenlik ve sistem" kartına tıklayınca UAC maddeleri `○` görünür, (d) Kontrol et sırasında pencere donmaz ve kapatılabilir. Uygula/Geri Al bu adımda çalıştırılmaz.
- [ ] **Step 6: Commit** — `git add OyunAyarlari.ps1 tests/Test-Arayuz.ps1` · `git commit -m "Arayuz: eylemler ve arka plan calistirma WPF'e baglandi"`

---

### Task 4: Belgeleri güncelle

**Files:**
- Modify: `README.md` (Kullanım bölümü: kenar menü, kartlar, ayrıntı paneli; `tests/` komutları), `BENIOKU.txt` (Butonlar bölümü)

- [ ] **Step 1: README ve BENIOKU'yu yeni arayüze göre güncelle** — buton adları birebir: `Kontrol et`, `Seçilenleri uygula`, `Geri al`, `Varsayılan`, `Tümü`, `Temizle`; test komutları: `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Motor.ps1`, `powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-Arayuz.ps1`.
- [ ] **Step 2: Doğrula** — iki test de `TAMAM`; `git ls-files --eol` → `.ps1` ve `.txt` için `w/crlf`; `OyunAyarlari.ps1` ilk 3 bayt `EF BB BF`.
- [ ] **Step 3: Commit** — `git add README.md BENIOKU.txt` · `git commit -m "Belgeler: yeni WPF arayuzu"`
