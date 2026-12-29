# Purl: arama kartı taslağı (29.12.2026)

**TASLAK.** App Store Connect'te hiçbir şey değişmedi. Kerem / İOS MÜDÜR onayından sonra bir sonraki sürümle (1.5.3) gönderilebilir.

İstek: arama sonucu kartı çok görünüyor, az tıklanıyor. 26.12'ye kadar 2.098 gösterim, 8 tıklama (%0,4). Kart neyi gösteriyor: ikon, ad, alt başlık, puan (henüz yok) ve ilk 3 dikey ekran görüntüsü. Bu taslak bunların hepsini ele alıyor.

## 1. Durum

Canlı kart (App Store web sayfası, 29.12.2026):

| Alan | Şimdi |
| --- | --- |
| Ad | Purl: Yarn Path Puzzle |
| Alt başlık | Daily Zip: connect the numbers |
| Puan | Görünmüyor (yeterli puan yok) |
| Ekran 1–3 | "One thread. Every number." · "New pieces, new tricks" · "A new patch every day" (krem zemin, yorgan çerçeveli 1.4 seti) |
| İkon | Krem zeminde kırmızı ip yılan ve düğme |

`review/card-compare-en.png`: şimdiki kart ile taslak aynı boyutta yan yana. Şimdiki görseller düşük çözünürlüklü bir sayfa yakalamasından alındı; netlik farkının bir kısmı bundan geliyor. Karşılaştırılan şey kontrast, görsel büyüklüğü ve mesaj.

## 2. Kritik sorunlar (önem sırasıyla)

1. **Arama niyeti uyuşmuyor olabilir.** Bu bir hipotez; hangi aramaların gösterim getirdiği veri gerektirir. 29.12'de App Store web aramasında:
   - "purl" araması örgü uygulamalarıyla dolu (purl-cross-stitch-tracker, knit-crochet-purl…). Purl ilk 12'de yok.
   - "yarn puzzle" ip sıralama 3D oyunlarıyla dolu. Purl ilk 12'de yok.

   Addaki "Purl" ve "Yarn" kartı örgü/ip arayanlara gösterebilir. Onlar sayı bulmacasına tıklamaz.
2. **"Zip" kalabalık ve riskli.** "zip puzzle" aramasında ilk 12'nin hepsi adı "Zip" ile başlayan, birbirine benzeyen uygulamalar; Purl aralarında değil. "Zip" LinkedIn'in oyun adı olduğu için alt başlıkta durması 2.3.7 riski taşıyor (`store/l10n-1.2.1.md`'deki not).
3. **İlk 3 görüntü küçük boyutta okunmuyor.**
   - Krem üstüne krem ve yorgan çerçevesi var; tahta görüntünün yarısı kadar.
   - "New pieces" ve "patch" oyun içi jargon; ilk kez gören biri için bir şey anlatmıyor.
   - Purl'ü farklı kılan şey (her çözüm bir yorgan yaması, Nine'nin hikâyesi) ilk 3'te yok.
4. **Puan görünmüyor.** Bu metadata ile çözülmez. Uygulama içi puan isteği zaten var; burada ele alınmadı.

## 3. Çözüm (taslak)

### Ad ve alt başlık (30 karakter sınırı)

| Seçenek | Ad | Alt başlık | Not |
| --- | --- | --- | --- |
| **A (öneri)** | Purl: Number Path Puzzle (24) | Connect numbers, sew a quilt (28) | Kategori ve "number path puzzle" aramaları addan, "connect numbers" alt başlıktan geliyor. Yorgan farkı da alt başlıkta. "Zip" yok. |
| B | Purl: Connect the Numbers (25) | Number path puzzle, daily (25) | A'ya yakın; yorgan farkı kayboluyor. |
| C (en az değişiklik) | Purl: Yarn Path Puzzle (22) | Connect the numbers, one line (29) | Sadece "Zip"i bırakır. Niyet uyuşmazlığı hipotezine dokunmaz. |

**A seçilirse EN anahtar kelimeler (97/100):** `zip,daily,yarn,line,fill,dots,draw,trace,maze,logic,brain,grid,link,cozy,cat,grandma,relax,streak`
- "zip" ve "daily" alt başlıktan anahtar kelimeye iniyor.
- Ad ve alt başlıktaki kelimeler (number, path, puzzle, connect, quilt, sew) tekrar edilmiyor.
- "knit" çıkarıldı: örgü niyeti.
- "yarn" düşük ağırlıkla kaldı: bugünkü gösterimlerin bir kısmını tutmak için. Çıkarılıp çıkarılmayacağı ölçümle karar verilecek.

