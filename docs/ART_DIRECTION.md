# Bildstimmung (v0.7)

Robins Wunsch (2026-12-19): Das Spiel soll in der Darstellung **Battlefield 2** entsprechen, ohne es nachzubauen.
Vor der Umsetzung gab es eine Websuche nach Referenzen. Dieses Dokument hält fest, was daraus abgeleitet wurde und wo
die Werte im Code stehen. Es werden keine Inhalte, Modelle, Texturen, Logos oder Oberflächen aus dem Spiel übernommen,
nur die allgemeine Stimmung.

## Was die Recherche ergab

- Battlefield 2 (2005, Refractor-2-Engine) setzte auf DirectX 9 mit Normal-Mapping, Pixel-Beleuchtung, **Sonnen-Bloom**
  und mehreren Nachbearbeitungseffekten (Test von bit-tech, 2005).
- Spieler und Modder beschreiben den Look der DICE-Spiele dieser Zeit als **nachbearbeitungslastig**: viel Bloom,
  kräftige Farbstimmung, eher ausgewaschener Kontrast (Mod-Seiten auf Nexus Mods/ModDB, Forum AnandTech).
- Prägend war **dichter Sichtweiten-Nebel**: Karten waren auf die Nebelgrenze zugeschnitten, auf Karten wie
  „Strike at Karkand“ lag Staub- und Rauchdunst über der Stadt (Forum Project Reality, Vorschau bei Neowin,
  Vergleich eines Fan-Remakes bei DSOGaming).
- Farbwelt: gedeckte Militärtöne (oliv, khaki, sand), Teams an Tarnmustern statt Signalfarben erkennbar; Freund/Feind
  zeigen Markierungen und Minikarte (blau/rot). Oberfläche nüchtern: helle Schrift, dunkle halbdurchsichtige Felder.

Quellen (abgerufen 2026-12-19):
[bit-tech Test](https://bit-tech.net/reviews/gaming/pc/battlefield_2_review/2/),
[Nexus Mods (BC2-Mod)](https://www.nexusmods.com/battlefieldbadcompany2/mods/5),
[AnandTech Forum zu Bloom](https://forums.anandtech.com/threads/bloom-effects.2105206/post-30445645),
[Project Reality Forum](https://forum.realitymod.org/viewtopic.php?p=1797116),
[Neowin Kartenvorschau](https://www.neowin.net/news/battlefield-2-multiplayer-map-preview/),
[DSOGaming Karkand-Remake](https://www.dsogaming.com/?p=118537),
[Wikipedia](https://en.wikipedia.org/wiki/Battlefield_2).

## Umsetzung

| Merkmal | Umsetzung | Ort |
|---|---|---|
| Kräftige, warme Sonne | Sonne heller und wärmer, Schatten schärfer | `WorldLighting` |
| Sonnen-Bloom | Glow mit niedriger Schwelle, Bildschirm-Mischung | `WorldLighting._build` |
| Dunstiger, blasser Himmel | Physikalischer Himmel mit viel Mie-Streuung, großer Sonnenhof | `WorldLighting._build` |
| Sichtweiten-Dunst | Tiefennebel in Dunstfarbe; rückt mit der Kamerahöhe nach hinten, damit die Kommandoansicht klar bleibt | `WorldLighting.haze_range`, `MapInfo.haze_*` |
| Farbstimmung | Entsättigung, mehr Kontrast, Farbkurve (Schatten kühl, Lichter warm) | `WorldLighting.grade_gradient`, `MapInfo.warmth/saturation` |
| Gedeckte Landschaft | Gelände und Vegetation oliv-staubig, Dächer verwittert, Putz ocker | `terrain.gdshader`, `vegetation_scatter.gd`, `MapMaterials` |
| Tarnfarben statt Signalfarben | Blau = Waldtarn (oliv), Rot = Wüstentarn (sand), Teamfarbe nur als Hauch | `Teams.model_tint` |
| Nüchterne Anzeigen | Helle grünliche Schrift auf dunklen Feldern, feine Rahmen | `HudStyle` |

Je Karte stellt die `MapInfo` Dunst (Beginn, Ende, Stärke, Farbe), Wärme und Sättigung ein. Die Hafenstadt ist
am wärmsten und dunstigsten, der Gebirgspass am klarsten und kühlsten.
