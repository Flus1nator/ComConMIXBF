# Roadmap

Ziel: so schnell wie möglich eine **spielbare Testversion**, die das Kernerlebnis beweist
(Kommandoansicht ↔ selbst gesteuerte Einheit), danach schrittweiser Ausbau.

| Phase | Ziel | Ergebnis |
|---|---|---|
| **0 Grundgerüst** ✅ | Projekt, Regeln, Plan | Lauffähige leere Testszene, CLAUDE.md, diese Roadmap |
| **1 Fundament** ✅ | Kernmechanik beweisen | Soldaten befehligen, übernehmen, schießen, zurückwechseln (**v0.1**) |
| **2 Spielbarer Kern** ✅ | Eine echte Partie | Gegner-KI, Panzer, Sichtbereich/Nebel, Ressource + Basisbau, Sieg/Niederlage (**v0.2**) |
| **3 Vielfalt** | Alle Einheitentypen | Sniper, Artillerie, Hubschrauber, Kampfjet (**v0.3**) |
| **4 Politur & Skalierung** | Gefühl und Umfang | Grafik, Sound, Effekte, größere Karten, Performance, Menüs; danach Mehrspieler prüfen |

---

## Phase 1 – Fundament (Detailplan)

Jedes Arbeitspaket (AP) ist klein genug für **einen Pull Request** (ca. 1 Sitzung).
Reihenfolge = empfohlene Bearbeitungsreihenfolge. **Definition of Done** für jedes AP:

- Spiel startet ohne Fehler, `tools/check.sh` ist grün (Rauchtest + GUT, wo vorhanden)
- Neue Logik hat GUT-Tests, wo sinnvoll
- PR enthält manuelle Prüfschritte; Robin hat sie angespielt
- Architekturänderungen sind in `CLAUDE.md` nachgezogen

### Block A – Werkzeuge & Grundlagen

- [x] **AP 1.1 – Testwerkzeuge und CI**
  - GUT (aktuelle Version für Godot 4.8) nach `addons/gut/` einbinden, `.gutconfig.json` anlegen
  - Erster GUT-Test `tests/unit/test_unit_controller.gd` (activate/deactivate)
  - GitHub-Actions-Workflow: Godot 4.8 headless laden, Import, Rauchtest, GUT
  - *Abnahme:* `tools/check.sh` lokal grün, CI-Lauf auf dem PR grün

- [x] **AP 1.2 – Eingabeaktionen und Modus-Verwaltung**
  - Input-Aktionen in `project.godot`: `cam_pan_*`, `cam_zoom_in/out`, `cam_rotate_*`, `cmd_select`,
    `cmd_order`, `cmd_add_to_selection`, `possess`, `release`, `next_unit`, `prev_unit`,
    `move_*`, `jump`, `sprint`, `fire`, `aim`, `reload`
  - Autoloads `GameEvents` (globale Signale) und `ModeManager` (`mode: COMMAND | DIRECT`, Signal `mode_changed`)
  - *Abnahme:* GUT-Test für Moduswechsel; Taste `possess`/`release` schaltet Modus (Log-Ausgabe genügt)

- [x] **AP 1.3 – Testkarte mit Navigation**
  - Karte ca. 200 × 200 m: Boden, ein paar Hügel/Rampen, Deckung (Mauern, Bunker), zwei Startzonen (Team Blau/Rot)
  - `NavigationRegion3D` mit gebackenem Navmesh
  - *Abnahme:* Navmesh deckt begehbare Flächen ab (im Editor sichtbar), Rauchtest grün

### Block B – Kommandoansicht

- [x] **AP 1.4 – RTS-Kamera**
  - Schwenken (WASD + Bildschirmrand), Zoomen (Mausrad, mit Neigung), Drehen (Q/E oder mittlere Maustaste)
  - Begrenzung auf Kartenbereich, Geschwindigkeit abhängig von der Zoomstufe
  - *Abnahme:* GUT-Tests für Begrenzungs- und Zoomrechnung; Kamera fühlt sich flüssig an

- [x] **AP 1.5 – Einheiten-Basis**
  - `Unit` (Basisszene), `UnitData`-Ressource (Name, Team, max. Leben, Tempo), `HealthComponent`
    (`take_damage()`, `heal()`, Signale `health_changed`, `died`), Teamzugehörigkeit
  - *Abnahme:* GUT-Tests für HealthComponent (Schaden, Tod, kein Leben unter 0)

