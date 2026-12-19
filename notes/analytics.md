# Purl ölçüm notu (1.3.1)

TelemetryDeck'e giden oyun olayları. Kişisel veri yok; kullanıcı kimliği cihazda ve TelemetryDeck'te iki kez hash'leniyor. Debug build'ler test sinyali olarak işaretli; dashboard'da "Test Mode" kapalıyken görünmez.

## Olaylar

| Olay | Ne zaman | Parametreler |
|---|---|---|
| `level_start` | Seviye açılınca (her seviye, örnekleme yok) | `level`, `tier`, `kind` |
| `level_complete` | Son delik dikilince | `level`, `seconds`, `moves`, `needles`, `tangles`, `flawless`, `kind` |
| `level_fail` | Düğüm (çıkmaz, makara gider). Purl'de "oyun bitti" yok | `level` (günlükte `daily`), `spoolsLeft`, `kind` |
| `level_restart` | Baştan başla düğmesi | `level`, `holes`, `kind` |
| `hint_used` | İğne kullanıldı | `level`, `needlesLeft` |
| `needle_balance_zero` | Son iğne kullanıldı | `level` |
| `ad_interstitial_shown` | Yama kartından sonra, Next'te geçiş reklamı | `level` |
| `ad_rewarded_completed` | Ödüllü reklam bitti ya da ödül reklamsız verildi | `reward`, `free` |
| `offer_shown` | Teklif göründü | `offer` (`noads`, `needle_box`), `source` |
| `purchase` | Satın alma adımı | `step` (`tapped`, `bought`, `failed`, `restored`, `notFound`), `product` |

Yardımcı olaylar: `ad_interstitial_unavailable`, `ad_rewarded_skipped`, `Needle.freeBox`, `Board.undo`, `Board.thimbleBump`, `Daily.*`, `Chapter.completed`, `Memory.viewed`, `Collection.*`, `Badge.*`, `Reminder.answered`, `DeepLink.opened`.

## D1 / D7 nasıl okunur

- **Kohort:** bir gün içinde ilk kez `level_start` gönderen kullanıcılar (= o gün kuranlar).
- **D1:** bu kullanıcılardan ertesi takvim günü herhangi bir olay gönderenlerin oranı. **D7:** 7. gün.
- TelemetryDeck'in hazır retention görünümü planda varsa onu kullan. Yoksa aynı tanımla iki sorgu: gün X'te ilk kez görülen kullanıcı sayısı, bunların X+1 ve X+7'de tekrar görülenleri.
- **Küçük örnek uyarısı:** kohort 100 kişinin altındayken D1'deki ±10 puanlık oynama gürültüdür. Günlük değil haftalık kohort oku. İç çevreden (TR, test cihazları) gelenleri ayrı tut.

## Son oynanan seviye dağılımı (oyuncular nerede bırakıyor)

1. Son 7 gündür hiç olay göndermeyen kullanıcıları al.
2. Her biri için en yüksek `level_start.level` = bıraktığı seviye.
3. Seviye aralığına göre histogram: 1–3, 4–10, 11–24, 25–48, 49–100, 101–200, 200+.
4. Okuma: bir aralıkta yığılma = duvar. O aralıkta `level_fail`, `level_restart` ve `hint_used` oranına bak. Yığılma 11–24'teyse ilk geçiş reklamının etkisini de kontrol et (`ad_interstitial_shown` ilk 11. seviyede).

## Eşikleri değiştirmek (remote config)

`Config/remote.json` main dalından okunur. Değişiklik sadece PR ile yapılır. Uygulama her açılışta dosyayı çeker, son geçerli dosyayı saklar ve değerleri güvenli aralıkta tutar:

| Anahtar | Varsayılan | Aralık |
|---|---|---|
| `firstInterstitialLevel` | 11 | 11–200 (ilk 10 seviyede asla reklam yok) |
| `interstitialMinSeconds` | 90 | 60–900 |
| `interstitialMinLevels` | 3 | 2–20 |
| `noAdsOfferAfter` | 3 | 1–30 |

