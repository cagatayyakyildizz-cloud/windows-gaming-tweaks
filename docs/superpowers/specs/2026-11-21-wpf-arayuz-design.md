# OyunAyarlari — modern WPF arayüzü (tasarım)

## Amaç
Mevcut WinForms arayüzü eski görünüyor ve 17 grubu düz bir onay kutusu listesinde
gösteriyor; hangi grubun ne kadarının uygulandığı yalnızca alttaki kayıt metninde
görünüyor. Hedef: hem modern görünen hem de kullanırken "ne açık, ne eksik, ne riskli"
sorusunu tek bakışta cevaplayan bir arayüz.

## Hedefler
- Koyu, modern (Windows 11 havasında) görünüm: yuvarlatılmış kartlar, açma-kapama anahtarları.
- Gruplar kategorilere ayrılmış; her kartta durum (x/y uygulanmış) ve risk etiketi görünür.
- Bir karta tıklayınca grubun içindeki her ayar ✓ (uygulanmış) / ○ (eksik) ile listelenir.
- Uygula / Kontrol et / Geri al akışları değişmeden çalışır, işlem sırasında pencere donmaz.

## Hedef olmayanlar
- Ayar motorunda (gruplar, Uygula-*, Kontrol-*, yedek/geri alma, -SadeceKontrol) değişiklik yok.
- Tek tek ayar seçimi (grup içinden madde seçmek) yok; seçim grup düzeyinde kalır.
- Açık tema, dil seçimi, ayar ekleme arayüzü yok.

## Anti-hedefler
- Ek kurulum gerektirmesi (WebView2, .NET 6+, modül) — olmamalı.
- Riskli grupların (GPU MSI, İleri seviye) normal gruplardan ayırt edilememesi.

## Kısıtlar
- Windows 10/11, Windows PowerShell 5.1, .NET Framework 4.x (WPF yerleşik). Tek `.ps1` dosyası.
- Antigravity'nin arka plan çalıştırma yapısı (`Calistir-ArkaPlan`, `-SadeceFonksiyonlar`) korunur;
  arayüz güncellemeleri WPF Dispatcher üzerinden yapılır.

## Yaklaşımlar
1. **WPF (XAML) ile arayüzü yeniden yazmak — SEÇİLDİ.** Ek bağımlılık yok, modern görünüm mümkün,
   motor aynen kalır. Bedeli: arayüz bölümü (~300–400 satır) baştan yazılır.
2. WinForms'u makyajlamak — en az iş ama "eski program" hissi kalır.
3. HTML + WebView2 — en esnek görünüm ama bağımlılık ve köprü kodu yüzünden kırılgan.

## Seçilen düzen: A — kenar menü + kartlar
```
┌───────────────────────────────────────────────────────────────────┐
│ Oyun ve Gizlilik Ayarları   %94 uygulanmış · 6 eksik   [Kontrol et]│
├───────────┬───────────────────────────────────┬───────────────────┤
│ Tümü      │ ┌ Gizlilik ve telemetri ─── [●] ┐ │ Güvenlik ve sistem│
│ Gizlilik ●│ │ Reklam kimliği, Bing...        │ │ ✓ LargeSystemCache│
│ Oyun      │ │ 39/40 uygulanmış               │ │ ✓ Bellek sıkıştır.│
│ Ağ        │ └────────────────────────────────┘ │ ○ UAC (EnableLUA) │
│ Sistem    │ ┌ Görünüm tercihleri ─ tercih [○]┐ │ ○ ConsentPrompt   │
│ İleri     │ │ ...                            │ │ (açıklama metni)  │
├───────────┴───────────────────────────────────┴───────────────────┤
│ [Varsayılan][Tümü][Temizle]  ☑ Geri yükleme noktası  [Geri al] [Uygula]│
│ ▸ Kayıt (açılır)                                   ▬▬▬▬ ilerleme  │
└───────────────────────────────────────────────────────────────────┘
```
- **Kategoriler (benim önerim):** Gizlilik (gizlilik, ekgizlilik, tarayici, servis, gorev),
  Oyun ve gecikme (oyun, guc, tcp, gpumsi), Ağ (ag, dns),
  Sistem (guvenlik, surucu, trim, ntfs, kullanim), İleri ve tercihler (gorunum, ileri), ayrıca "Tümü".
- **Kart:** başlık, anahtar (seçim), tek satır özet, durum (yeşil tam / sarı kısmi / gri yok),
  etiket: `riskli` (gpumsi), `ölçülmemiş` (ileri), `tercih` (gorunum, dns).
- **Sağ panel:** seçili kartın açıklaması ve madde listesi (✓/○), Kontrol sonuçlarından.
- **Üst özet şeridi:** genel yüzde ve eksik ayar sayısı (C düzeninden küçük bir ek).
- **Kayıt:** alt kısımda katlanabilir; işlem sırasında ince ilerleme çubuğu.

## Kurucuya bırakılanlar
Renk tonları, boşluklar, ikonlar (Segoe Fluent/MDL2 sembolleri), kart ızgarasının sütun sayısı
(pencere genişliğine göre), animasyonların olup olmayacağı.