- [x] **AP 1.6 – Soldat und KI-Controller-Grundgerüst**
  - Soldaten-Szene (Kapsel-Platzhalter, Kollision, `NavigationAgent3D`, Kopf-Kamera-Punkt)
  - `AIController` mit leerer Befehlsliste, standardmäßig aktiv
  - Je 5 blaue und 5 rote Soldaten auf der Testkarte
  - *Abnahme:* Soldaten stehen auf der Karte, Rauchtest grün

- [x] **AP 1.7 – Auswahl**
  - Linksklick wählt aus, Shift ergänzt, Ziehen erzeugt Auswahlrechteck; Auswahlring unter Einheiten
  - Nur eigene Einheiten auswählbar; `SelectionManager`
  - *Abnahme:* GUT-Test für Rechteck-Auswahl (Bildschirm → Einheiten); manuell: Auswahl sichtbar

- [x] **AP 1.8 – Bewegungsbefehle**
  - Rechtsklick auf Boden = Bewegungsbefehl an Auswahl; Formation mit Abständen; Zielmarker
  - `AIController` führt Befehl über `NavigationAgent3D` aus (Intents: `move_direction`)
  - *Abnahme:* GUT-Test für Formationsversatz; manuell: Trupp läuft um Hindernisse herum

### Block C – Direkte Steuerung (Kernfeature)

- [x] **AP 1.9 – Spieler-Controller Infanterie**
  - `PlayerController`: Ego-Perspektive, WASD, Maus-Umsehen, Springen, Sprinten
  - Nutzt dieselben Intents wie der `AIController` (Architekturregel 4)
  - Zum Testen: Debug-Taste übernimmt fest einen Soldaten
  - *Abnahme:* Steuerung fühlt sich wie ein Shooter an, keine Kollisionsfehler

- [x] **AP 1.10 – Übernehmen und Zurückwechseln** 🎯 *Meilenstein „Kernmechanik“*
  - In der Kommandoansicht: ausgewählte Einheit mit `possess` (z. B. F) oder Doppelklick übernehmen
  - `ModeManager.possess(unit)`: KI-Controller aus, Spieler-Controller an, weicher Kameraflug in die Einheit, Maus einfangen
  - `release` (z. B. Tab): zurück in die Kommandoansicht, KI übernimmt wieder, Kamera zentriert auf die Einheit
  - Tod der übernommenen Einheit → automatisch zurück in die Kommandoansicht
  - *Abnahme:* GUT-Tests für possess/release/Tod; manuell: beliebig oft hin- und herwechseln ohne Fehler

### Block D – Kampf

- [x] **AP 1.11 – Waffe und Schaden**
  - `WeaponData`-Ressource (Schaden, Feuerrate, Reichweite, Magazin, Nachladezeit) und Hitscan-Waffe
  - Mündungsfeuer/Treffer als einfache Platzhalter-Effekte, Schaden an `HealthComponent`
  - *Abnahme:* GUT-Tests für Feuerrate/Magazin/Nachladen; manuell: Gegner kann erschossen werden

- [x] **AP 1.12 – Einfache Kampf-KI**
  - `AIController`-Zustände: *untätig*, *bewegen*, *angreifen* (nächster Feind in Reichweite und Sicht)
  - Rote Soldaten verteidigen ihre Startzone, blaue greifen nach Befehl an
  - *Abnahme:* GUT-Test Zielwahl; manuell: Gefecht zweier Trupps läuft ohne Eingriff ab

- [x] **AP 1.13 – Direkt zwischen Einheiten wechseln**
  - Im Direktmodus mit `next_unit`/`prev_unit` direkt in die nächste eigene Einheit springen
    (Reihenfolge: Auswahl, sonst Entfernung)
  - *Abnahme:* GUT-Test Reihenfolge; manuell: Wechsel ohne Umweg über die Kommandoansicht

### Block E – Testversion v0.1

- [x] **AP 1.14 – HUD**
  - Direktmodus: Fadenkreuz, Leben, Munition, Hinweis „Tab: Kommandoansicht“
  - Kommandomodus: Anzahl/Leben der ausgewählten Einheiten, Hinweis „F: Übernehmen“

