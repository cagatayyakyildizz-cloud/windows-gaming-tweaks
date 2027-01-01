# windows-gaming-tweaks (v3.3)

Windows 10/11 için oyun, gizlilik ve düşük gecikme ayarlarını tek tıkla uygulayan, kontrol eden, sistem darboğazlarını tarayan ve yedekten birebir geri alan masaüstü aracı.

## Mimari (v3.3)

Kod tabanı bakım ve test kolaylığı için 4 modüle bölünmüştür:
- `OyunAyarlari.ps1` — İnce giriş noktası (Win32 P/Invoke + CLI/GUI başlatıcı)
- `src\Motor.ps1` — Çekirdek kontrol/uygulama/yedekleme/geri alma motoru, hibrit Intel P-Core / AMD X3D / Laptop / Win11 / NVMe donanım korumaları
- `src\Gruplar.ps1` — 57 ayar kartı (tüm ileri gecikme, güç, MSI, 2025–2026 tarayıcı gizliliği ve servis ayarları tekil kartlar halinde), 5 kategori ve rozet tanımları
- `src\Araclar.ps1` — 11 noktalı Sistem & Gecikme Sağlık Denetimi, Disk Alanı Röntgeni, **Sürücü Deposu (DriverStore) Temizleyici**, DNS Hız Testi (+GoodbyeDPI), Ping & Jitter ölçümü ve bakım araçları
- `src\Arayuz.ps1` — Esports / Gaming HUD WPF arayüzü (özel başlık çubuğu, 4 canlı neon tema, **Kart / Kompakt Liste** görünümü, arama/filtreleme, akıllı yedek geçmişi, yeniden başlatma bandı)

## Kullanım

1. Depoyu indir (Code → Download ZIP) veya klonla.
2. `Baslat.cmd` dosyasına çift tıkla, yönetici izni penceresinde **Evet** de.
3. Soldan kategori seç veya arama kutusuyla grup/ayar ara → anahtarı aç → **Seçilenleri uygula** → gerekirse üstteki yeniden başlatma bandından sistemi yeniden başlat.

### Benim ayarlarım (tek tuş)

Sol menünün en üstündeki **★ Benim ayarlarım** sayfası, kendi kurulumunu başka bir bilgisayara tek tuşla taşır.

- **Bu bilgisayardan profili yenile:** Bu bilgisayarda uygulanmış (✓) her ayar tek tek `Profil.json` dosyasına kaydedilir. Eksik (○) olanlar profile girmez.
- **Benim ayarlarımı uygula:** Yalnız profildeki ayarlar uygulanır; profilde olmayanlara dokunulmaz. Riskli grup içeriyorsa ek onay uyarısı verir. Önce geri yükleme noktası ve `Yedekler/` yedeği alınır, **Geri al** ile dönülebilir.
- Profilde olup bu bilgisayarda uygulanmamış ya da sonradan geri dönmüş ayarlar sayfada adıyla listelenir.

### Araçlar & Sağlık Denetimi

Sol menüdeki **⚙ Araçlar** sayfası:

- **Sistem & gecikme sağlık denetimi (11 nokta, salt okunur):** Monitör Hz ve Blur Busters VRR FPS tavanı, GPU PCIe link genişliği & Resizable BAR, RAM çift kanal/frekans, SSD doluluk & SMART, CPU topolojisi/güç planı/zamanlayıcı hassasiyeti (`NtQueryTimerResolution`), ağ RSC/IRQ durumu, son 7 günlük WHEA/TDR/mavi ekran olayları, **PCI MSI modu (GPU/NVMe/USB/Ağ/HD Audio)**, **çift `GameInput` & SSD `SysMain` denetimi**, **sanal bellek (Pagefile)** ve **Bellek Bütünlüğü (HVCI)** bilgisi.
- **DNS hız testi (+GoodbyeDPI):** Sunucuların gecikmesini ölçer, en hızlısını önerir ve tek tıkla uygular (yedekli). GoodbyeDPI aktifse kendi portlarından (UDP araya girilmişse TCP üzerinden) ölçer.
- **Ping & Jitter kararlılık testi:** Cloudflare (`1.1.1.1`) ve Google (`8.8.8.8`) sunucularına 15'er ICMP paketi gönderip Min/Ort/Maks ms, Jitter ve paket kaybını ölçer.
- **Disk alanı röntgeni (salt okunur):** Sistem diskindeki temizlenebilir önbellekleri (Temp, Windows Update, Shader Cache, NVIDIA paket artıkları, CrashDumps) ve en çok yer kaplayan ilk 8 büyük klasörü GB/MB olarak analiz eder.
- **Sürücü deposu (DriverStore) temizleyici (v3.3):** Windows `FileRepository` içindeki üçüncü parti sürücü paketlerini tarar; yalnızca aktif donanıma bağlı olmayan ve daha yeni sürümü kurulu eski/kopya sürücüleri (özellikle biriken eski NVIDIA/AMD/Intel sürücülerini) zorlamasız `pnputil /delete-driver` ile güvenle temizler ve en büyük kurulu paketleri listeler.
- **Bakım işlemleri:** Sistem dosyası onarımı (DISM + SFC), performans sayacı ve WMI onarımı, saat eşitleme, geçici dosya temizliği, **Shader önbelleği temizliği** (DirectX `D3DSCache`, NVIDIA `DXCache`/`GLCache`, AMD `DxCache`/`GLCache`) ve DNS önbelleği temizliği.