## 1.4: seviye türüne göre okuma (`kind`)

`kind` değerleri: `regular`, `hard`, `veryhard`, `breather`, `teach-thimble|ribbon|button|tunnel`, `piece-thimble|ribbon|button|tunnel`. Günlük yama ve 1.4 öncesi sürümler `regular` gönderir.

- **Ritim çalışıyor mu:** `level_complete.seconds` medyanı türe göre. Beklenen sıra: breather < regular < hard < veryhard. Hard medyanı regular'ın 3 katını geçiyorsa hard'lar duvar oluyor.
- **Boss sonrası kayıp:** `level_start.kind = hard|veryhard` gönderen ama aynı seviyede `level_complete` göndermeyen kullanıcı oranı. Regular'daki orandan 2 katı fazlaysa eşik (remote config değil, paket) gözden geçirilir.
- **Öğretim tutuyor mu:** `teach-*` seviyelerinde `level_fail` ve `hint_used` oranı; yüksük için ek olarak seviye başına `Board.thimbleBump`. Teach seviyesinde oyuncu başına 3'ten fazla çarpma = ders anlaşılmıyor.


## 1.5: tutunma (altın iplik, teyel, ilk zor yama)

Yeni sinyaller:

| Sinyal | Alanlar | Ne zaman |
|---|---|---|
| `gold_thread_grew` | `length`, `needles`, `level` | Seviye 10+ ilk çözümde 3 makarayla bitiş (zor yamalar her zaman sayılır) |
| `gold_thread_snapped` | `length`, `level` | Ekranda olan (3+) iplik makara kaybıyla koptu |
| `spool_restore` | `result` = `offered` / `restored`, `level`, `thread` | İplik 3+ iken ilk makara kaybı; geri alma kartı |
| `ad_rewarded_*` | `reward = spool` | Geri alma reklamı (No Ads sahiplerinde `free`) |
| `teyel_earned` | `count`, `holding` | Her 5. zamanında günlük yamada (en çok 2 tutulur) |
| `teyel_used` | `count`, `streak` | Ana ekran açılışında kaçan gün(ler) teyelle kapandı |
| `hard_intro_shown` | `level` | İlk zor yama (seviye 50) öncesi bir kez |

Uzaktan anahtarlar (`Config/remote.json`): `goldThreadNeedles` (iplik iğne ödülü), `spoolRestoreAd` (reklamla makara geri alma). İkisi de `true`; `false` yapılınca uygulama bir sonraki açılışta kapatır, iplik ve kart görünmeye devam eder.

Okuma:

- **İplik tutuyor mu:** `gold_thread_grew` gönderen kullanıcıların D7 dönüşü, göndermeyenlere göre. Hedef: fark +3 puan.
- **Ekonomi:** kullanıcı başına günlük `gold_thread_grew.needles` toplamı. Günde 2 iğneyi geçerse iğne paketi satışı (`purchase`) düşüşüyle birlikte bak; gerekirse `goldThreadNeedles` kapatılır.
- **Geri alma:** `spool_restore.restored / offered`. %15 altı = buton işe yaramıyor; %60 üstü ve interstitial geliri düşüyorsa geri alma reklamı interstitial'ı yiyor.
- **Teyel:** `teyel_used` sonrası 7 gün içinde günlük yama oynayan oran. Teyel seriyi kurtarıyorsa bu oran teyelsiz kopan serilerden yüksek olmalı.
- **Zor yama kartı:** `hard_intro_shown` gönderenlerde seviye 50 `level_complete` oranı, 1.4 kohortuna göre.

## 1.5.1: yardım kuralı

- `gold_thread_held` (`length`, `level`): yardımla (iğne / geri alınan makara) biten yama, iplik bekledi.
- `boss_reward` artık her ilk zor yama çözümünde gelir: `needles` ödenen miktar, `helped` = true/false.
- Uzaktan anahtar `assistBreaksThread` (varsayılan `false`): `true` olunca yardımlı yama ipliği koparır.
- Okuma ve eşikler: `notes/economy.md`.