- [x] **AP 1.15 – Testszenario, Debug-Overlay, Windows-Build** 🎯 *Meilenstein v0.1*
  - Debug-Overlay (F3): FPS, Modus, Controller je Einheit
  - Testszenario: 6 blaue gegen 6 rote Soldaten, einfache Siegmeldung, wenn eine Seite ausgelöscht ist
  - Export-Vorlage Windows, Build-Anleitung in README; kurze Spieltest-Checkliste in `docs/PLAYTEST.md`

---

## Phase 2 – Spielbarer Kern (Detailplan)

Ziel: eine echte Partie gegen einen KI-Kommandanten mit Basis, Ressource, Panzern und Nebel des Krieges.
Gleiche Definition of Done wie in Phase 1. Jedes AP erhöht die Version (`0.2.0-alpha.N`) und erscheint als
Vorabversion im Updater.

### Block F – Rahmen einer Partie

- [x] **AP 2.1 – Hauptmenü und Pause**
  - Hauptmenü als Startszene: „Gefecht starten“, „Beenden“, Versionsanzeige, Update-Hinweis
  - Pausenmenü (Esc / `pause`): Spiel anhalten, „Weiter“, „Hauptmenü“, „Beenden“; Maus wird freigegeben
  - Nach Sieg/Niederlage: Ergebnisanzeige mit „Nochmal“ und „Hauptmenü“
  - *Abnahme:* Rauchtest startet das Menü und das Gefecht; GUT-Test für Pause an/aus

- [x] **AP 2.2 – Ressource und Hauptquartier**
  - Ressource „Nachschub“: Startguthaben, Grundeinkommen, Nachschubpunkte auf der Karte, die Einkommen geben,
    solange ein eigener Soldat sie hält (Einnehmen durch Anwesenheit)
  - `Building`-Basis (Leben, Team, auswählbar) und Hauptquartier je Team in der Startzone
  - Sieg/Niederlage: HQ zerstört oder alle Einheiten und Gebäude weg
  - HUD: Nachschub und Einkommen; Daten in `EconomyData`/`BuildingData`
  - *Abnahme:* GUT-Tests für Einkommen, Einnehmen und Siegbedingung

### Block G – Basisbau

- [x] **AP 2.3 – Kaserne baut Soldaten**
  - Kaserne als Gebäude mit Bau-Warteschlange (Kosten, Bauzeit, max. 5 in der Schlange), Sammelpunkt per Rechtsklick
  - Kommando-UI: Gebäude auswählen, Bauknöpfe, Fortschrittsbalken
  - *Abnahme:* GUT-Tests für Warteschlange und Kosten; neue Soldaten laufen zum Sammelpunkt

- [x] **AP 2.4 – Gebäude platzieren**
  - Baumodus aus der Kommandoansicht: Vorschau am Mauszeiger, Raster, gültig/ungültig (Hindernisse, Abstand zur
    eigenen Basis), Kosten abziehen, Bauzeit, Navmesh danach neu backen
  - *Abnahme:* GUT-Tests für Platzierungsregeln; gebaute Kaserne funktioniert

### Block H – Panzer

- [x] **AP 2.5 – Panzer als Fahrzeug**
  - `Unit` für Fahrzeuge: Ketten-Fahrverhalten (Gas, Lenken, Drehen auf der Stelle), Turm und Rohr folgen der
    Blickrichtung, Kanone mit Projektil und Flächenschaden, Panzerung (Gewehre machen kaum Schaden)
  - KI-Panzer: fährt Befehle über das Navmesh, greift an
  - *Abnahme:* GUT-Tests für Schadensmodell und Turmdrehung

- [x] **AP 2.6 – Panzer übernehmen, Ein- und Aussteigen**
  - Panzer direkt übernehmen (Third-Person-Kamera hinter dem Turm, Zoom mit `aim`)
  - Soldat steigt im Direktmodus in einen eigenen leeren Panzer ein (`interact`) und wieder aus; ein Panzer
    ohne Besatzung ist untätig
  - *Abnahme:* Rauchtest Ein-/Aussteigen; Kamera wechselt sauber

- [x] **AP 2.7 – Fabrik baut Panzer**
  - Fabrik als zweites Produktionsgebäude (braucht Kaserne), baut Panzer mit Besatzung
  - *Abnahme:* GUT-Test Bauvoraussetzung; gebauter Panzer fährt zum Sammelpunkt

### Block I – Sicht

