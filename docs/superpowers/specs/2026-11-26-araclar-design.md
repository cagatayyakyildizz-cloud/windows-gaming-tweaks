# OyunAyarlari — "Araçlar" sayfası: DNS hız testi ve bakım araçları (kısa tasarım)

## Amaç
EMR Tweak'teki fikirlerden (MIT) yararlanıp araca, ayar değiştirmeyen bir test sayfası ve tek tuşla
çalışan bakım araçları eklemek. Keşif: kullanıcının bilgisayarında GoodbyeDPI (`3_turkiye_dnsredir.cmd`,
elle başlatılıyor) tüm DNS'i `77.88.8.8:1253`'e (Yandex) yönlendiriyor; ölçümde ~78 ms, AdGuard 5353'te
~5 ms. Bu yüzden araçtaki "DNS: Cloudflare" grubu GoodbyeDPI açıkken fiilen etkisiz.

## Hedefler / hedef olmayanlar
- Sol menüde, "Benim ayarlarım"ın altında ayrı **Araçlar** sayfası.
- DNS hız testi; sonuca göre **yalnız öneri** (yaklaşım B): hiçbir DNS veya GoodbyeDPI ayarı değiştirilmez.
- Bakım araçları: DISM + SFC, performans sayacı + WMI onarımı, saat eşitleme, geçici dosya temizliği, DNS önbelleği temizleme.
- Hedef değil: DNS'i veya GoodbyeDPI'ı değiştirmek, GoodbyeDPI dosyalarını düzenlemek, güvenli mod düğmesi,
  Prefetch temizliği, `netsh int ip reset`, Windows Installer izin onarımı.
- Anti-hedef: GoodbyeDPI açıkken 53. port ölçümü gösterip yanlış sonuç vermek (hepsi aynı sunucuya gider).

## Yaklaşımlar (DNS değişikliği için)
- A — yeni `.cmd` yazıp GoodbyeDPI'ı yeniden başlatmak.
- **B — sadece öneri göstermek (SEÇİLDİ).** En güvenli; kullanıcı dosyayı kendisi düzenler.
- C — orijinal `.cmd`'yi yedekleyip düzenlemek.

## Tasarım
**DNS testi**
- Mod tespiti: `goodbyedpi.exe` çalışıyorsa komut satırından `--dns-addr` / `--dns-port` okunur → *GoodbyeDPI modu*;
  değilse *normal mod*.
- Aday listesi:
  - GoodbyeDPI modu (53 dışı port): Yandex `77.88.8.8:1253`, AdGuard `94.140.14.14:5353`,
    AdGuard filtresiz `94.140.14.140:5353`, OpenDNS `208.67.222.222:5353`, Quad9 `9.9.9.9:9953`.
  - Normal mod (53): Cloudflare, Google, Quad9, AdGuard, OpenDNS + kartta şu an ayarlı DNS.
- Ölçüm: kendi UDP DNS sorgumuz (Resolve-DnsName özel port desteklemez), her sunucuya birkaç yaygın alan adı
  (ör. google.com, youtube.com, discord.com, steamcommunity.com, cloudflare.com), **ortanca ms**; 1,5 sn zaman aşımı → "yanıt yok".
- Sonuç tablosu hızlıya göre sıralı; şu an kullanılan işaretli; en hızlısı vurgulu. AdGuard için "reklam/izleyici engeller" notu.
- Öneri kutusu (GoodbyeDPI modu): çalışan komut satırının yalnız `--dns-addr/--dns-port` (ve varsa `--dnsv6-addr/--dnsv6-port`,
  aynı sağlayıcının IPv6 adresiyle) değiştirilmiş hali + **Kopyala** düğmesi; klasördeki eşleşen `.cmd` dosyasının adı
  ("bu satırı 3_turkiye_dnsredir.cmd içinde değiştir"). Normal modda: en hızlı sunucu ve aracın DNS grubuyla ilişkisi.
- Bilgi notu: GoodbyeDPI yönlendirmesi açıkken Windows DNS ayarlarının (ve "DNS: Cloudflare" grubunun) etkisiz olduğu.

**Bakım araçları** (her biri açıklama + onay + arka planda çalışır, çıktı "Kayıt"a yazılır)
- Sistem dosyası onarımı: `DISM /Online /Cleanup-Image /RestoreHealth` sonra `sfc /scannow` (uzun sürer; çalışırken pencere kapatılamaz).
- Performans sayacı ve WMI onarımı: `lodctr /r`, `winmgmt /resyncperf`.
- Saat eşitleme: `w32time` geçici başlatılır, `w32tm /resync`, servis eski başlangıç türüne ve durumuna döndürülür; zaman sunucusu ayarı değişmez.
- Geçici dosya temizliği: `%TEMP%`, `C:\Windows\Temp`, `%LOCALAPPDATA%\CrashDumps`; kilitli dosyalar atlanır; açılan alan MB olarak raporlanır.
  Onayda "geri alınamaz" yazar.
- DNS önbelleğini temizle: `ipconfig /flushdns`.

## Kurucuya bırakılanlar
Sayfa düzeni (mevcut koyu tema, kart yapısı), ölçümde alan adı sayısı ve tekrar sayısı, IPv6 karşılıklarının
doğrulanması (doğrulanamazsa öneri satırında IPv6 kısmı mevcut haliyle bırakılır).
