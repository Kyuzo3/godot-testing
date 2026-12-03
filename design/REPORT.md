# Stormreach: Risk of Rain 2 tarzı demo, rapor

## Süre ve maliyet

- **Süre:** yaklaşık 66 dakika (≈01:31 → 02:37). Başlangıç senin "başla" mesajın, bitiş son birleştirme commit'i. İskelet 12 dakikada hazırdı. Geri kalan zamanın çoğunu 4 agent paralel çalışarak geçirdi.
- **Token, agent'larda:** toplam ≈1,06 milyon.

  | Agent | Token | Süre |
  |---|---|---|
  | Araştırma | 137 bin | 10 dk |
  | Yetenekler | 166 bin | 11 dk |
  | Level | 207 bin | 21 dk |
  | Item'lar ve HUD | 258 bin | 24 dk |
  | Düşmanlar | 291 bin | 42 dk |

- **Token, ana oturum:** iskelet, birleştirme ve testler. Bu oturumun bağlamı aynı anda Wildbound'u da taşıdığı için kesin ayrım yok; kabaca birkaç yüz bin token.
- **Plan kullanımı, rapor anında:** 5 saatlik limitin %46'sı, haftalık limitin %64'ü.

## Ne var

- **Proje:** `C:\GodotProjects\Stormreach`, yerel git deposu, GitHub'a pushlanmadı. Açmak için `project.godot` ya da editörden F5.
- **Kahraman "Ranger"** (orijinal Huntress'in oynanış birebiri):
  - 90 can ve 12 hasar; seviye başına can ve hasar orijinaldeki gibi büyüyor.
  - Hız 7 m/s, sprint ×1,45, zıplama 3,75 m.
  - **Strafe:** 60 m'ye kadar kilitlenen, takip eden oklar; saniyede 2 atış, %150 hasar.
  - **Laser Glaive:** %250 hasar, her sekmede ×1,1, 6 sekme.
  - **Blink:** yaklaşık 20 m.
  - **Arrow Rain:** havaya sıçrayıp nişan alma, 7,5 m yarıçaplı alan, 19 vuruş, %50 yavaşlatma.
- **Düşmanlar:** böcek, ateş topu atan kertenkele, uçan wisp, golem mini boss ve dev taş boss "Tor Colossus".
  - Saldırılar önceden belli oluyor ve sayılar orijinalinden.
  - **Director:** sahne başında bir kredi havuzu, sürekli çalışan hızlı ve yavaş director'lar, teleporter sırasında üçüncü bir director. Zorluk zamanla artıyor.
- **Harita:** yaklaşık 364 m'lik orijinal açık bir harita, 7 bölgeden oluşuyor. 28 sandık noktası ve 4 teleporter noktası var, navigasyon ağı önceden hesaplanıp kaydedildi.
  - **Teleporter:** 90 saniyelik şarj ve 60 m yarıçap. Bölgeden çıkınca şarj duruyor, kalan altın XP'ye dönüyor. Boss ölmeden ayrılamıyorsun; ayrılınca koşu kazanılıyor.
- **Item'lar:** 12 beyaz ve 6 yeşil item. Etkiler ve üst üste binme kuralları orijinalin aynısı, isimler bizim.
  - **Sandıklar:** küçük ve büyük sandık; fiyat zorlukla artıyor.
- **HUD:** can, XP ve altın; yetenek ikonları ve bekleme süreleri; kilitlenme işareti; boss barı; hasar sayıları; koşu sonu ekranı (Enter ile yeniden başlar).

## Kontroller

| Tuş | İşlev |
|---|---|
| WASD | Yürü |
| Ctrl | Sprint |
| Space | Zıpla |
| Sol tık | Strafe |
| Sağ tık | Glaive |
| Shift | Blink |
| R | Arrow Rain |
| E | Etkileşim |
| Esc | Fareyi serbest bırakır |

## Doğrulama

- **Smoke check:** GREEN.
- **Senaryolar:** 7 senaryonun hepsi geçiyor. Liste için `design/GAME.md`'deki komutlara bak.
- **`full_run.gd` senaryosu** oyunu baştan sona oynuyor:
  1. Canavarlar geliyor ve kahraman onları Strafe ile öldürüyor.
  2. Bir sandık açılıyor.
  3. Teleporter şarj oluyor ve gerçek boss doğuyor.
  4. Boss ölüyor, kahraman ayrılıyor ve koşu kazanılıyor.

## Bilinmeyenler ve eksikler

- **Görüntüyü kimse görmedi.** Her şey headless test edildi; ışık, gökyüzü, malzemeler ve HUD yerleşimi ilk kez sende görünecek.
- **Denge oynanarak ayarlanmadı.** Mesela tek bir kertenkele boşta duran kahramanı yaklaşık 10 saniyede öldürüyor; orijinal sayılar bu, ama hissini sen söyleyeceksin.
- **Eksik özellikler:**
  - elite düşmanlar ve efsanevi (kırmızı) item'lar yok
  - boss item düşürmüyor
  - doğma %99 şarjda değil, %100'de duruyor
  - sandıklar navigasyon ağına dahil değil, canavarlar sandıklara takılabilir
- **Birkaç item hâlâ geçici çözümle çalışıyor:** hasar bonusu veren üç item ayrı bir vuruş olarak işliyor.
- **Ayar dosyaları:** her değer bir `.tres` dosyasında.
  - Kahraman: `hero/`
  - Yetenekler: `skills/*.tres`
  - Düşmanlar: `enemies/<ad>/*_tuning.tres` ve `*_stats.tres`
  - Director: `enemies/director_tuning.tres`
  - Teleporter: `level/teleporter_tuning.tres`
  - Item'lar: `items/data/`
  - Koşu kuralları: `core/run_rules.tres`
