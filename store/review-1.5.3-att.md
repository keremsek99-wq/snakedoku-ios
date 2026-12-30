# 1.5.3 (25): App Review, 2.1 App Tracking Transparency

1.5.2 (24) was rejected on 30.12.2026 under 2.1 Information Needed. Apple could not find the App Tracking Transparency request on iPadOS 27.3 and iOS 27.3 (iPad Air 11-inch (M4), iPhone 18 Pro Max). They asked for a screen recording on a physical device.

**Cause:** from 1.3.1 the request waited until the player's second session and the levels with ads, so a reviewer never reached it.

**Fix (PR, 1.5.3):** the request comes on the first launch, about a second after the first screen has settled, on iPhone and iPad. Order:
1. Google consent form, only where required (EEA, UK, Switzerland).
2. The ATT request.
3. The ad SDK.

## App Review Notes (paste into App Store Connect)

```
Regarding Guideline 2.1 (App Tracking Transparency):

In 1.5.2 the tracking permission request appeared only after a player reached the levels that show ads, so it did not come up during review. We are sorry for that.

In 1.5.3 (build 25) the App Tracking Transparency request appears on first launch, about one second after the first screen is shown, on iPhone and iPad. Where Google's consent form is required (EEA, UK, Switzerland), that form comes first and the tracking request follows immediately after it. The Google Mobile Ads SDK is not started and no ad is requested until the user has answered the tracking request. No tracking data is collected before that answer.

To see the request again: make sure Settings > Privacy & Security > Tracking > "Allow Apps to Request to Track" is on, then delete Purl and install it again.

A screen recording from a physical iPhone (clean install, first launch, the request, the flow after it) is attached.
```

## Ekran kaydı: Kerem'in iPhone'u (adım adım)

Önce: PR merge edilip TestFlight 25 (1.5.3) yüklenmiş ve App Store Connect'te işlenmiş olmalı. Kayıt, incelemeye gidecek build ile alınır.

1. **Takip ayarı açık olsun.** Ayarlar > Gizlilik ve Güvenlik > Takip > "Uygulamaların Takip İzni İstemesine İzin Ver" açık olmalı. Kapalıysa iOS hiçbir uygulamada bu pencereyi göstermez.
2. **Purl'ü sil.** Ana ekranda Purl'e basılı tut > Uygulamayı Sil > Uygulamayı Sil. Bu cihazdaki Purl ilerlemesi silinir. Takip kararı da bu adımla sıfırlanır; ayrıca "sıfırla" düğmesi yok.
3. **Ekran kaydını hazırla.** Ayarlar > Denetim Merkezi'nde "Ekran Kaydı" yoksa ekle. Kayıtta bildirim gelmesin diye Odak > Rahatsız Etme'yi aç.
4. **Kaydı başlat.** Denetim Merkezi > Ekran Kaydı. Mikrofon kapalı. 3 saniyelik geri sayımı bekle.
5. **TestFlight'tan kur ve aç.** Kayıt açıkken TestFlight uygulamasını aç > Purl > sürümün **1.5.3 (25)** olduğunu göster > Yükle > Aç. Böylece temiz kurulum kayıtta görünür.
6. **İlk ekranı bekle, dokunma.** Purl açılınca ilk ekran gelir; yaklaşık 1–2 saniye içinde iOS takip penceresi çıkar: "Purl'ün diğer şirketlerin uygulamaları ve web sitelerindeki etkinliğinizi izlemesine izin verilsin mi?" ve altında bizim açıklamamız. Türkiye'de Google'ın rıza formu çıkmaz; doğrudan bu pencere gelir.
7. **Bir seçeneği seç.** "Uygulamadan İzlememesini İste" ya da "İzin Ver", ikisi de olur. Sonra 10–15 saniye normal oyna (ilk seviyeyi çöz ya da birkaç hamle yap). Akış devam ediyor görünsün.
8. **İsteğe bağlı:** Ayarlar > Gizlilik ve Güvenlik > Takip ekranına geç; Purl'ün listede seçtiğin durumla göründüğünü göster.
9. **Kaydı durdur.** Sağ üstteki kırmızı göstergeye dokun > Durdur. Video Fotoğraflar'a kaydedilir. Baştaki Denetim Merkezi kısmını kırpabilirsin, ama kurulumdan pencereye kadar olan kısmı kesme.
10. **Gönder.** App Store Connect > Purl > App Review'daki ret mesajına cevap olarak videoyu ekle. Yukarıdaki notu "App Review Information > Notes" alanına yapıştır. Build olarak 25'i seç. Gönderim Kerem / İOS MÜDÜR onayıyla yapılır.

**Pencere çıkmazsa:**
- 1. adımı kontrol et; kapalıysa pencere hiç gelmez.
- Purl'ün gerçekten silinip yeniden kurulduğundan emin ol.
- Son çare: Ayarlar > Genel > Aktar veya iPhone'u Sıfırla > Sıfırla > Konum ve Gizliliği Sıfırla. Bu bütün uygulamaların izinlerini sıfırlar.
