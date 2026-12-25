# Purl ölçüm notu (1.5.2: kendi sayaçlarımız)

1.5.2 ile TelemetryDeck çıktı. Uygulama, Kartuli'deki gibi anonim toplam sayıları kendi sunucumuza (`funnel-worker/`, Cloudflare'de `purl-funnel` Worker + D1) gönderiyor. Kullanıcı ya da cihaz kimliği yok; her sayı bir kova: olay, seviye ya da kısa ayrıntı, sürüm, bölge, dil, App Store / TestFlight / debug, UTC gün, adet. İzin listesi `funnel-worker/events.json`; uygulamanın testleri her sayıyı bu listeye karşı kontrol ediyor.

Telefon aynı sayıları toplayıp en çok 20 kovalık paketler halinde gönderiyor: açılışta, 20 kova birikince ve uygulama arka plana geçince. Gönderilemeyen sayılar telefonda bekliyor (en çok 400 kova; doluysa en eski gün düşer).

## Olaylar

| Olay | Ne zaman | level | detail |
|---|---|---|---|
| `first_launch` | Yeni kurulum, bir kez | | |
| `app_open` | Günde bir kez | | kurulumdan bu yana gün: `d0`…`d7`, `d8-13`, `d14`, `d15-29`, `d30`, `d31plus`; 1.5.2 öncesi oyuncular `upgrade` |
| `level_start` | Seviye ilk kez açıldı (kurulum başına bir kez) | seviye kovası | |
| `level_done` | Seviye ilk kez bitti (kurulum başına bir kez) | seviye kovası | |
| `level_complete` | Her bitiş | | tür grubu |
| `solve_time` | Her bitiş | | `grup:süre` (`lt30`, `30-60`, `60-120`, `120-300`, `300plus` saniye) |
| `solve_helped` | İğneyle ya da geri alınan makarayla bitiş | | tür grubu |
| `gold_stitch` | Altın dikişli bitiş | | tür grubu |
| `tangle` / `restart` | Düğüm (makara gider) / baştan başla | | tür grubu (günlükte `daily`) |
| `hint_used`, `needle_zero`, `thimble_bump` | İğne kullanıldı / son iğne bitti / yüksüğe çarpma | seviye kovası (günlükte 0) | |
| `undo` | Geri al | | `back`, `forward` |
| `needle_box` | İğne kutusu açıldı | | `ad`, `free` |
| `needles_earned` | Kazanılan iğne (n = adet) | | `gold_thread`, `hard`, `veryhard`, `chapter` |
| `gold_thread` | İplik uzadı / bekledi / koptu | iplik uzunluğu | `grew`, `held`, `snapped` |
| `boss_reward` | İlk zor yama çözümü | | `hard:paid`, `hard:helped`, `veryhard:paid`, `veryhard:helped` |
| `spool_restore` | Makara geri alma kartı | | `offered`, `restored` |
| `daily_complete`, `daily_streak` | Günlük yama | | `on_time`/`late`; seri kovası |
| `teyel` | Teyel (n = adet) | | `earned`, `used` |
| `chapter_done` | Bölüm bitti (bir kez) | bölüm | |
| `memory` | Anı sahnesi | bölüm | `viewed`, `skipped` |
| `ad_interstitial`, `ad_rewarded` | Reklamlar | | `shown`/`unavailable`; `ödül:sonuç` |
| `offer_shown`, `purchase` | Teklif / satın alma adımı | | `teklif:kaynak`; `adım:ürün` |
| `collection_*`, `badge`, `badge_backfill` | Dikiş kutusu, rozetler | | id |
| `reminder`, `reminder_opened`, `deep_link`, `hard_intro` | Diğer | | |

Tür grupları: `regular`, `hard`, `veryhard`, `breather`, `teach`, `piece`, `daily`. Seviye kovası: 1–200 tek tek, sonrası onluk (257 → 250).

## Okuma

Özet: `GET /summary?app=purl&env=appstore&by=…` (token gerekli, bkz. `funnel-worker/README.md`). studio-hq'daki haftalık iş bu çıktıyı Pazartesi değerlendirmesine yazar.

- **D1 / D7 tutunma (kimliksiz):** `first_launch` günü X olan kurulum sayısı = kohort. D1 = X+1 günündeki `app_open` (`d1`) / kohort; D7 = X+7 günündeki `app_open` (`d7`) / kohort. Haftalık topla: `by=day,detail`, `name=app_open` ve `name=first_launch`. 100 kurulumun altında haftalık oku.
- **Oyuncular nerede bırakıyor:** `level_done` seviye başına kurulum sayısı. Eğri, seviye L'den L+1'e düşüş oranı = o seviyede bırakanlar. `level_start` ile `level_done` arasındaki fark büyükse o seviye duvar.
- **Ritim çalışıyor mu (1.4):** `solve_time` dağılımından tür grubuna göre medyan aralığı. Beklenen sıra: breather < regular < hard < veryhard.
- **Ekonomi (1.5.1):** günlük `needles_earned` toplamı (kaynağa göre) ile `hint_used` toplamı. Yardım oranı = `solve_helped` / `level_complete`; altın dikiş oranı = `gold_stitch` / `level_complete`. Eşikler: `notes/economy.md`.
- **Altın iplik:** `gold_thread` `grew` uzunluk dağılımı, `held` / (`grew` + `held`) oranı, `snapped`.
- **Geri alma:** `spool_restore` `restored` / `offered`. %15 altı = buton işe yaramıyor.
- **Para:** `offer_shown` kaynağa göre, `purchase` `tapped` → `bought` dönüşümü, `ad_interstitial` `shown` / `unavailable`.

## Kaybettiklerimiz (bilerek)

Kişi bazlı birleştirme yok: "altın ipliği uzayan oyuncuların D7'si" gibi bir soru sayaçlarla doğrudan cevaplanmıyor. Gerekirse o soru için ayrı bir kova eklenir (örneğin `app_open` ayrıntısına bir segment). TelemetryDeck'teki 1.1–1.5.1 verisi orada kalıyor.

## Eşikleri değiştirmek (remote config)

`Config/remote.json` main dalından okunur. Değişiklik sadece PR ile yapılır.

| Anahtar | Varsayılan | Aralık |
|---|---|---|
| `firstInterstitialLevel` | 11 | 11–200 (ilk 10 seviyede asla reklam yok) |
| `interstitialMinSeconds` | 90 | 60–900 |
| `interstitialMinLevels` | 3 | 2–20 |
| `noAdsOfferAfter` | 3 | 1–30 |
| `goldThreadNeedles` | true | iplik iğne ödülü |
| `spoolRestoreAd` | true | reklamla makara geri alma |
| `assistBreaksThread` | false | `true`: yardımlı yama ipliği koparır |
