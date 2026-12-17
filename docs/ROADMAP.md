# Roadmap

Ziel: so schnell wie möglich eine **spielbare Testversion**, die das Kernerlebnis beweist
(Kommandoansicht ↔ selbst gesteuerte Einheit), danach schrittweiser Ausbau.

| Phase | Ziel | Ergebnis |
|---|---|---|
| **0 Grundgerüst** ✅ | Projekt, Regeln, Plan | Lauffähige leere Testszene, CLAUDE.md, diese Roadmap |
| **1 Fundament** | Kernmechanik beweisen | Soldaten befehligen, übernehmen, schießen, zurückwechseln (**v0.1**) |
| **2 Spielbarer Kern** | Eine echte Partie | Gegner-KI, Panzer, Sichtbereich/Nebel, Ressource + Basisbau, Sieg/Niederlage (**v0.2**) |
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

- [ ] **AP 1.3 – Testkarte mit Navigation**
  - Karte ca. 200 × 200 m: Boden, ein paar Hügel/Rampen, Deckung (Mauern, Bunker), zwei Startzonen (Team Blau/Rot)
  - `NavigationRegion3D` mit gebackenem Navmesh
  - *Abnahme:* Navmesh deckt begehbare Flächen ab (im Editor sichtbar), Rauchtest grün

### Block B – Kommandoansicht

- [ ] **AP 1.4 – RTS-Kamera**
  - Schwenken (WASD + Bildschirmrand), Zoomen (Mausrad, mit Neigung), Drehen (Q/E oder mittlere Maustaste)
  - Begrenzung auf Kartenbereich, Geschwindigkeit abhängig von der Zoomstufe
  - *Abnahme:* GUT-Tests für Begrenzungs- und Zoomrechnung; Kamera fühlt sich flüssig an

- [ ] **AP 1.5 – Einheiten-Basis**
  - `Unit` (Basisszene), `UnitData`-Ressource (Name, Team, max. Leben, Tempo), `HealthComponent`
    (`take_damage()`, `heal()`, Signale `health_changed`, `died`), Teamzugehörigkeit
  - *Abnahme:* GUT-Tests für HealthComponent (Schaden, Tod, kein Leben unter 0)

- [ ] **AP 1.6 – Soldat und KI-Controller-Grundgerüst**
  - Soldaten-Szene (Kapsel-Platzhalter, Kollision, `NavigationAgent3D`, Kopf-Kamera-Punkt)
  - `AIController` mit leerer Befehlsliste, standardmäßig aktiv
  - Je 5 blaue und 5 rote Soldaten auf der Testkarte
  - *Abnahme:* Soldaten stehen auf der Karte, Rauchtest grün

- [ ] **AP 1.7 – Auswahl**
  - Linksklick wählt aus, Shift ergänzt, Ziehen erzeugt Auswahlrechteck; Auswahlring unter Einheiten
  - Nur eigene Einheiten auswählbar; `SelectionManager`
  - *Abnahme:* GUT-Test für Rechteck-Auswahl (Bildschirm → Einheiten); manuell: Auswahl sichtbar

- [ ] **AP 1.8 – Bewegungsbefehle**
  - Rechtsklick auf Boden = Bewegungsbefehl an Auswahl; Formation mit Abständen; Zielmarker
  - `AIController` führt Befehl über `NavigationAgent3D` aus (Intents: `move_direction`)
  - *Abnahme:* GUT-Test für Formationsversatz; manuell: Trupp läuft um Hindernisse herum

### Block C – Direkte Steuerung (Kernfeature)

- [ ] **AP 1.9 – Spieler-Controller Infanterie**
  - `PlayerController`: Ego-Perspektive, WASD, Maus-Umsehen, Springen, Sprinten
  - Nutzt dieselben Intents wie der `AIController` (Architekturregel 4)
  - Zum Testen: Debug-Taste übernimmt fest einen Soldaten
  - *Abnahme:* Steuerung fühlt sich wie ein Shooter an, keine Kollisionsfehler