### Pencere

- **Üst şerit:** Sürüm rozeti (`v3.3`), canlı uygulanma yüzdesi + ilerleme çubuğu ve **Kontrol et** düğmesi.
- **Arama ve filtre çubuğu:** Grup adı, açıklaması veya içindeki tekil ayar adına göre anlık arama + **Tümü / Eksikler / Seçililer** hızlı filtreleri.
- **Solda kategoriler:** Tümü, Gizlilik, Oyun ve gecikme, Ağ, Sistem, İleri ve tercihler.
- **Ortada kartlar:** Her grup için anahtar, kısa özet, durum noktası ve `riskli` / `ölçülmemiş` / `tercih` rozeti.
- **Sağda ayrıntı:** Grubun tam açıklaması, her ayarın ✓ / ○ durumu ve dinamik canlı detaylar (ör. atanan IRQ çekirdeği, mevcut/hedef ağ tamponu, EPP değeri).
- **Akıllı yedek geçmişi (Geri al):** `Yedekler/` klasöründeki tüm JSON yedeklerini tarih, bilgisayar, kayıt sayısı, grup özeti ve `İlk yedek` işaretiyle listeler.
- **Yeniden başlatma bandı:** Yeniden başlatma gerektiren grup uygulandığında veya geri alındığında tek tıkla yeniden başlatma seçeneği sunar.

Komut satırından sadece kontrol etmek için:

```powershell
powershell -ExecutionPolicy Bypass -File .\OyunAyarlari.ps1 -SadeceKontrol
powershell -ExecutionPolicy Bypass -File .\OyunAyarlari.ps1 -SadeceKontrol -Detay
```