- [x] **AP 2.8 – Sichtbereich und Nebel des Krieges**
  - Sichtraster als testbare Logik: Einheiten und Gebäude decken Felder auf; erkundet vs. aktuell sichtbar
  - Feindliche Einheiten außerhalb der Sicht sind in der Kommandoansicht unsichtbar; Nebel-Overlay über der Karte
  - Im Direktmodus gilt die eigene Sicht (Hindernisse blockieren wie bisher)
  - *Abnahme:* GUT-Tests für Sichtraster

### Block J – Gegner-Kommandant

- [x] **AP 2.9 – Gegner-KI: Wirtschaft**
  - `CommanderAI` (Logik-Klasse + Knoten) für Rot: baut Kaserne/Fabrik nach Bauliste, hält Produktion am Laufen,
    nimmt Nachschubpunkte ein
  - *Abnahme:* GUT-Tests für Bauentscheidungen; Rot wächst ohne Zutun

- [x] **AP 2.10 – Gegner-KI: Angriffswellen und Verteidigung**
  - Sammelt Einheiten zu Wellen (Größe wächst mit der Zeit), greift Nachschubpunkte und dann die Basis an,
    zieht bei Angriff auf die eigene Basis Verteidiger ab; drei Schwierigkeitsstufen im Menü
  - *Abnahme:* GUT-Tests für Wellenbildung und Zielwahl

- [x] **AP 2.11 – Testversion v0.2** 🎯 *Meilenstein v0.2*
  - Gefechtsszenario mit Basen, Balancing-Durchgang, Spieltest-Checkliste, Gameplay-Video aus der CI
  - Release v0.2.0

---

## Phase 3 – Vielfalt (Detailplan)

Ziel: neue Einheitentypen mit eigener Spielweise in beiden Modi, auch in der Luft, und eine Gegner-KI, die sie
einsetzt. Gleiche Definition of Done wie bisher. Jedes AP erhöht die Version (`0.3.0-alpha.N`) und erscheint als
Vorabversion im Updater.

### Block K – Grundlagen

- [x] **AP 3.1 – Fahrzeug-Wegfindung**
  - Eigenes Navmesh für Fahrzeuge (gleiche Geometrie, größerer Abstand zu Hindernissen), wird mit dem Soldaten-
    Navmesh gebacken und nach dem Bau eines Gebäudes erneuert; Panzer nutzen es automatisch
  - *Abnahme:* GUT-Tests: Fahrzeugpfad zwischen den Startzonen, mehr Wandabstand, Panzer nutzen die Fahrzeugkarte

### Block L – Infanterie und Artillerie

- [x] **AP 3.2 – Scharfschütze**
  - Neuer Soldatentyp aus der Kaserne: Zielfernrohr (starker Zoom mit `aim`, Overlay), Projektil mit Flugzeit und
    Geschossabfall (testbare Ballistik), hoher Schaden, langsame Schussfolge, große Sichtweite
  - KI nutzt die Reichweite (greift auf Distanz an)
  - *Abnahme:* GUT-Tests für Ballistik und Schaden

- [x] **AP 3.3 – Artillerie**
  - Fahrzeug aus der Fabrik mit indirektem Feuer: Granate im Bogen (Mindest-/Höchstreichweite), Flächenschaden
  - Kommandoansicht: Befehl „Feuer auf Position“ mit Zielmarkierung; Direktmodus: Bogenvorschau beim Zielen
  - *Abnahme:* GUT-Tests für Bogenberechnung und Reichweite

### Block M – Luft

- [x] **AP 3.4 – Flugfeld**
  - Gebäude „Flugfeld“ (braucht Fabrik) mit Landeplatz, baut Luftfahrzeuge
  - *Abnahme:* GUT-Test Bauvoraussetzung

- [x] **AP 3.5 – Hubschrauber**
  - Flugsteuerung (Steigen/Sinken, Drehen, Neigen), Schweben, Landen; Bordwaffe gegen Bodenziele
  - KI-Hubschrauber fliegt Befehle in Reiseflughöhe und greift an
  - *Abnahme:* GUT-Tests für Flugphysik (Auftrieb, Grenzen), Rauchtest Übernehmen

- [x] **AP 3.6 – Kampfjet**
  - Schnelle Flugsteuerung ohne Schweben, Anflüge mit Bordkanone/Raketen, Kreisen über dem Ziel
  - KI-Jet fliegt Angriffsanflüge
  - *Abnahme:* GUT-Tests für Flugmodell und Anflugplanung