- [ ] **AP 1.10 – Übernehmen und Zurückwechseln** 🎯 *Meilenstein „Kernmechanik“*
  - In der Kommandoansicht: ausgewählte Einheit mit `possess` (z. B. F) oder Doppelklick übernehmen
  - `ModeManager.possess(unit)`: KI-Controller aus, Spieler-Controller an, weicher Kameraflug in die Einheit, Maus einfangen
  - `release` (z. B. Tab): zurück in die Kommandoansicht, KI übernimmt wieder, Kamera zentriert auf die Einheit
  - Tod der übernommenen Einheit → automatisch zurück in die Kommandoansicht
  - *Abnahme:* GUT-Tests für possess/release/Tod; manuell: beliebig oft hin- und herwechseln ohne Fehler

### Block D – Kampf

- [ ] **AP 1.11 – Waffe und Schaden**
  - `WeaponData`-Ressource (Schaden, Feuerrate, Reichweite, Magazin, Nachladezeit) und Hitscan-Waffe
  - Mündungsfeuer/Treffer als einfache Platzhalter-Effekte, Schaden an `HealthComponent`
  - *Abnahme:* GUT-Tests für Feuerrate/Magazin/Nachladen; manuell: Gegner kann erschossen werden

- [ ] **AP 1.12 – Einfache Kampf-KI**
  - `AIController`-Zustände: *untätig*, *bewegen*, *angreifen* (nächster Feind in Reichweite und Sicht)
  - Rote Soldaten verteidigen ihre Startzone, blaue greifen nach Befehl an
  - *Abnahme:* GUT-Test Zielwahl; manuell: Gefecht zweier Trupps läuft ohne Eingriff ab

- [ ] **AP 1.13 – Direkt zwischen Einheiten wechseln**
  - Im Direktmodus mit `next_unit`/`prev_unit` direkt in die nächste eigene Einheit springen
    (Reihenfolge: Auswahl, sonst Entfernung)
  - *Abnahme:* GUT-Test Reihenfolge; manuell: Wechsel ohne Umweg über die Kommandoansicht

### Block E – Testversion v0.1

- [ ] **AP 1.14 – HUD**
  - Direktmodus: Fadenkreuz, Leben, Munition, Hinweis „Tab: Kommandoansicht“
  - Kommandomodus: Anzahl/Leben der ausgewählten Einheiten, Hinweis „F: Übernehmen“

- [ ] **AP 1.15 – Testszenario, Debug-Overlay, Windows-Build** 🎯 *Meilenstein v0.1*
  - Debug-Overlay (F3): FPS, Modus, Controller je Einheit
  - Testszenario: 6 blaue gegen 6 rote Soldaten, einfache Siegmeldung, wenn eine Seite ausgelöscht ist
  - Export-Vorlage Windows, Build-Anleitung in README; kurze Spieltest-Checkliste in `docs/PLAYTEST.md`

---

## Phase 2–4 (grob, wird vor Start detailliert)

**Phase 2 – Spielbarer Kern:** Gegner-Kommandant-KI (Ziele, Angriffswellen) · Panzer als erstes Fahrzeug
(Fahrzeug-Controller, Ein-/Aussteigen) · Sichtbereich und Nebel des Krieges · eine Ressource + Hauptquartier +
Kaserne/Fabrik (Einheiten bauen) · Sieg/Niederlage · Hauptmenü und Pause.

**Phase 3 – Vielfalt:** Sniper (Zielfernrohr, Ballistik) · Artillerie (indirektes Feuer, Zielmarkierung aus der
Kommandoansicht) · Hubschrauber (Flugsteuerung, Landen) · Kampfjet (schnelle Flugsteuerung, Anflüge) ·
Luftabwehr als Gegenspieler.

**Phase 4 – Politur & Skalierung:** echte Modelle und Animationen, Sound, Effekte · größere Karten, LOD,
Performance für viele Einheiten · Einstellungen, Speichern · Kampagne/Szenarien · Mehrspieler-Machbarkeit.
