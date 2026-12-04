# Godot Testing

Claude ile Godot 4.7'de yapılmış dört küçük oyun denemesi. Her klasör ayrı bir Godot projesi. İsimler, çizimler ve haritalar oyunların kendine ait; parantez içindeki isim neye benzemeye çalıştığını söylüyor.

| Klasör | Ne | Oyuncu |
|---|---|---|
| `Meadow(MarioClone)` | 2D platform, bir bölüm | 1 |
| `Stormreach(RoR2Clone)` | 3. şahıs roguelite, ilk bölüm; iki kahraman (Ranger, Fabricator) | 1–4, online |
| `Wildbound(PokemonClone)` | Yaratık toplama RPG'si, başlangıç kasabası ve ilk rota | 1 |
| `Haulaway(REPOClone)` | 1. şahıs fizikli kurtarma oyunu, bir bina | 1 |

## Nasıl açılır

1. [Godot 4.7](https://godotengine.org/download) indir (standart sürüm, .NET değil).
2. Godot'u aç → **Import** → istediğin klasördeki `project.godot`'u seç.
3. İlk açılışta dosyaları içe aktarması biraz sürer. Sonra **F5** ile oyna.

## Tuşlar

**Meadow:** A/D veya oklar yürü · Space/W/Z zıpla · Shift/X koş · Enter onay.

**Stormreach:** WASD · fare nişan · sol tık birincil, sağ tık ikincil skill · Shift utility · R special · Space zıpla · Ctrl koş · E etkileşim (sandık, teleporter) · Esc fareyi bırak. Koşu bitince Enter yeniden başlatır.

**Wildbound:** WASD/oklar yürü · Z/Space/Enter = A · X/Shift/Backspace = B · Esc/Tab menü.

**Haulaway:** WASD · Space zıpla · Shift koş · Ctrl eğil · E etkileşim · sol tık basılı tut: nesneyi tut, bırakınca fırlat · tekerlek: yaklaştır/uzaklaştır · R + fare: döndür · Tab harita.

## Stormreach'i birlikte oynamak

Açılış ekranında isim ve kahraman seç.
- Bir kişi **Host** der. Diğerleri host'un adresini yazıp **Join** der. Herkes gelince host **Start the run**'a basar.
- Aynı ağda değilseniz: host UDP **24680** portunu modemden açar, ya da hepiniz [Tailscale](https://tailscale.com) / ZeroTier gibi bir VPN'e girip host'un oradaki adresini kullanırsınız.
- Windows ilk Host'ta güvenlik duvarı izni sorar: izin ver.
- Tek bilgisayarda denemek için: Godot'ta **Debug → Customize Run Instances** → çoklu instance aç, sayıyı 2 yap, F5.

Oyun başladıktan sonra yeni oyuncu katılamaz. Herkes ölürse koşu biter; host Enter ile yenisini başlatır.

## Geliştirme

Her projenin kendi `CLAUDE.md`'si ve `.claude/` klasörü var: kurallar, headless çalıştırma ve test senaryoları. Kökteki `.claude/` yeni projelere kopyalanan şablon.
