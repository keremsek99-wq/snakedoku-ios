# 1.5.3 (25): App Review, 2.1 App Tracking Transparency

1.5.2 (24) was rejected on 30.12.2026 under 2.1 Information Needed. Apple could not find the App Tracking Transparency request on iPadOS 27.3 and iOS 27.3 (iPad Air 11-inch (M4), iPhone 18 Pro Max). They asked for a screen recording on a physical device.

**Cause:** from 1.3.1 the request waited until the player's second session and the levels with ads, so a reviewer never reached it.

**Second cause (found in CI, 30.12.2026):** the request also waited for Google's consent answer (UMP). On the CI simulator that answer never came, so the request never appeared. The same can happen on a reviewer's device (slow or filtered network).

**Fix (PR, 1.5.3):** the request comes on the first launch, about a second after the first screen has settled, on iPhone and iPad, and it waits for nothing from the network. Order:
1. The ATT request.
2. Google's consent step: consent info request, its form only where required (EEA, UK, Switzerland). The app waits at most 8 seconds for it.
3. The ad SDK.

## App Review Notes (paste into App Store Connect)

```
Regarding Guideline 2.1 (App Tracking Transparency):

In 1.5.2 the tracking permission request appeared only after a player reached the levels that show ads, so it did not come up during review. We are sorry for that.

In 1.5.3 (build 25) the App Tracking Transparency request appears on first launch, about one second after the first screen is shown, on iPhone and iPad. The request does not depend on a network connection. Google's consent form (shown only where it is required: EEA, UK, Switzerland) comes after the tracking request. No Google SDK is started and no ad is requested until the user has answered the tracking request. No tracking data is collected before that answer.

To see the request again: make sure Settings > Privacy & Security > Tracking > "Allow Apps to Request to Track" is on, then delete Purl and install it again.

A screen recording (clean install, first launch, the request, the flow after it) is attached.
```

If the recording comes from CI (simulator), the note must not say "physical device". Apple asked for a recording on a physical device, so a simulator recording may be asked for again; the manual steps below stay as the fallback.

## CI recording (build workflow, job `att-recording`)

Every build of this branch records the flow on simulators created fresh for the run (no app installed, no answer given):

- **iPhone:** a UI test (`SnakedokuUITests/TrackingPromptUITests`) opens Purl, waits for the request, taps "Ask App Not to Track", and leaves the flow on screen for about 12 seconds.
- **iPad** (only in a manual run with `att_ipad`): Purl is an iPhone app (Apple reviews it on iPad in compatibility mode). It is opened with simctl and the request is recorded unanswered.
- **Runner:** its own job with its own timeout, on the Intel macOS runner (`macos-15-intel`); a manual run can pick another runner (`att_runner`). It builds only the app and the UI test for one simulator. `frames/` holds screenshots taken every 3 s during the test, as a backup.

What the `att-recording` artifact contains:

| File | Content |
| --- | --- |
| `att-iphone.mp4`, `att-ipad.mp4` | Videos (`xcrun simctl io recordVideo`) |
| `iphone-01-launch.png` … `iphone-04-flow.png`, `ipad-01..03-*.png` | Screenshots |
| `privacy-log-iphone.txt`, `privacy-log-ipad.txt` | The app's own startup log (category `privacy`): tracking request → answer → Google consent step → SDK start → first ad request |
| `order-check.txt` | PASS/FAIL: the request was shown; the ad SDK started only after the answer (on iPad, not at all while the request was open); no ad was requested before that |

The artifact is uploaded even when the step fails. The result is in the job summary and `order-check.txt`.

## Fiziksel cihazda ekran kaydı (yedek, adım adım)

Kerem bu kaydı almayacak. Apple simülatör kaydını kabul etmez ve tekrar fiziksel cihaz isterse, bu adımlar kullanılır.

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