- [x] **AP 3.7 – Luftabwehr**
  - Flugabwehrfahrzeug (Fabrik), trifft Luftziele gut und Bodenziele schlecht; Gewehre schaden Luftfahrzeugen kaum
  - *Abnahme:* GUT-Tests für Zielwahl Luft/Boden

### Block N – Gegner und Abschluss

- [x] **AP 3.8 – Gegner-KI mit gemischten Truppen**
  - Kommandant baut Flugfeld und neue Einheiten, reagiert auf die Zusammensetzung des Spielers (z. B. Luftabwehr
    gegen Luftfahrzeuge)
  - *Abnahme:* GUT-Tests für Kontereinheiten-Wahl

- [x] **AP 3.9 – Testversion v0.3** 🎯 *Meilenstein v0.3*
  - Balancing-Durchgang, Spieltest-Checkliste, Gameplay-Video aus der CI, Release v0.3.0

---

## Phase 3b – Spielmechanik und Wirtschaft

Ziel: Werte, die zueinander passen, besseres Zielen und eine Wirtschaft mit zwei Rohstoffen. Versionen
`0.4.0-alpha.N`.

- [x] **AP 3b.1 – Balancing, Zielhilfen und Rohstoffe (Geld + Metall)**
  - Leben und Waffenschaden neu abgestimmt: Gebäude > Panzer > Flugabwehr > Hubschrauber > Artillerie > Jet >
    Soldat > Scharfschütze; jede Waffe hat eine klare Rolle (Kontertabelle in `docs/BALANCE.md`)
  - Fadenkreuz zeigt Streuung, sitzt auf dem Trefferpunkt, Trefferanzeige; Zielen mit Zoom halbiert die Streuung
    und senkt die Mausempfindlichkeit
  - Artillerie zeigt im Direktmodus die Schadensfläche (Flächenschaden-Radius und Halbschaden-Ring)
  - Zwei Rohstoffe: Geld (Truppen, Gebäude; Einkommen aus Nachschubpunkten, Obergrenze) und Metall (Fahrzeuge;
    nur durch Bergung zerstörter feindlicher Fahrzeuge, kleine Notreserve, Obergrenze). KI berücksichtigt Metall
  - *Abnahme:* GUT-Tests für Balancing-Rechnungen (`BalanceMath`), Rohstoffe, Fadenkreuz und Zielfläche

- [x] **AP 3b.2 – Verteidigung, Startrohstoffe, Kontrast**
  - Startbetrag 1500 Geld / 450 Metall, damit man sofort loslegen kann
  - Verteidigung im HQ-Baumenü: Schützengraben (MG) und Geschützturm (Kanone) als stationäre Einheiten, die
    automatisch verteidigen und übernommen werden können; Panzersperre als Hindernis (nur durch Sprengwirkung zerstörbar oder von feindlichen Soldaten
    abzubauen, ca. 16 s wie beim Sprengen). Verteidigung darf auch
    an gehaltenen Nachschubpunkten stehen. Die KI baut bis zu zwei Geschütztürme
  - Kräftigere Farben und mehr Kontrast (Umgebung, Boden, Teamfarben), Demo zeigt die Verteidigung
  - *Abnahme:* GUT-Tests für Bau, Übernehmen, Stillstand, Bauanker und KI-Plan der Verteidigung

- [x] **AP 3b.3 – Angriffsbefehle, Lebensbalken, Kamera, Reichweiten**
  - Panzerschuss sichtbar: Leuchtspur für jeden Direktschuss, Feuerball bei Waffen mit Sprengwirkung
  - Grüner Lebensbalken über ausgewählten und übernommenen Einheiten (auch ausgewählten Gebäuden), schrumpft mit
    den Lebenspunkten, ab 20 % Rest rot; im Direktmodus auch der HUD-Balken
  - Roter Kreis am Boden unter angegriffenen Einheiten und Gebäuden
  - Rechtsklick auf einen sichtbaren Feind = gezielter Angriff; jeder neue Befehl ersetzt den alten. Ist das Ziel
    zerstört, greifen die Einheiten selbst das nächste Ziel in Sichtweite an
  - Startkapital verdoppelt (3000 Geld / 900 Metall)
  - Kommandokamera: frei kippbar (Bild auf/ab, mittlere Maustaste senkrecht ziehen), weiter Zoom bis zur ganzen Karte
  - Waffenreichweiten auf die Kartengröße abgestimmt (Tabelle in docs/BALANCE.md)
  - *Abnahme:* GUT-Tests für Angriffsbefehle, Folgeziel, Lebensbalken, Zielkreis, Kamera-Kippen und Kartenübersicht

