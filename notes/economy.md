# İğne ekonomisi (1.5.1)

Kural tek cümle: **Yardımla biten yama ödül almaz.** Yardım = iğne kullanmak ya da reklamla makarayı geri almak.

## Akış (1.5.1 itibarıyla)

| Kaynak | Miktar | Ne zaman | 1.5.1 değişikliği |
|---|---|---|---|
| Başlangıç | 3 | ilk kurulum | – |
| Bölüm sonu | +3 | 24 yamada bir | – (ilerleme ödülü) |
| Dikiş kutusu seti | +5 | set tamamlanınca | – (koleksiyon ödülü) |
| Zor yama | +1 / çok zor +2 | ilk çözüm | **iğnesizse** |
| Altın iplik | 3'te +1, 5'te +2, her 10'da +3 | ilk çözüm, seviye 10+ | **yalnızca yardımsız yamalar uzatır** |
| Ödüllü reklam kutusu | +2 | kutu boşken | – |
| No Ads ücretsiz kutu | +2 × 3/gün | kutu boşken | – |
| Paketler | 10 / 30 / 80 | satın alma | – |

| Harcama | Miktar |
|---|---|
| İpucu | 1 iğne = sıradaki 3 delik |
| Günlük yama | iğne başına +30 sn (liderlik tablosu) |

## Sorun (1.5'te canlı)

İğne, makara kaybını önlüyor (yolu doğru diker). 1.5'te altın iplik ve altın dikiş yalnızca makaraya bakıyordu. Sonuç: iğne harcayan oyuncu ipliği güvenle uzatıp iğne geri kazanıyordu (3–5–10 ödülleri), zor yamada 1 iğne harcayıp 1–2 iğne alıyordu. Altın dikiş liderlik tablosu da iğneyle doldurulabiliyordu.

## Model (veri değil)

`tools/economy_sim.py`, 100 seviye (50–149), 4.000 tekrar. Oyuncu tipleri varsayım:

| Tip | Takılma olasılığı | Takılınca iğne | Makara kaybı (iğnesiz) | Geri al reklamı |
|---|---|---|---|---|
| Usta | %5 | 1,5 | %15 | %30 |
| Orta | %15 | 2 | %30 | %40 |
| Rahat | %35 | 3 | %45 | %50 |

100 seviyede (bölüm ödülü 12,5 dahil):

| Tip | Kural | İplikten iğne | Zor yamadan | Harcanan | Net | Altın dikiş | En uzun iplik |
|---|---|---|---|---|---|---|---|
| Usta | 1.5 | 34,5 | 13,0 | 8,2 | +51,8 | 89,6 | 28,1 |
| Usta | 1.5.1 bekler | 31,8 | 11,7 | 8,3 | +47,7 | 81,6 | 25,5 |
| Orta | 1.5 | 29,7 | 13,0 | 33,2 | +22,0 | 80,5 | 19,0 |
| Orta | 1.5.1 bekler | 21,2 | 9,1 | 32,9 | +9,9 | 60,6 | 14,0 |
| Orta | kopar | 15,7 | 9,1 | 33,0 | +4,3 | 60,5 | 8,0 |
| Rahat | 1.5 | 25,2 | 13,0 | 116,1 | −65,4 | 73,9 | 16,7 |
| Rahat | 1.5.1 bekler | 8,1 | 3,9 | 115,7 | −91,2 | 35,1 | 7,6 |
| Rahat | kopar | 3,5 | 3,9 | 116,3 | −96,3 | 35,1 | 4,1 |

Okuma:
- Usta oyuncu neredeyse etkilenmiyor (−4 iğne / 100 seviye). Ödül, iğnesiz oynayana kalıyor.
- 1.5'te en çok bedava iğneyi alan grup, en çok iğne harcayan gruptu (Rahat: iplikten 25). 1.5.1'de 8.
- Rahat oyuncunun açığı 100 seviyede ~26 iğne büyüyor: ~13 ödüllü reklam ya da paket talebi.
- "Kopar" seçeneği ekonomiye çok az şey ekliyor (Orta: +9,9 → +4,3) ama ipliği yarıya indiriyor (14 → 8). İpliğin işi geri getirmek; kısa iplik o işi yapmaz.

## Neden "bekler", "kopar" değil

- İğne kullanan zaten takılmış oyuncu. Takıldığı anda bir de ipliğini kaybetmesi iki kayıp: ya iğneyi bırakıp oyunu bırakır ya iğneyi kullanıp ipliği. İkisi de kaybettirir.
- "Bekler" ile iğne ipliği satın alamaz (uzamaz, ödül yok) ama korur. İğne, iplik sahibi için "sigorta" olur: iğne talebi artar, bu iyi bir harcama.
- Fark Kerem'in kuralıyla aynı yerde bitiyor: iğneli elde iğne kazanılmıyor, altın dikiş yok.
- Uzaktan anahtar: `assistBreaksThread: true` yapılırsa iğne ipliği koparır. Sürüm gerekmez.

## Oyuncuya nasıl gösteriliyor

- İlk kez altın dikişe mal olacak iğnede, bir kez kart: "İğneyle biten yama altın dikiş almaz, iğne de kazandırmaz. Altın ipliğin kopmaz, olduğu yerde bekler."
- Tahtadaki çip: "Altın iplik 4 · bekliyor".
- Zor yama rozetinde "+1" iğneden sonra üstü çizili.
- Yama sonu: "Yardımla dikildi: bu sefer altın dikiş yok." ve "Altın iplik bekliyor (4)".
- Altın iplik tanıtımı ve ilk zor yama kartı "iğnesiz" diyor.

## Ölçülecek (1.5.2'den itibaren kendi sayaçlarımız, bkz. notes/analytics.md)

1.5 ↔ 1.5.1 karşılaştırması TelemetryDeck'te kalıyor; 1.5.2 sonrası sayaçlarla okunur.

| Soru | Sayaç | Eşik |
|---|---|---|
| Kural ipucu kullanımını öldürdü mü | `hint_used` / `level_complete`, `solve_helped` / `level_complete` | %20'den fazla düşüş: kart çok korkutuyor |
| İğne talebi arttı mı | `needle_box` (`ad`, `free`), `purchase` (`bought:needles*`) | Rahat kohortta artış beklenir |
| İplik hâlâ uzuyor mu | `gold_thread` `grew` uzunluk dağılımı, `held` | medyan uzunluk 1.5'in yarısının altına inerse gözden geçir |
| Zor yama yardımla mı geçiliyor | `boss_reward` `hard:helped` / (`hard:paid` + `hard:helped`) | yarıdan fazlası yardımlıysa zor yamalar fazla zor |