Testler (hiçbir gerçek sistem ayarını değiştirmez):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Motor.ps1
powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-Arayuz.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Profil.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Araclar.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Eksikler.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Gecikme.ps1
powershell -NoProfile -STA -ExecutionPolicy Bypass -File tests\Test-V3.ps1
```

## Gruplar

| Grup | Varsayılan |
|---|---|
| Gizlilik ve telemetri (40 ayar) | ✅ |
| Oyun ayarları (Oyun Modu, Game DVR kapalı, fare ivmesi kapalı, MMCSS `Games`) | ✅ |
| HAGS kapalı (`HwSchMode = 1` — CPU-limitli rekabetçi oyunlar için; DLSS 3/4 Frame Gen kullanıyorsan açma) — tekil kart | ☐ |
| HD Audio denetleyicileri MSI modu (`MSISupported = 1`) — tekil kart | ☐ |
| Çift Microsoft `GameInput` servisi kapalı (`GameInputRedistService`) — tekil kart | ☐ |
| `GameBarPresenceWriter` kapalı (`ActivationType = 0`) — tekil kart | ☐ |
| NVMe uyku geçiş toleransı `0 ms` (Primary/Secondary `StorNVMe` Latency Tolerance, AC) — tekil kart | ☐ |
| USB 3 bağlantı güç yönetimi (`LPM`) kapalı (AC) — tekil kart | ☐ |
| USB aygıt düzeyi güç yönetimi (`EnhancedPowerManagementEnabled` / `SelectiveSuspendEnabled = 0`) — tekil kart | ☐ |
| NVMe depolama denetleyicisi MSI modu (`MSISupported = 1`) — tekil kart | ☐ |
| USB 3.1 xHCI denetleyicisi MSI modu (`MSISupported = 1`) — tekil kart | ☐ |
| AHCI SATA bağlantı güç yönetimi kapalı (`HIPM/DIPM = Active`, AC) — tekil kart | ☐ |
| İşlemci Turbo Boost modu Agresif (`PERFBOOSTMODE = 2`, AC) — tekil kart | ☐ |
| Hibrit Intel (12–14. nesil) P-Core zamanlama politikası (`HeteroPolicy = 3`, AC) — tekil kart | ☐ |
| UWP arka plan uygulamaları kapalı (`GlobalUserDisabled = 1`) — tekil kart | ☐ |
| Oturum açıkken zorla yeniden başlatma engeli (`NoAutoRebootWithLoggedOnUsers = 1`) — tekil kart | ☐ |
| Windows Defender oyun klasörleri tarama dışı (Steam/Epic/Riot; Defender kapatılmaz) — tekil kart | ☐ |
| Tam ekran optimizasyonları kapalı (`Global FSO`) — tekil kart, ölçülmemiş | ☐ |
| Ağ hız sınırı kapalı (`NetworkThrottlingIndex = 0xFFFFFFFF`) — tekil kart, ölçülmemiş | ☐ |
| `SysMain` (Superfetch) kapalı — tekil kart | ☐ |
| Windows Arama indeksleme (`WSearch`) kapalı — tekil kart | ☐ |
| Hazırda bekletme kapalı (`powercfg /h off`, `hiberfil.sys` temizliği) — tekil kart | ☐ |
| Telemetri servisleri (DiagTrack, dmwappushservice) | ✅ |
| Veri toplayan zamanlanmış görevler | ✅ |
| Ağ: NetBIOS, LLMNR, ağ kartı güç tasarrufu | ✅ |
| USB ve PCIe güç tasarrufu (fare/klavye, PCIe ASPM) | ✅ |
| Güvenlik ve sistem düzeltmeleri (bellek sıkıştırma, `LargeSystemCache = 0`, eski özellikler kapalı) | ✅ |
| Ağ kartı gecikme ayarları (Interrupt Moderation, LSO, Flow Control, 512 tamponlar, Wake-on-LAN) — uygularken internet birkaç saniye kesilir | ☐ |
| Ağ kartı RSS çekirdek yerleşimi (Core 0 dışında, P-Core korumalı) — tekil kart | ☐ |
| Ağ kartı paket birleştirme (RSC) kapalı — tekil kart | ☐ |
| AFD UDP hızlı çekirdek yolu (`FastSend/FastCopy=65536`, `DoNotHoldNicBuffers=1`) — tekil kart, ölçülmemiş | ☐ |
| Nagle algoritması kapalı (`TcpAckFrequency/TCPNoDelay/TcpDelAckTicks`) — tekil kart, ölçülmemiş | ☐ |
| `cs2.exe` UDP QoS önceliği (`DSCP 46`) — tekil kart, ölçülmemiş | ☐ |
| Ekran kartı IRQ Pinning (özel P-Core, High) — tekil kart, riskli | ☐ |
| USB 3.1 xHCI IRQ Pinning (fare/klavye, özel P-Core, High) — tekil kart, riskli | ☐ |
| Ethernet kartı IRQ Pinning (özel P-Core, Normal) — tekil kart, riskli | ☐ |
| `cs2.exe` CFG kapalı (Control Flow Guard) — tekil kart | ☐ |
| Intel Speed Shift tepki önceliği (`PERFEPP = 0`) — tekil kart | ☐ |
| CPU çekirdek park etme kapalı (Core Parking, X3D korumalı) — tekil kart | ☐ |
| Win11 genel zamanlayıcı hassasiyeti (`GlobalTimerResolutionRequests = 1`) — tekil kart | ☐ |
| Win11 Flip Model & VRR optimizasyonu (`SwapEffectUpgradeEnable` + `VRROptimizeEnable`) — tekil kart | ☐ |
| DNS: Cloudflare 1.1.1.1 | ☐ |
| Windows Update sürücü değiştirmesin | ☐ |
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
| Açılış zamanlayıcısı: Windows varsayılanı (`useplatformtick`, `disabledynamictick`, `useplatformclock` kaldırılır) | ☐ |
| Görünüm ve kişisel tercihler (saydamlık, gizli dosyalar, pano geçmişi) | ☐ |
| İleri seviye: çekirdek RAM kilidi (`DisablePagingExecutive`) & bulut bildirimleri — ölçülmemiş | ☐ |
| Ekran kartı MSI modu — desteklemeyen kartta açılış sorunu yapabilir | ☐ |

## Bilerek eklenmeyenler

Defender'ı, Windows Update'i, Spectre/Meltdown korumalarını veya VBS'yi kapatan ayarlar ile etkisi kanıtlanmamış rastgele kayıt defteri paketleri (CSRSS Realtime, HPET zorlama vb.) ve NVIDIA ikili profil veritabanı düzenlemeleri (Shader Cache 10 GB / CUDA Force P2 Off NVCP & Profile Inspector üzerinden elle yapılır) bu araçta **yok**.

## Notlar

- Kullanıcı ayarları (fare, oyun modu, öneriler) aracı çalıştıran hesaba yazılır.
- Toplu uygulamada birden fazla ağ grubu seçilse bile ağ kartı yedek kaydedildikten sonra **yalnızca bir kez** yeniden başlatılır.
- Windows 24 saatte bir geri yükleme noktası oluşturur; araç kendi yedeğini her durumda alır.
- `Yedekler/` klasörü depoya eklenmez (`.gitignore`).