- [x] **AP 3b.4 – Start-Türme und Prüfrunde vor Phase 4**
  - Jede Basis startet mit zwei fertigen Geschütztürmen an den vorderen Ecken (Marker `StartDefenses` der Karte)
  - Bauregel: Kein Gebäude darf den Ausgang einer Kaserne, Fabrik oder eines Flugfelds zustellen (alter offener Punkt)
  - Siegbedingung: Ein Team, das nur noch Türme und Gräben hat, ist besiegt
  - KI-Kommandant darf bis zu vier Türme haben (zwei Start-Türme plus zwei eigene)
  - *Abnahme:* GUT-Tests für Start-Türme, Ausgangsregel und angepasste Wellen

---

## Phase 4 – Realistische Optik, Sound und Karten (Detailplan)

**Ziel:** Das Spiel soll möglichst realistisch aussehen und klingen. Es spielt auf drei echten Karten statt auf
der Testkarte. Die Mechanik aus Phase 1–3 bleibt, nur Darstellung, Klang und Kartenumfang wachsen.
Versionen 0.5.0-alpha.N, Abschluss v0.5.0 mit Gameplay-Video.

**Leitlinien**
- Renderer bleibt *Forward+*. Realismus kommt von PBR-Materialien, Licht, Atmosphäre und Effekten, nicht von
  Shader-Tricks. Ziel sind 60 FPS bei 1080p auf einer Mittelklasse-Grafikkarte.
- Assets nur mit klarer Lizenz (CC0 bevorzugt: Poly Haven, ambientCG; Animationen z. B. Mixamo). Jede Datei
  kommt mit Herkunft und Lizenz in `assets/CREDITS.md`. Statt Git LFS gilt ein Größenbudget (8 MB pro Datei,
  300 MB gesamt), weil LFS-Bandbreite bei GitHub knapp ist.
- Phase 4 wird blockweise gemergt: ein Pull Request pro Block (O–T), Robins Entscheidung vom 2026-12-18.
- Grafik- und Tonqualität ist einstellbar (Optionsmenü). Die Headless-Tests bleiben ohne Grafikkarte grün.
- Platzhalter werden Stück für Stück ersetzt. Jede Einheit bleibt jederzeit spielbar.

### Block O – Grundlagen der Optik
- [x] **AP 4.1 – Asset-Pipeline:** Git LFS, Ordnerstruktur `assets/` (models, textures, audio), Importvorgaben
  (Kompression, LOD, Kollision), `assets/CREDITS.md`-Pflicht mit Prüftest (jede Datei hat einen Eintrag)
- [x] **AP 4.2 – Licht und Atmosphäre:** physikalischer Himmel mit Tageszeit, Sonnenschatten mit Kaskaden,
  SDFGI bzw. VoxelGI, volumetrischer Nebel, Tonemapping (Filmic/AgX), Belichtung, SSAO/SSR, TAA bzw. FSR
- [x] **AP 4.3 – Grafikoptionen:** Voreinstellungen Niedrig/Mittel/Hoch/Ultra, Auflösungsskalierung,
  Schatten- und GI-Qualität, gespeichert in `user://settings.cfg`

### Block P – Gelände und Umgebung
- [x] **AP 4.4 – Höhenfeld-Gelände:** Terrain-Plugin (z. B. Terrain3D) oder eigenes Heightmap-Mesh mit
  Texturmischung (Gras, Erde, Fels, Sand nach Neigung und Höhe), Navmesh weiterhin beim Start gebacken
- [x] **AP 4.5 – Vegetation und Streuobjekte:** Bäume, Büsche, Gras als MultiMesh mit Wind und LOD;
  Felsen, Zäune, Ruinen als Deckung (Kollision und Sichtlinie wie bisher)
  *Umgesetzt: eigenes Heightmap-Mesh (`Terrain`) und `VegetationScatter`; die Deckungsobjekte bekommen ihre
  Modelle mit den neuen Karten (Block S).*
