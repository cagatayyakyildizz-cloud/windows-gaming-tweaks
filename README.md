# windows-gaming-tweaks

Windows 10/11 için oyun, gizlilik ve gecikme ayarlarını tek tıkla uygulayan, kontrol eden ve geri alan küçük bir araç.

## Kullanım

1. Depoyu indir (Code → Download ZIP) veya klonla.
2. `Baslat.cmd` dosyasına çift tıkla, yönetici izni penceresinde **Evet** de.
3. Uygulanacak grupların kartındaki anahtarı aç → **Seçilenleri uygula** → bilgisayarı yeniden başlat.

### Benim ayarlarım (tek tuş)

Sol menünün en üstündeki **★ Benim ayarlarım** sayfası, kendi kurulumunu başka bir bilgisayara tek tuşla taşır.

- **Bu bilgisayardan profili yenile:** Bu bilgisayarda uygulanmış (✓) her ayar tek tek `Profil.json` dosyasına kaydedilir. Eksik (○) olanlar, yani bilerek farklı tuttukların (ör. UAC kapalı, TCP Auto-Tuning açık), profile girmez.
- **Benim ayarlarımı uygula:** Yalnız profildeki ayarlar uygulanır; profilde olmayanlara dokunulmaz. Önce geri yükleme noktası ve `Yedekler/` yedeği alınır, **Geri al** ile dönülebilir.
- Profilde olup bu bilgisayarda uygulanmamış ya da sonradan geri dönmüş ayarlar (ör. Office güncellemesinin yeniden açtığı görevler) sayfada adıyla listelenir.
- Profili değiştirdikten sonra başka bilgisayarda kullanmak için `Profil.json`'u depoya gönder (veya klasörle birlikte kopyala).

### Araçlar

Sol menüdeki **⚙ Araçlar** sayfası hiçbir ayarı değiştirmez:

- **DNS hız testi:** Sunucuların gecikmesini ölçer ve en hızlısını önerir. GoodbyeDPI `--dns-addr` ile DNS'i yönlendiriyorsa Windows DNS ayarı (ve `DNS: Cloudflare` grubu) etkisizdir; bu durumda test, GoodbyeDPI'ın yönlendirebileceği sunucuları kendi portlarından ölçer (Yandex 1253, AdGuard 5353, OpenDNS 5353, Quad9 9953). UDP sorgusunu araya giren biri (GoodbyeDPI ya da internet sağlayıcısı) yanıtlıyorsa o porttaki sunucular TCP ile ölçülür, böylece sahte 1–2 ms sonuçlar çıkmaz. Fark ölçüm hatası kadarsa (3 ms veya %15'ten az) değişiklik önerilmez.
- **Uygula (DNS):** Önerilen sunucuyu bilgisayara uygular. GoodbyeDPI modunda başlattığın `.cmd` dosyası `Yedekler/` klasörüne kopyalanır, içindeki `goodbyedpi.exe` satırının DNS ayarları değiştirilir ve GoodbyeDPI yeniden başlatılır. Normal modda bağlı ağ kartlarının DNS'i en hızlı iki sunucu yapılır. İki durumda da yedek JSON'u yazılır, **Geri al** ile eski haline dönülür.
- **Bakım:** sistem dosyası onarımı (DISM + SFC), performans sayacı ve WMI onarımı, saat eşitleme (zaman servisi sonra eski haline döner), geçici dosya temizliği (geri alınamaz), DNS önbelleğini temizleme.

### Pencere

- **Solda kategoriler:** Tümü, Gizlilik, Oyun ve gecikme, Ağ, Sistem, İleri ve tercihler.
- **Ortada kartlar:** her grup için bir kart. Anahtar o grubu uygulanacaklara ekler. Kartın altında durum yazar: yeşil (tamamı uygulanmış), sarı (eksik var), gri (bu bilgisayarda yok). `riskli`, `ölçülmemiş` ve `tercih` etiketleri dikkat edilecek grupları gösterir.
- **Sağda ayrıntı:** bir karta tıklayınca grubun açıklaması ve içindeki her ayar ✓ (uygulanmış) / ○ (eksik) olarak listelenir.
- **Üstte özet:** genel uygulanma yüzdesi ve eksik ayar sayısı.
- **Altta kayıt:** açılır; yapılan her işlemin ayrıntısı burada yazar.

| Buton | Ne yapar |
|---|---|
| **Seçilenleri uygula** | Önce geri yükleme noktası oluşturur (kutu işaretliyse), değişecek her değerin eski halini `Yedekler/` klasörüne JSON olarak kaydeder, sonra uygular. |
| **Kontrol et** | Hiçbir şeyi değiştirmez; kartları ve özeti o bilgisayarın güncel durumuyla yeniler. Açılışta kendiliğinden çalışır. |
| **Geri al** | Seçilen yedekteki her değeri birebir eski haline döndürür. |
| **Varsayılan / Tümü / Temizle** | Anahtarları önerilen seçime getirir, hepsini açar veya hepsini kapatır. |

Uygulama ve geri alma sürerken pencere kapatılamaz (yedeğin yarım kalmaması için).

Komut satırından sadece kontrol etmek için:

```powershell
powershell -ExecutionPolicy Bypass -File .\OyunAyarlari.ps1 -SadeceKontrol
powershell -ExecutionPolicy Bypass -File .\OyunAyarlari.ps1 -SadeceKontrol -Detay
```

Testler (hiçbir ayarı değiştirmez):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Motor.ps1
powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-Arayuz.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Profil.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Araclar.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Eksikler.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Gecikme.ps1
```

## Gruplar

| Grup | Varsayılan |
|---|---|
| Gizlilik ve telemetri (40 ayar) | ✅ |
| Oyun ayarları (Oyun Modu, Game DVR kapalı, HAGS, fare ivmesi kapalı) | ✅ |
| Telemetri servisleri (DiagTrack, dmwappushservice) | ✅ |
| Veri toplayan zamanlanmış görevler | ✅ |
| Ağ: NetBIOS, LLMNR, ağ kartı güç tasarrufu | ✅ |
| USB ve PCIe güç tasarrufu (fare/klavye, PCIe ASPM) | ✅ |
| Güvenlik: UAC açık, bellek sıkıştırma, LargeSystemCache, eski özellikler | ✅ |
| Ağ kartı gecikme ayarları (Interrupt Moderation, LSO, Flow Control, 512 tamponlar, Wake-on-LAN) — uygularken internet birkaç saniye kesilir | ☐ |
| Ağ yığını: AFD UDP, Nagle ve CS2 QoS (`FastSend/FastCopy=65536`, `DoNotHoldNicBuffers`, `TcpAckFrequency/TCPNoDelay`, `cs2.exe DSCP 46`) — ölçülmemiş | ☐ |
| Çekirdek kesme yönlendirme (IRQ Pinning + RSS: GPU, USB xHCI ve Ethernet ayrı fiziksel çekirdeklere) — riskli | ☐ |
| Oyun gecikme ince ayarları (`cs2.exe` CFG kapalı + Intel Speed Shift `PERFEPP = 0`) | ☐ |
| DNS: Cloudflare 1.1.1.1 | ☐ |
| Windows Update sürücü değiştirmesin | ☐ |
| TCP Auto-Tuning kapalı (düşük gecikme) | ☐ |
| SSD haftalık TRIM (Otomatik Bakım kapalıysa TRIM hiç çalışmaz) | Otomatik Bakım kapalıysa ✅ |
| Ek gizlilik ve güvenlik (WPBT, otomatik oynatma, Uzak Yardım, Copilot, konum, eşitleme...) | ✅ |
| Tarayıcı gizliliği (Edge, Chrome, Brave politikaları; arka plan modu kapalı) | ✅ |
| Derin Windows telemetrisi (AutoLogger, Win11 AI/Recall, hata raporlama, arama içeriği, Spotlight, AppPrivacy — mikrofon/kamera hariç, tanılama görev ve servisleri) | ✅ |
| Office telemetrisi (telemetri, CEIP, geri bildirim politikaları, telemetri görevleri) | ✅ |
| Donanım sürücüsü telemetrisi (AMD kullanım verisi, Intel SUR/Analytics — yalnız o donanım varsa) | ✅ |
| Tanılama servisleri ve sensörler (DPS, Wdi, PcaSvc, sensörler) — sorun gidericiler çalışmaz | ☐ |
| Kullanım kolaylığı (menü gecikmesi, klasör türü keşfi, Yapışkan Tuşlar, Hızlı Başlangıç) | ✅ |
| NTFS: son erişim zamanı ve 8.3 adları kapalı | ✅ |
| Sistem tepkisi ve arka plan — ReviOS ayarları (Win32PrioritySeparation, ses kısma, Game Bar paneli, min. işlemci %100, disk uykusu, WerSvc/RemoteRegistry/Xbox servisleri) | ☐ |
| Açılış zamanlayıcısı: Windows varsayılanı (useplatformtick, disabledynamictick, useplatformclock kaldırılır) — ölçülmemiş | ☐ |
| Görünüm ve kişisel tercihler (saydamlık, gizli dosyalar, pano geçmişi) | ☐ |
| İleri seviye (FSO, NetworkThrottlingIndex, DisablePagingExecutive) — ölçülmemiş | ☐ |
| Ekran kartı MSI modu — desteklemeyen kartta açılış sorunu yapabilir | ☐ |

## Bilerek eklenmeyenler

Defender'ı, Windows Update'i, Spectre/Meltdown korumalarını veya VBS'yi kapatan ayarlar ile etkisi kanıtlanmamış rastgele kayıt defteri paketleri (CSRSS Realtime, HPET zorlama vb.) ve NVIDIA ikili profil veritabanı düzenlemeleri (Shader Cache 10 GB / CUDA Force P2 Off NVCP & Profile Inspector üzerinden elle yapılır) bu araçta **yok**.

## Notlar

- Kullanıcı ayarları (fare, oyun modu, öneriler) aracı çalıştıran hesaba yazılır.
- Windows 24 saatte bir geri yükleme noktası oluşturur; araç kendi yedeğini her durumda alır.
- `Yedekler/` klasörü depoya eklenmez (`.gitignore`).
