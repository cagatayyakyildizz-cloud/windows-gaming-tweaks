# "Benim ayarlarım" Sekmesi Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bu bilgisayarda ✓ olan ayarları madde madde `Profil.json`'a kaydeden ve başka bilgisayarda tek tuşla yalnız onları uygulayan "Benim ayarlarım" sekmesi.

**Architecture:** Motora profil fonksiyonları eklenir (anahtar üretme, profil oluşturma/okuma, profile göre süzülmüş gruplar). Uygulama mevcut `Uygula-Gruplar`'a süzülmüş gruplar verilerek yapılır; yedek/geri alma değişmez. Arayüzde kenar menünün üstüne ayrı bir giriş ve kart alanının yerine geçen bir profil sayfası eklenir.

**Tech Stack:** Windows PowerShell 5.1, WPF (XAML), JSON.

**Spec:** `docs/superpowers/specs/2026-11-21-benim-ayarlarim-design.md`

## Global Constraints

- Tek dosya `OyunAyarlari.ps1` (UTF-8 BOM, CRLF); profil dosyası betiğin yanında `Profil.json` (UTF-8), depoya girer.
- Öğe anahtarı: `Reg|Yol|Ad`, `Servis|Ad`, `Gorev|Yol|Ad`, `Ozellik|Ad`, `Ozel|Etiket`. Profil girdisi `{ Grup = <grup Id>; Anahtar = <anahtar> }` (aynı anahtar iki grupta olabilir: Edge `StartupBoostEnabled`, `BackgroundModeEnabled`).
- Profile yalnız `Kontrol-Oge` → `$true` olanlar girer; `$false` ve `$null` girmez.
- Uygulama yalnız profildeki öğeleri uygular; yedek, geri yükleme noktası ve Geri al mevcut akışla çalışır.
- Arayüz metinleri: menü girişi `Benim ayarlarım`; butonlar `Benim ayarlarımı uygula`, `Bu bilgisayardan profili yenile`; profil yoksa buton `Bu bilgisayardan profil oluştur`.
- Motor davranışı ve `-SadeceKontrol -Detay` çıktısı değişmez.

## Review Focus

- **Profil yok / bozuk JSON:** sayfa "Profil bulunamadı" (bozuksa "Profil okunamadı") der, uygula butonu gizli, oluştur butonu görünür; çökme yok → Task 1 testi (`Oku-Profil` bozuk dosyada `$null`) + Task 2 testi.
- **Profilde araçta artık olmayan anahtar** (eski sürüm profili): atlanır, sayısı kayda yazılır → Task 1 testi.
- **Hiç ✓ yokken uygula** (profil boş): "Profilde ayar yok" uyarısı, iş başlamaz → Task 2 testi.
- **Profil sayfasındayken alt çubuk:** Varsayılan/Tümü/Temizle ve Seçilenleri uygula gizli, Geri al ve geri yükleme kutusu görünür; kategoriye dönünce geri gelir → Task 2 testi.
- **Uygulama sürerken kapatma:** profil uygulaması da `Kritik` → kapatma engellenir (mevcut `Calistir-ArkaPlan $true`) → Task 2 elle kontrol.

---

### Task 1: Motor — profil oluşturma, okuma, süzme

**Files:**
- Modify: `OyunAyarlari.ps1` (`Al-Durum` yanına)
- Create: `tests/Test-Profil.ps1`

