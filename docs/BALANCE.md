# Balancing

Alle Werte liegen in `src/data/**/*.tres` (Architekturregel 7). Die Grenzen, die das Spielgefühl festlegen,
prüft `tests/unit/test_balance.gd` mit den Rechnungen aus `src/weapons/balance_math.gd`. Gerechnet wird mit
Dauerfeuer ohne Fehlschüsse und ohne Flächenschaden; im Spiel dauert es also länger.

## Leben und Kosten

| Einheit / Gebäude | Leben | Geld | Metall |
|---|---:|---:|---:|
| Scharfschütze | 80 | 150 | – |
| Soldat | 100 | 100 | – |
| Kampfjet | 450 | 500 | 250 |
| Artillerie | 500 | 300 | 120 |
| Hubschrauber | 600 | 400 | 200 |
| Flugabwehr | 650 | 250 | 100 |
| Panzer | 1200 | 300 | 150 |
| Kaserne | 2500 | 300 | – |
| Flugfeld | 3000 | 600 | – |
| Fabrik | 3500 | 500 | – |
| Hauptquartier | 5000 | – | – |
| Schützengraben (MG, gepanzert) | 900 | 150 | – |
| Geschützturm (Kanone, gepanzert) | 2000 | 450 | – |
| Panzersperre (nur Sprengwirkung, Abbau 16 s) | 1500 | 60 | – |

## Zeit bis zur Zerstörung (eine Waffe, Dauerfeuer)

| Waffe | Soldat | Hubschrauber | Panzer | Kaserne | HQ |
|---|---:|---:|---:|---:|---:|
| Sturmgewehr | 0,5 s | 114 s | 231 s | 241 s | 485 s |
| Scharfschützengewehr | 1 Schuss | 98 s | 200 s | 846 s | – |
| Panzerkanone | 1 Schuss | – | 20 s (6 Treffer) | 32 s | 64 s |
| Haubitze | 1 Schuss | – | 65 s | 30 s | 65 s |
| Bordkanone (Hubschrauber) | 0,5 s | 11 s | 22 s | 67 s | 136 s |
| Bordkanone (Jet) | 0,3 s | 6 s | 20 s | 43 s | 85 s |
| Flugabwehrkanone | 2,5 s | 3,8 s | 149 s | 235 s | 472 s |
| Maschinengewehr (Graben) | 0,5 s | 45 s | 184 s | 240 s | – |
| Turmkanone | 1 Schuss | – | 25 s | 46 s | – |

Rollen: Infanterie gegen Infanterie, Panzer gegen Panzer und Gebäude, Artillerie gegen Gebäude und Gruppen,
Hubschrauber gegen Bodentruppen, Flugabwehr gegen Luftfahrzeuge. Gewehre richten gegen Fahrzeuge, Luftfahrzeuge
und Gebäude kaum etwas aus. Verteidigung: Der Geschützturm gewinnt das Duell gegen einen Panzer (25 s gegen
36 s), der Schützengraben hält Infanterie auf; beide sind gepanzert, gegen Artillerie und Luftangriffe aber
verwundbar (der Turm trifft keine Luftziele). Die Panzersperre nehmen nur Waffen mit Sprengwirkung
(Flächenschaden) auseinander: Panzerkanone 16 s, Haubitze 15 s. Ein feindlicher Soldat direkt daneben baut sie
in 16 s ab, zwei in 8 s, höchstens drei zählen.

## Rohstoffe

- **Geld:** Start 1500 (Fabrik plus Truppen sofort), Grundeinkommen 2,5/s, +3/s je gehaltenem Nachschubpunkt, Obergrenze 3000.
  Ohne Punkt reicht das für einen Soldaten pro Minute, mit einem Punkt für drei.
- **Metall:** Start 450 (drei Panzer). Kein laufendes Einkommen. Ein zerstörtes feindliches Fahrzeug bringt
  60 % seiner Metallkosten (Panzer 90, Jet 150). Liegt der Vorrat unter 150, kommt langsam (1/s) Metall bis
  150 nach, damit ein Team nie ganz ohne Fahrzeuge dasteht. Obergrenze 1200.
- Die KI hat dieselben Regeln; der Schwierigkeitsgrad wirkt auf Einkommen und Notreserve.