- [x] **AP 4.6 – Wasser:** Fluss/Küste mit Wellen, Uferschaum und Furten; Wasser blockiert Fahrzeuge,
  Soldaten waten langsamer

### Block Q – Einheiten und Gebäude
- [x] **AP 4.7 – Soldaten:** realistisches Modell mit Uniform in Teamfarbe (Abzeichen, Helmband statt
  Vollfarbe), Animationen (Laufen, Sprinten, Ducken, Zielen, Nachladen, Sterben) über AnimationTree,
  Waffe in der Hand, Ego-Arme mit Waffe im Direktmodus
  *Umgesetzt: CC0-Soldatenmodell mit Skelett und Laufanimation, Teamfarbe als Überzug. Offen: eigene Animationen für Ducken, Nachladen, Sterben und Ego-Arme.*
- [x] **AP 4.8 – Fahrzeuge:** Panzer, Artillerie, Flak mit Ketten-/Radanimation, Turmbewegung, Schadensstufen
  (Rauch, Brand), Wrack nach der Zerstörung (passt zur Metall-Bergung)
  *Umgesetzt: T-34-Modell mit drehendem Turm, Schadensstufen (Rauch ab 50 %, Brand ab 25 %), ausbrennende Wracks, Fahrstaub. Artillerie und Flak behalten Platzhalter.*
- [x] **AP 4.9 – Luftfahrzeuge:** Hubschrauber mit drehendem Rotor und Abwind-Staub, Jet mit Nachbrenner
  *Umgesetzt: Hubschrauber- und MiG-29-Modell, eigener Rotor, Nachbrenner.*
- [x] **AP 4.10 – Gebäude:** HQ, Kaserne, Fabrik, Flugfeld, Graben, Turm, Panzersperre als Modelle; Baustellen-
  Darstellung (Gerüst wächst), Schadensstufen und Trümmer
  *Umgesetzt: Schadensstufen und Trümmer für alle Gebäude. Offen: eigene Gebäudemodelle und Baugerüst.*

### Block R – Effekte und Sound
- [x] **AP 4.11 – Waffeneffekte:** Mündungsfeuer, Leuchtspur, Einschläge je Material (Staub, Funken, Erde),
  Explosionen mit Partikeln, Rauch, Druckwelle, Kameraschütteln, Einschlagkrater als Decals
- [x] **AP 4.12 – Sound-Grundlage:** Audio-Busse (Effekte, Stimmen, Musik, Umgebung), 3D-Klang mit
  Dämpfung und Hall, Lautstärke im Optionsmenü
- [x] **AP 4.13 – Waffen- und Fahrzeugklänge:** Schüsse mit Nah-/Fernklang, Nachladen, Einschläge,
  Explosionen, Motoren nach Drehzahl, Ketten, Rotor, Jet
  *Synthetische Platzhalter für Panzermotor, Ketten, Jet und Einschläge.*
- [x] **AP 4.14 – Umgebung, Rückmeldungen und Musik:** Wind, Vögel, Wasser; Funksprüche der Einheiten
  („Verstanden“, „Feind gesichtet“), Warnungen („Basis wird angegriffen“), Menü- und Kampfmusik
  *Funksprüche als Untertitel mit Funkknacken (noch keine Sprachaufnahmen).*

### Block S – Karten
- [x] **AP 4.15 – Kartenformat:** Karte als eigene Szene mit `MapInfo`-Ressource (Name, Größe, Start-
  zonen, Start-Türme, Nachschubpunkte, Tageszeit, Wetter), Kartenauswahl im Hauptmenü, Kamera-Grenzen
  und Zoom aus der Karte statt fest
- [x] **AP 4.16 – Karte 1** (siehe docs/MAPS.md, Vorschlag „Flusstal“)
- [x] **AP 4.17 – Karte 2** (Vorschlag „Hafenstadt“)
- [x] **AP 4.18 – Karte 3** (Vorschlag „Gebirgspass“)
- [x] **AP 4.19 – Minikarte:** Übersicht unten links mit Nebel des Krieges, Einheiten, Nachschubpunkten;
  Klick verschiebt die Kamera, Rechtsklick gibt Befehle
  *Umgesetzt: Karten entstehen per Code (`ProceduralMap`); die Minikarte sitzt unten rechts, weil unten links
  schon die Auswahlanzeige steht. Gebirgspass hat statt eines Tunnels zwei Schluchten.*