**Interfaces:**
- Produces:
  - `$ProfilDosyasi` = `Join-Path $Kok 'Profil.json'`
  - `Oge-Anahtari($Oge) -> [string]` (Global Constraints biçimi)
  - `Olustur-Profil() -> [pscustomobject]` `{ Surum; Tarih ('yyyy-MM-dd HH:mm'); Bilgisayar; Ogeler = @({Grup;Anahtar}) }` — yalnız ✓ öğeler; önbelleği başta/sonda sıfırlar.
  - `Kaydet-Profil($Profil, [string]$Dosya = $ProfilDosyasi)` — `ConvertTo-Json -Depth 5`, UTF8.
  - `Oku-Profil([string]$Dosya = $ProfilDosyasi) -> pscustomobject | $null` — dosya yok veya JSON bozuksa `$null`, hata fırlatmaz.
  - `Profil-Gruplari($Profil) -> @{ Gruplar = @(<grup kopyası: Id, Ad, Ogeler süzülmüş>); Atlanan = [int] }` — boş kalan gruplar listeye girmez; `Atlanan` = profilde olup araçta eşleşmeyen girdi sayısı.
  - `Profil-Durumu($Profil) -> @{ Tamam; Toplam }` — profildeki eşleşen öğelerden bu bilgisayarda ✓ olanlar / eşleşen (Kontrol-Oge `$null` olanlar Toplam'a girmez).

- [ ] **Step 1: Testi yaz** — `tests/Test-Profil.ps1` (`-SadeceFonksiyonlar` ile dot-source, `Dogrula` + sonda `'TAMAM'`, geçici dosyalar `$env:TEMP` altında):
  - `Oge-Anahtari (Rk 'HKCU:\X' 'Y' 1) -eq 'Reg|HKCU:\X|Y'`; `Oge-Anahtari (Sk 'DiagTrack' 4) -eq 'Servis|DiagTrack'`; `Oge-Anahtari (Gk 'A' '\B\') -eq 'Gorev|\B\|A'`; `Oge-Anahtari (Ok 'F') -eq 'Ozellik|F'`; Ozel: `'Ozel|' + Etiket`.
  - `$p = Olustur-Profil`: `$p.Ogeler.Count` = `Al-Durum`'daki toplam ✓ sayısı; her girdinin `Grup`'u `$Gruplar.Id` içinde.
  - Kaydet → Oku gidiş-dönüş: aynı `Ogeler.Count` ve ilk girdinin `Anahtar`'ı aynı.
  - `Oku-Profil` olmayan dosyada `$null`; içinde `{bozuk` yazan dosyada `$null`.
  - `Profil-Gruplari` sahte profille: iki gerçek girdi (`oyun` grubunun ilk öğesi, `guvenlik` grubunun ilk öğesi) + bir uydurma (`Grup='oyun'; Anahtar='Reg|HKLM:\Yok|Yok'`) → `Gruplar.Count -eq 2`, her grupta 1 öğe, `Atlanan -eq 1`.
  - `Profil-Durumu (Olustur-Profil)` → `Tamam -eq Toplam`.
- [ ] **Step 2: Çalıştır, başarısız gör** — `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Profil.ps1` → `Oge-Anahtari` tanınmıyor.
- [ ] **Step 3: Fonksiyonları ekle.**
- [ ] **Step 4: Çalıştır, geçtiğini gör** — `TAMAM`; `tests\Test-Motor.ps1` de `TAMAM`; `-SadeceKontrol -Detay` çıktısı değişmemiş.
- [ ] **Step 5: Commit** — `git add OyunAyarlari.ps1 tests/Test-Profil.ps1` · `git commit -m "Motor: madde madde profil (Profil.json)"`

---

### Task 2: Arayüz — "Benim ayarlarım" sayfası, ilk profil ve belgeler

**Files:**
- Modify: `OyunAyarlari.ps1` (XAML + arayüz fonksiyonları + olaylar), `tests/Test-Arayuz.ps1`, `README.md`, `BENIOKU.txt`
- Create: `Profil.json` (bu bilgisayardan)

**Interfaces:**
- Consumes: Task 1'in tüm `Produces` listesi.
- Produces: XAML adları `ProfilGirisi` (kenar menüde, `KategoriListesi`'nin üstünde, ayrı ListBox veya buton), `ProfilSayfasi` (orta+sağ alanın yerine gösterilen panel, başta `Collapsed`), `ProfilBilgi`, `ProfilDurum`, `ProfilGrupOzeti` (TextBlock'lar), `BtnProfilUygula`, `BtnProfilYenile`, `SecimDugmeleri` (Varsayılan/Tümü/Temizle'yi saran panel); fonksiyonlar `Goster-ProfilSayfasi()`, `Goster-Kartlar()` (geri dönüş), `Guncelle-ProfilSayfasi()`.

- [ ] **Step 1: Testi genişlet** — `tests/Test-Arayuz.ps1`:
  - Tüm yeni adlar `FindName` ile bulunur.
  - `$ProfilDosyasi` geçici olmayan bir yola işaret etmesin diye test başında `$ProfilDosyasi = Join-Path $env:TEMP 'oa-test-profil.json'` ve dosyayı sil.
  - Profil yokken `Goster-ProfilSayfasi`: `ProfilSayfasi.Visibility -eq 'Visible'`, kart kaydırıcısının ve ayrıntı panelinin bulunduğu alan `Collapsed`, `BtnProfilUygula.Visibility -eq 'Collapsed'`, `BtnProfilYenile.Content -eq 'Bu bilgisayardan profil oluştur'`, `ProfilBilgi.Text -eq 'Profil bulunamadı'`, `SecimDugmeleri` ve `BtnUygula` `Collapsed`, `BtnGeriAl` ve `ChkGeriYukleme` `Visible`.
  - Sahte profil kaydet (`Grup='oyun'`, oyun grubunun ilk iki öğesi) → `Guncelle-ProfilSayfasi`: `BtnProfilUygula` `Visible`, `ProfilBilgi.Text` `'2 ayar'` içerir, `ProfilGrupOzeti.Text` `'Oyun ayarları 2'` içerir.
  - Boş profil (`Ogeler=@()`) kaydet → `BtnProfilUygula` tıklaması (RaiseEvent) iş başlatmaz: `$script:AktifIslem -eq $null` (MessageBox'ı testte atlamak için `-ArayuzTesti` altında uyarı `Yaz-Log`'a gider).
  - `Goster-Kartlar` → `ProfilSayfasi` `Collapsed`, `SecimDugmeleri` ve `BtnUygula` `Visible`.
- [ ] **Step 2: Çalıştır, başarısız gör** — `powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-Arayuz.ps1` → `ProfilGirisi bulunamadı`.
- [ ] **Step 3: Uygula** — Kenar menünün en üstünde vurgulu "Benim ayarlarım" girişi, altında mevcut "KATEGORİLER"; ikisinden biri seçilince diğerinin seçimi kalkar. Profil sayfası: büyük başlık, `ProfilBilgi` ("BİLGİSAYAR · tarih · N ayar"), `ProfilDurum` ("Bu bilgisayarda: x/y uygulanmış" — arka planda `Profil-Durumu`), birincil `BtnProfilUygula`, ikincil `BtnProfilYenile`, altında `ProfilGrupOzeti` (grup adı + sayı, satır satır). Uygula: onay penceresi (N ayar, M grup), sonra `Calistir-ArkaPlan ... $true` ile arka planda `Oku-Profil` → `Profil-Gruplari` → `Atlanan>0` ise kayda yaz → `Uygula-Gruplar $r.Gruplar $Grn` → `$ArkaPlanSonuc = Kontrol-HepsiDurum`. Yenile: varsa üzerine yazma onayı, arka planda `Kaydet-Profil (Olustur-Profil)`, bitince `Guncelle-ProfilSayfasi`. Uygulama/Yenileme bitince profil durumu yeniden hesaplanır.
- [ ] **Step 4: Çalıştır, geçtiğini gör** — üç test de `TAMAM`.
- [ ] **Step 5: İlk profili oluştur ve gör** — bu bilgisayarda `Kaydet-Profil (Olustur-Profil)` → `Profil.json`; profil sayfasının ekran görüntüsü alınır; ○ olan 6 ayarın (UAC üçlüsü, TCP Auto-Tuning vb.) profilde olmadığı doğrulanır.
- [ ] **Step 6: Belgeler** — README ve BENIOKU'ya "Benim ayarlarım" bölümü (ne yapar, profil nasıl yenilenir, ○ ayarlara dokunmaz) ve `tests\Test-Profil.ps1` komutu.
- [ ] **Step 7: Commit** — `git add OyunAyarlari.ps1 tests/Test-Arayuz.ps1 Profil.json README.md BENIOKU.txt` · `git commit -m "Arayuz: Benim ayarlarim sekmesi ve ilk profil"`
