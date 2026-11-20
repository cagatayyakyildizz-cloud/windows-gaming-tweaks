# OyunAyarlari — "Benim ayarlarım" sekmesi (kısa tasarım)

## Amaç
Kullanıcı kendi bilgisayarındaki kurulumu başka bir bilgisayara tek tuşla aynen taşımak istiyor;
kart kart seçim yapmadan. Bilerek farklı tuttuğu ayarlar (ör. UAC kapalı, Auto-Tuning açık)
bozulmamalı.

## Hedefler / hedef olmayanlar
- Ayrı bir sekme: tek büyük "Benim ayarlarımı uygula" butonu.
- Profil madde madde: bu bilgisayarda ✓ olan her ayar kaydedilir; ○ olanlara dokunulmaz.
- "Bu bilgisayardan profili yenile" butonu profili günceller.
- Hedef değil: aracın kapsamadığı ayarları (araçta olmayan kayıt/BIOS) profile almak; birden çok profil.
- Anti-hedef: profilin ○ olan bir ayarı uygulaması (kullanıcının kurulumunu değiştirir).

## Yaklaşımlar
- **A — madde madde fotoğraf (SEÇİLDİ).** Birebir kurulum, bilerek kapalı tutulanlara dokunmaz.
- B — grup listesi. Daha basit ama UAC gibi bilerek farklı tutulanları da uygular.

## Tasarım
- **Profil dosyası:** `Profil.json`, betiğin yanında, depoya girer (depo gizli).
  İçerik: sürüm, tarih, bilgisayar adı, `Ogeler` = `{ Grup, Anahtar }` listesi.
  Anahtar her öğe için sabit kimlik: `Reg|Yol|Ad`, `Servis|Ad`, `Gorev|Yol|Ad`, `Ozellik|Ad`, `Ozel|Etiket`.
- **Profil oluşturma:** her öğe kontrol edilir; ✓ olanlar profile girer. "Bu bilgisayarda yok"
  olanlar girmez (ör. başka bilgisayarda Brave yoksa sorun değil, varsa yine de atlanır).
- **Uygulama:** profildeki anahtarlarla eşleşen öğelerden süzülmüş gruplar oluşturulur ve mevcut
  `Uygula-Gruplar` ile uygulanır → geri yükleme noktası, `Yedekler/` yedeği ve Geri al aynen çalışır.
  Profilde olup araçta artık bulunmayan anahtarlar atlanır ve kayda yazılır.
- **Arayüz:** kenar menünün en üstünde, kategorilerden ayrı "Benim ayarlarım" girişi. Seçilince
  orta ve sağ alan yerine profil sayfası gelir:
  ```
  Benim ayarlarım
  Profil: BERKAY-PC · 21.11.2026 · 160 ayar      Bu bilgisayarda: 154/160 uygulanmış
  [ Benim ayarlarımı uygula ]   [ Bu bilgisayardan profili yenile ]
  Gruplara göre: Gizlilik ve telemetri 39 · Oyun ayarları 14 · ...
  ```
  Bu sayfadayken alttaki Varsayılan/Tümü/Temizle ve Seçilenleri uygula gizlenir;
  geri yükleme kutusu ve Geri al görünür kalır. Profil yoksa sayfa bunu söyler ve yalnız
  "profili oluştur" butonu görünür.
- Uygulama/yenileme arka planda çalışır; uygulama sırasında pencere kapatılamaz (mevcut kural).

## Kurucuya bırakılanlar
Sayfanın boşlukları ve renkleri (mevcut koyu tema), grup özetinin biçimi.
İlk profil bu bilgisayardan oluşturulup depoya eklenir (gönderim kullanıcıya sorulur).
