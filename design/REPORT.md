# Wildbound: Pokémon HeartGold/SoulSilver tarzı demo, rapor

## Süre ve maliyet

- **Süre:** yaklaşık 56 dakika (≈02:10 → 03:06). İlk 27 dakika Stormreach'in bitişiyle paralel gitti. İskelet 02:17'de hazırdı. Geri kalan zamanda agent'lar paralel çalıştı, ben de birleştirdim.
- **Token, agent'larda:** toplam ≈920 bin.

  | Agent | Token | Süre |
  |---|---|---|
  | Araştırma (Gen IV mekanikleri) | 153 bin | 11 dk |
  | Yaratıklar, hareketler, çizimler | 193 bin | 17 dk |
  | Savaş sistemi ve arayüzü | 253 bin | 26 dk |
  | Dünya, hikâye, haritalar | 321 bin | 41 dk |

- **Token, ana oturum:** iskelet, birleştirme ve testler. Stormreach ile aynı bağlamda yürüdüğü için kesin ayrım yok; kabaca birkaç yüz bin token.
- **Plan kullanımı, rapor anında:** 5 saatlik limitin %53'ü, haftalık limitin %65'i.

## Ne var

- **Proje:** `C:\GodotProjects\Wildbound`, yerel git deposu, pushlanmadı. Editörden F5 ile açılış sahnesinden başlar.
- **Görünüm:** 256×192 iç çözünürlük, 4 kat büyütülmüş piksel sanat, 16 px'lik grid. Bütün çizimler bizim, scriptle boyandı.
- **Açılış, orijinalin akışıyla:**
  1. Oyuncu Rin, evin üst katında yatağında uyanır.
  2. Aşağıda annesi kapıda durdurur: koşu ipucu verir ve evi iyileşme noktası yapar. Sonra onunla konuşunca parti iyileşir.
  3. **Fernhollow kasabası:** komşular, tabelalar, bir göl ve Tansy evi var. Rotaya çıkmaya çalışınca Fenwick seni geri yürütür.
  4. **Linden Lab:** profesör anlatır. Üç kapsülden birini Evet/Hayır ile seçersin: Leafawn (çimen), Emberkit (ateş) ya da Ripplet (su). 5 kapsül ve 3 iksir verir.
  5. **Rakip Corvin:** seninkine karşı güçlü olan starter'ı alır ve lab kapısında savaşır. Kaybetmek oyunu bitirmez.
  6. **Bramble Trail:** uzun otlarda yabani karşılaşmalar (günün saatine göre listeler), tek yönlü çıkıntılar, yerde item'lar, görünce yürüyüp gelen 3 trainer. Yolun sonu yıkık köprüde biter.
  7. **Kaybedince** paranın bir kısmı gider ve evde uyanırsın.
- **Yaratıklar:** 9 tür ve 30 hareket.
  - Starter'lar: Leafawn, Emberkit, Ripplet.
  - Rotadakiler: Peckit, Nibblet, Squirmle, Dozemoth, Puffhog, Zaplet.
- **Savaş:** Gen IV kuralları. Hasar formülü, tip tablosu, kritik vuruş, durum etkileri, yakalama formülü, deneyim, EV/IV, doğa ve hareket öğrenme var. FIGHT/BAG/PARTY/RUN menüleri, giriş animasyonları ve HP barları da var.
- **Dünya:** start menüsü (Party, Bag, Card), arkandan yürüyen partner yaratık, konuşan NPC'ler ve hikâyeyle değişen replikler.

## Kontroller

| Tuş | İşlev |
|---|---|
| Ok tuşları | Yürü (tek dokunuş sadece döner) |
| Z / Space / Enter | A: konuş, onayla |
| X / Shift | B: geri; basılı tutunca koş |
| Esc / Tab | Start menüsü |

## Doğrulama

- **Smoke check:** GREEN.
- **6 senaryonun hepsi geçiyor:** `core_chain`, `creatures_check`, `battle_check`, `battle_ui_run`, `world_check` ve `world_preview`.
- **`world_check.gd` senaryosu** açılışı tuş girişiyle baştan sona oynuyor:
  1. Evden çıkış, Fenwick'in geri yürütmesi, lab, starter seçimi ve rakip savaşı.
  2. Kasabada partner ve rotada üç trainer.
  3. Yabani karşılaşma, tabela, yerdeki iksir.
  4. Gerçek bir yenilgi ve evde uyanma.
  5. Menünün sayfaları.
  6. Bütün kapıların gerçek bir yere çıkması.
- **Harita önizlemeleri:** `world_preview` haritaların resmini çiziyor, kasabaya ve rotaya baktım. Oyun içi ekranı (savaş arayüzü, yazı kutusu) kimse görmedi.

## Bilinmeyenler ve eksikler

- **His ayarlanmadı:** yürüme hızı, yazı hızı ve savaş animasyon süreleri orijinalin sayıları, ama hissini sen söyleyeceksin.
- **Eksik özellikler:**
  - müzik ve ses yok
  - harita adı bandı ve trainer'ın "!" işareti yok
  - kayıt/yükleme yok
  - partner kapalı alanlarda da peşinden geliyor
- **Rakip savaşı şansa bağlı:** testlerde çoğu zaman kaybedildi. Bu orijinalde de mümkün ve hikâye devam ediyor.
- **IP notu:** isimler, yaratıklar, haritalar ve çizimler orijinal. Mekanik ve sayılar Gen IV'ten. Kapsül ve item çizimleri ilk denemede seriye fazla benzediği için yeniden çizildi.
- **Ayar dosyaları:**
  - Karşılaşma oranları ve listeler: `world/encounters/bramble_trail.tres`
  - Trainer'lar: `world/maps/bramble_trail.tscn` içindeki trainer node'ları
  - Rakip: `world/maps/lab.tscn`
  - Starter hediyeleri: `world/people/professor.gd` (export'lar)
  - Savaş hızları: `battle/battle_tuning.tres`
  - Yaratık ve hareketler: `data/species/*.tres`, `data/moves/*.tres`
  - Saat: `world/systems/world_runtime.tscn` (`hour_override`)