### Block T – Abschluss
- [x] **AP 4.20 – Performance:** Profiling mit 100+ Einheiten auf der größten Karte, LOD, Sichtweiten-
  Culling, Physik-Ticks der KI staffeln
  *Umgesetzt: Größte Bremse war das Neubacken der Navmeshes nach jedem Bau (fast 1 s je Navmesh auf dem
  Gebirgspass), jetzt im Hintergrund. Zielsuche der KI zeitversetzt, Vegetation mit Sichtweiten. Test mit
  138 Einheiten auf dem Gebirgspass (lokal 56 Physik-Frames/s headless).*
- [x] **AP 4.21 – Release v0.5.0:** Gameplay-Video auf jeder Karte, Release-Notizen, Prüfliste
  *Video: Demo-Partie auf der Testkarte, danach Kartenrundgang (tools/demo/map_tour.tscn) mit Gefecht auf
  Flusstal, Hafenstadt und Gebirgspass.*

## Phase 4b – Vorzeigbar (v0.6.0)

Robins Rückmeldung nach v0.5.0: gleiche Einheiten schnell auswählen und Gruppen bilden, kürzere Bauzeiten,
schnellere Einnahme mit mehr Einheiten, KI verfährt sich an Kanten, Brücken nicht befahrbar, Optik weniger nach Demo.
Ein Pull Request für den ganzen Block.

- [x] **AP 4b.1 – Auswahl und Gruppen:** Doppelklick wählt alle sichtbaren eigenen Einheiten desselben Typs,
  Strg + Zahl speichert die Auswahl als Gruppe, Shift + Zahl ergänzt, Zahl wählt, zweimal Zahl springt mit der Kamera hin.
  *Übernehmen geht jetzt nur noch mit F (der Doppelklick ist für die Typauswahl).*
- [x] **AP 4b.2 – Tempo:** Bauzeiten etwa 40 % kürzer; Einnahme mit jeder weiteren Einheit schneller (bis fünffach).
- [x] **AP 4b.3 – Wegfindung und Kanten:** Brücken mit Auffahrten und Geländern; Einheiten steigen über Kanten bis
  0,6 m; Navmesh verbindet nur noch Stufen bis eine Zelle; Fahrzeuge meiden Hänge über 30°; Schluchten flacher;
  Containerterminal mit freiem Hof. Fahrtest `tools/nav_audit` (alle Karten, Panzer, Artillerie, Soldat) in der CI.
- [x] **AP 4b.4 – Optik:** Dunstschleier über dem Schlachtfeld entfernt, kräftigere Farben; Gebäude (HQ, Kaserne,
  Fabrik, Flugfeld) als echte Bauwerke mit Teamakzenten und Requisiten; Fluss ohne Nähte, Uferschaum am echten
  Ufer; dunkler Asphalt; dezente Startzonen; Geschütztürme aus Beton und Metall.

## Phase 4c – Bildstimmung und Marschordnung (v0.7.0)

Robins Wunsch: Optik an Battlefield 2 anlehnen (vorher Websuche nach Referenzen), ohne es nachzubauen; Einheiten sollen
sich in der Gruppe geordneter bewegen und nicht selbst blockieren. Ein Pull Request für den Block.

- [x] **AP 4c.1 – Bildstimmung:** Websuche und Auswertung (docs/ART_DIRECTION.md); warme Sonne mit Bloom, dunstiger
  Himmel, Sichtweiten-Dunst je Karte (klar aus der Kommandoansicht), Farbstimmung, gedeckte Landschaft, Tarnfarben
  für Einheiten, nüchterne Anzeigen. Standbilder-Werkzeug mit Ansicht aus Augenhöhe.
- [x] **AP 4c.2 – Marschordnung:** Formationsplätze ohne kreuzende Wege, Fahrzeuge hinter den Fußtruppen mit eigenem
  Abstand, gemeinsames Tempo der Gruppe, Abstandhalten und Ausweichen, wartende Soldaten machen Fahrzeugen Platz,
  Ankunft im Gedränge, breiterer Navmesh-Abstand zu Kanten. Marschtest `tools/group_audit` in der CI.

*Später (Phase 5+):* Speichern/Laden, Kampagne/Szenarien, Mehrspieler-Machbarkeit.
