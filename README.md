# windows-gaming-tweaks

Windows 10/11 için oyun, gizlilik ve gecikme ayarlarını tek tıkla uygulayan, kontrol eden ve geri alan küçük bir araç.

## Kullanım

1. Depoyu indir (Code → Download ZIP) veya klonla.
2. `Baslat.cmd` dosyasına çift tıkla, yönetici izni penceresinde **Evet** de.
3. Uygulanacak grupları işaretle → **Seçilenleri Uygula** → bilgisayarı yeniden başlat.

| Buton | Ne yapar |
|---|---|
| **Seçilenleri Uygula** | Önce geri yükleme noktası oluşturur, değişecek her değerin eski halini `Yedekler/` klasörüne JSON olarak kaydeder, sonra uygular. |
| **Durumu Kontrol Et** | Hiçbir şeyi değiştirmez; her grubun o bilgisayarda ne kadarının uygulanmış olduğunu gösterir. |
| **Yedekten Geri Al** | Seçilen yedekteki her değeri birebir eski haline döndürür. |

Komut satırından sadece kontrol etmek için:

```powershell
powershell -ExecutionPolicy Bypass -File .\OyunAyarlari.ps1 -SadeceKontrol
powershell -ExecutionPolicy Bypass -File .\OyunAyarlari.ps1 -SadeceKontrol -Detay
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
| Güvenlik: UAC açık, bellek sıkıştırma, LargeSystemCache, Edge arka plan, eski özellikler | ✅ |
| DNS: Cloudflare 1.1.1.1 | ☐ |
| Windows Update sürücü değiştirmesin | ☐ |
| TCP Auto-Tuning kapalı (düşük gecikme) | ☐ |
| SSD haftalık TRIM (Otomatik Bakım kapalıysa TRIM hiç çalışmaz) | Otomatik Bakım kapalıysa ✅ |
| Ek gizlilik ve güvenlik (WPBT, otomatik oynatma, Uzak Yardım, Copilot, konum, eşitleme...) | ✅ |
| Tarayıcı gizliliği (Edge, Chrome, Brave politikaları) | ✅ |
| Kullanım kolaylığı (menü gecikmesi, klasör türü keşfi, Yapışkan Tuşlar, Hızlı Başlangıç) | ✅ |
| NTFS: son erişim zamanı ve 8.3 adları kapalı | ✅ |
| Görünüm ve kişisel tercihler (saydamlık, gizli dosyalar, pano geçmişi) | ☐ |
| İleri seviye (FSO, NetworkThrottlingIndex, DisablePagingExecutive) — ölçülmemiş | ☐ |
| Ekran kartı MSI modu — desteklemeyen kartta açılış sorunu yapabilir | ☐ |

## Bilerek eklenmeyenler

Defender'ı, Windows Update'i, Spectre/Meltdown korumalarını veya VBS'yi kapatan ayarlar; HPET/bcdedit/timer resolution gibi etkisi kanıtlanmamış ayarlar; karta özel ağ ayarları (buffer, interrupt moderation) bu araçta **yok**.

## Notlar

- Kullanıcı ayarları (fare, oyun modu, öneriler) aracı çalıştıran hesaba yazılır.
- Windows 24 saatte bir geri yükleme noktası oluşturur; araç kendi yedeğini her durumda alır.
- `Yedekler/` klasörü depoya eklenmez (`.gitignore`).