**TR (A'nın karşılığı):** Ad "Purl: Sayı Yolu Bulmacası" (25). Alt başlık "Sayıları bağla, yorganı dik" (27) ya da "Sayıları tek çizgiyle bağla" (27). Şimdiki TR adı ve alt başlığı repo'da kayıtlı değil, App Store Connect'ten bakılmalı.

### İlk 3 ekran görüntüsü

Dosyalar: `store/screenshots/search-card-draft/en|tr/`, 1320 × 2868 (6,9"), üretici `store/tools/search_card.py`. Görüntü 4–8 (şimdiki set) aynı kalabilir.

| # | Başlık | Alt satır | Etiket | Görsel (CI ekranı) |
| --- | --- | --- | --- | --- |
| 1 | Connect 1 → 2 → 3 | Fill every hole with one line | Every puzzle has one solution | Yarısı dikilmiş tahta, Purl'ün başı çizgide (`18-midway`) |
| 2 | Each solve sews a quilt | Your patches fill Nine's quilt | 10 quilts tell Nine's story | Aynı tahtanın bitmiş hali: renkli yama (`05-patch`) |
| 3 | A new puzzle every day | Keep your daily streak going | 1,000+ levels · Plays offline | Ana ekran: günün yaması ve bölüm yorganı (`01-home`) |

TR: "Sırayla bağla 1 → 2 → 3" / "Her çözüm bir yama olur" / "Her gün yeni bir bulmaca". Etiketler: "Her bulmacanın tek çözümü var", "10 yorgan Nine'nin hikâyesini anlatır", "1.000+ seviye · İnternetsiz oynanır".

**Kurgu:**
- **Zemin:** Uygulamanın ip rengi terracotta (`Theme.yarn`); krem App Store sayfasında öne çıkıyor. 12.12'de reddedilen koyu lacivert set gibi koyu değil; açık "quilt" setinin rengi korunuyor.
- **Görsel:** Tahta neredeyse tam genişlikte.
- **Başlık:** En fazla 2 satır, küçük boyutta okunacak büyüklükte.
- **Bağ:** Üç görüntünün altında birbirine bağlanan krem bir ip, kartta tek şerit gibi okunuyor.
- **Fontlar:** Fraunces ve Nunito, uygulamadaki New York ve SF Rounded yerine açık lisanslı (OFL) benzerler.

**Dürüstlük kontrolü:** sahte istatistik, yorum ya da "#1" iddiası yok. Her iddianın kaynağı:

| İddia | Kaynak |
| --- | --- |
| Every puzzle has one solution | `pipeline/zipgen.py`, `pipeline/mechanics.py`: her bulmaca tek çözüm için doğrulanıyor |
| 1,000+ levels | `Resources/levels.json`: 1.341 seviye |
| Plays offline | Reklam, satın alma ve Game Center dışında her şey internetsiz çalışıyor (store açıklaması) |
| A new puzzle every day | `Resources/daily.json`: 2026-12-07 .. 2028-12-31 |
| 10 quilts tell Nine's story | `Story/Chapter.swift`: bölüm 1–10 Nine'nin hikâyesi, sonrası mevsimlik yorganlar ("her yorgan bir hatıra açar" denmedi, çünkü doğru değil) |
| Ekranlardaki her şey | Gerçek CI ekran görüntülerinden kırpıldı, uydurma arayüz yok |

### İkon

**Öneri: şimdi değiştirme.** İkon uygulama paketinin içinde; değişmesi yeni build gerektirir. En büyük sorun da ikon değil.

Sonra denenebilecek konsept: `review/icon-concept-terracotta.png` (terracotta zeminde krem ip yılan). Krem kartlar arasında daha çok öne çıkar, ama gözlerin kontrastı tasarım dokunuşu ister. Test yolu Product Page Optimization: alternatif ikon binary'ye eklenip mevcut ikonla karşılaştırılır.

## 4. Adımlar (hepsi onay bekliyor)

1. Seçenek seçilir (A / B / C) ve ekranlar onaylanır.
2. Diğer 5 dil (DE, FR, ES, JA, KO) için başlık, alt satır ve etiket çevirileri, aynı üreticiyle.
3. Ad, alt başlık ve ekran görüntüleri sadece yeni bir sürümle değişebiliyor. 1.5.3 (PR #23 main'de) bunu taşıyabilir.
4. **Ölçüm:** Yayından sonra 14 gün; aynı kaynakla (App Store Connect, App Store araması) karşılaştırılacak:
   - gösterim
   - arama kaynaklı ürün sayfası görüntüleme
   - tıklama oranı
   - indirme

   Başlangıç değeri %0,4 (2.098 / 8).
5. Tıklama oranı artar ama gösterim çok düşerse, düşen terimler anahtar kelimeye geri eklenir.

PPO ile A/B test bu trafikte uzun sürer. Varsayım: 06.12–26.12 arası, günde ~100 gösterim. Bu yüzden doğrudan değişiklik ve önce/sonra ölçümü öneriliyor.

## 5. Beklenen etki

Rakam tahmini yapılmadı (veri yok). Hedef, ölçülecek bir hedef olarak: 14 günde tıklama oranını %0,4'ten belirgin biçimde yukarı taşımak, en az %1,5.

Ölçek: günde ~100 gösterimde her 1 puanlık artış günde ~1 ek ürün sayfası ziyareti demek. Kart düzeltmesi tek başına aylık 2.000 USD hedefine yetmez. Ama ister organik ister ileride ücretli olsun, her trafik kaynağının verimini belirleyen ilk adım bu.

## 6. Riskler ve geri dönüş

- **Gösterim düşebilir:** "Yarn" ve "Zip" addan/alt başlıktan çıkınca, o aramalardan gelen gösterimler azalabilir. Sinyal: 7. günde gösterim ≤ %50 ve tıklama oranı değişmemiş.
- **Ad benzerliği:** "Number Path Puzzle" genel bir ifade; aynı adlı bir rakip var. "Purl:" öneki ayırıyor, ama karışıklık riski sıfır değil.
- **Stil:** Terracotta zemin, Kerem'in seçtiği açık setten bir adım uzak. Görüntü 4–8 krem kalırsa ürün sayfasında geçiş görünür.
- **Geri dönüş:** Tamamen geri alınabilir, ama her değişiklik bir sürüm gönderimi ve inceleme süresi ister.
- **Opportunity cost:** Üretim kısmı bitti, kalan iş çeviri ve gönderim. Bu süre Kvi ve Pashmak'tan alınıyor.
