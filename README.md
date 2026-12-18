# ComConMIXBF

Ein Einzelspieler-Strategiespiel, das klassische **Echtzeitstrategie aus der Vogelperspektive** mit dem
**Ego-Shooter-Erlebnis** großer Gefechte verbindet: Du planst die Schlacht von oben, bewegst Truppen und
erkundest die Karte – und springst jederzeit in eine deiner Einheiten, um selbst zu kämpfen. Vom einfachen
Soldaten über Sniper, Artillerie und Panzer bis zu Hubschrauber und Kampfjet.

> **Status:** Phase 0 – Grundgerüst. Die Testszene startet, Spielmechanik folgt in Phase 1.

## Kernidee

- **Kommandoansicht:** Karte von oben, Einheiten auswählen, Befehle geben, Lage überblicken.
- **Direktmodus:** Eine Einheit übernehmen und sie selbst steuern; die übrigen Einheiten handeln weiter nach Befehl.
- **Jederzeit wechseln:** zurück in die Kommandoansicht oder direkt in die nächste Einheit.

## Schnellstart

1. [Godot 4.8](https://godotengine.org/download) (Standard-Version, nicht .NET) herunterladen.
2. Repo klonen, in Godot **Importieren** → `project.godot` wählen.
3. **F5** startet die Testkarte.

### Fertige Testversion spielen

Unter [Releases](https://github.com/Flus1nator/ComConMIXBF/releases) liegt für jede Version ein Windows-Zip
(`ComConMIXBF.exe` entpacken und starten) und ein Linux-Archiv. Die Builds erzeugt der Workflow
`.github/workflows/release.yml` automatisch, sobald ein Release veröffentlicht wird.

Ab Version 0.1.0-alpha.2 prüft das Spiel beim Start selbst auf neue Versionen und kann sich mit einem Klick aktualisieren.

### Selbst bauen (Windows-Export)

1. Godot 4.8 und die passenden **Export-Vorlagen** installieren (Editor → *Editor* → *Export-Vorlagen verwalten* → *Herunterladen*).
2. Projekt öffnen, *Projekt* → *Exportieren* → Vorlage **Windows Desktop** wählen → *Projekt exportieren*.
   Ergebnis: eine einzelne `ComConMIXBF.exe` (die Spieldaten sind eingebettet).
3. Per Kommandozeile geht es auch:
   `godot --headless --path . --export-release "Windows Desktop" build/windows/ComConMIXBF.exe`

Für Releases ist das nicht nötig: Ein Merge einer neuen Version nach `main` baut und veröffentlicht automatisch
(siehe [CLAUDE.md](CLAUDE.md#versionen-releases-und-updates)). Spieltest-Checkliste: [docs/PLAYTEST.md](docs/PLAYTEST.md).

## Steuerung (Stand v0.6, frei belegbar unter Projekt → Projekteinstellungen → Eingabe)

| Kommandoansicht | | Direktmodus | |
|---|---|---|---|
| Kamera schwenken | WASD / Pfeiltasten | Laufen | WASD |
| Zoomen | Mausrad | Springen / Sprinten / Ducken | Leertaste / Shift / Strg |
| Drehen | Q / E, mittlere Maustaste | Schießen / Zielen / Nachladen | LMT / RMT / R |
| Auswählen / Befehl | LMT / RMT (Shift ergänzt) | Nächste / vorige Einheit | V / C |
| Gebäude anklicken: bauen, produzieren | LMT | Ein-/Aussteigen (Panzer) | E |
| Sammelpunkt / Gebäude angreifen | RMT | Panzer fahren | W/S fahren, A/D lenken |
| Artillerie: Feuer auf Position | Strg + RMT | Artillerie: Reichweite einstellen | Maus hoch/runter (roter Ring = Einschlag) |
| Alle Einheiten dieses Typs (sichtbar) | Doppelklick LMT | | |
| Gruppe speichern / ergänzen / wählen | Strg + 1–0 / Shift + 1–0 / 1–0 (zweimal: Kamera hin) | | |
| | | Hubschrauber: steigen / sinken | Leertaste / Strg |
| | | Kampfjet: Schub + / − | W / S (Maus lenkt) |
| **Einheit übernehmen** | **F** | **Zurück zur Kommandoansicht** | **Tab** |

**F3** zeigt die Debug-Anzeige (FPS, Modus, Controller je Einheit). **Esc** öffnet das Pausenmenü (im Baumodus: abbrechen). Ducken folgt später.

Tests und weitere Befehle: siehe [CLAUDE.md](CLAUDE.md#befehle).

## Roadmap

| Phase | Inhalt |
|---|---|
| 0 Grundgerüst ✅ | Projektstruktur, Arbeitsregeln, Plan |
| 1 Fundament ✅ | RTS-Kamera, Auswahl & Bewegung, Soldat mit Waffe, **Übernehmen/Zurückwechseln** → Testversion v0.1 |
| 2 Spielbarer Kern ✅ | Gegner-KI, Panzer, Sichtbereich, Ressource & Basisbau, Sieg/Niederlage → Testversion v0.2 |
| 3 Vielfalt | Sniper, Artillerie, Hubschrauber, Kampfjet |
| 4 Politur & Skalierung | Grafik, Sound, größere Karten, Performance; danach Mehrspieler prüfen |

Die Arbeitspakete für Phase 1 stehen in [docs/ROADMAP.md](docs/ROADMAP.md).

## Technik

Godot 4.8 · GDScript (statisch typisiert) · GUT für Tests · Architektur: jede Einheit hat getrennte
Controller für KI und Spieler, „Übernehmen“ tauscht nur Controller und Kamera. Details in [CLAUDE.md](CLAUDE.md).
