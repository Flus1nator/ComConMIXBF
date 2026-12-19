# CLAUDE.md – Arbeitsregeln für ComConMIXBF

Dieses Dokument ist die verbindliche Arbeitsgrundlage für Claude (und Menschen) in diesem Repo.
Bei Widerspruch zu älteren Notizen gilt diese Datei. Änderungen an Architekturregeln immer hier nachziehen.

## Projekt in einem Satz

Einzelspieler-Strategiespiel gegen KI: Man führt Truppen aus der Kommandoansicht (RTS, Vogelperspektive)
und kann jederzeit in eine eigene Einheit springen und sie selbst steuern (Ego-Perspektive), danach zurück
in die Kommandoansicht oder direkt in die nächste Einheit wechseln.

## Technik

- **Engine:** Godot 4.8 (stable), Renderer *Forward+*
- **Sprache:** GDScript mit **statischer Typisierung** überall (`var x: int`, `func f() -> void`)
- **Tests:** GUT 9.7.1 (`addons/gut`, Konfiguration `.gutconfig.json`) für Logik, eigener Headless-Rauchtest für Szenen
- **Plattform:** Windows/Linux-Desktop; Mehrspieler ist ausdrücklich **später** (Phase 4+)

## Befehle

`godot` steht für die Godot-4.8-Binärdatei (unter Windows z. B. `Godot_v4.8-stable_win64_console.exe`;
für Terminal-Ausgaben immer die `_console`-Variante verwenden).

| Zweck | Befehl |
|---|---|
| Editor öffnen | `godot --editor --path .` |
| Spiel starten | `godot --path .` |
| Import (nötig nach frischem Checkout, vor Headless-Läufen) | `godot --headless --path . --import` |
| Rauchtest Hauptszene | `godot --headless --path . -s res://tests/smoke/smoke_main_scene.gd` |
| GUT-Tests | `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json` |
| Fahrtest aller Karten | `godot --headless --fixed-fps 60 --path . res://tools/nav_audit/nav_audit.tscn` |
| Marschtest für Trupps | `godot --headless --fixed-fps 60 --path . res://tools/group_audit/group_audit.tscn` |
| Standbilder (Forward+, z. B. mit lavapipe + xvfb-run) | `godot --path . --resolution 1280x720 res://tools/shots/shots.tscn -- /ziel` |
| Alles zusammen | `GODOT=/pfad/zu/godot tools/check.sh` |

Exit-Code 0 = grün. Vor jedem Pull Request muss `tools/check.sh` grün sein (sofern Godot verfügbar ist).
Ist in der Arbeitsumgebung kein Godot verfügbar, das im PR klar sagen und manuelle Prüfschritte angeben.

## Ordnerstruktur

```
project.godot
src/
  main/          Einstiegsszene, Spielstart
  maps/          GameMap, MapInfo, MapCatalog; test_map/, river_valley/, harbor_town/, mountain_pass/
  core/          Autoloads: ModeManager, GameEvents, Settings (Grafik/Audio), UpdateService
  camera/        CommandCamera (RTS), Kamera-Übergänge
  world/         Licht/Atmosphäre (WorldLighting), terrain/, vegetation/, water/
  controllers/   UnitController (Basis), AIController, PlayerController
  units/         Unit-Basis + je Einheitentyp ein Unterordner (soldier/, tank/, …)
  buildings/     Building-Basis + je Gebäudetyp ein Unterordner (hq/, …)
  economy/       Nachschub: TeamEconomy, CaptureLogic, SupplyPoint, MatchEconomy
  components/    Wiederverwendbare Bausteine: Health, Weapon, Selectable, …
  weapons/       Waffenszenen und -logik
  ui/            HUD, Kommando-UI, Debug-Overlay
  data/          Ressourcen (.tres): UnitData, WeaponData, …
assets/          Modelle, Texturen, Sounds (mit Herkunft/Lizenz in assets/CREDITS.md)
addons/          Drittanbieter (z. B. addons/gut)
tests/
  smoke/         Headless-Rauchtests (SceneTree-Skripte, ohne GUT)
  unit/          GUT-Tests, Dateien heißen test_*.gd
docs/            ROADMAP.md und weitere Planung
tools/           Hilfsskripte (check.sh, …)
```

Ordner werden erst angelegt, wenn ein Arbeitspaket sie braucht. Szene (`.tscn`) und Skript (`.gd`)
einer Sache liegen nebeneinander.

## Architekturregeln (wichtig)

1. **Einheit ≠ Steuerung.** Eine Einheit (`Unit`, später `CharacterBody3D`/`VehicleBody3D`) enthält
   Körper, Komponenten und Fähigkeiten, aber **keinen** Eingabe- und **keinen** KI-Code.
2. **Genau ein aktiver Controller pro Einheit.** Jede Einheit hat einen `AIController` und kann
   vorübergehend einen `PlayerController` bekommen. Beide erben von `UnitController`
   (`src/controllers/unit_controller.gd`).
3. **Übernehmen = Controller tauschen + Kamera umschalten.** Nur der `ModeManager` darf das tun:
   `possess(unit)` deaktiviert den KI-Controller, aktiviert den Spieler-Controller und schaltet auf die
   Einheitenkamera; `release()` macht es rückgängig. Stirbt die übernommene Einheit, ruft der
   ModeManager automatisch `release()` auf. Es gibt genau einen `PlayerController`; er gehört dem
   ModeManager und wandert beim Übernehmen zur Einheit. Kameraflüge laufen über `CameraTransition`.
4. **Gleiche Schnittstelle für KI und Spieler.** Controller steuern Einheiten nur über Absichten
   („Intents“): `move_direction`, `look_direction`, `fire()`, `reload()`, `use_ability()`. KI und Spieler
   haben damit dieselben Möglichkeiten und Grenzen. Das erleichtert auch späteren Mehrspieler.
5. **Zwei Modi, ein Zustand.** `ModeManager.mode` ist `COMMAND` oder `DIRECT`. UI, Eingabe und Kamera
   reagieren auf das Signal `mode_changed`, statt den Modus selbst zu prüfen.
6. **Signale nach oben, Aufrufe nach unten.** Kinder rufen Eltern nicht direkt auf. Globale Ereignisse
   (Einheit gestorben, Sieg …) laufen sparsam über das Autoload `GameEvents`.
7. **Daten in Ressourcen.** Werte wie Leben, Tempo, Schaden, Reichweite liegen in `.tres`-Dateien
   (`UnitData`, `WeaponData`), nicht im Code. Balancing ohne Codeänderung.
8. **Testbare Logik.** Rechnungen (Auswahlrechteck, Schaden, Kamera-Begrenzung, Zielwahl) gehören in
   statische Funktionen oder `RefCounted`-Klassen und bekommen GUT-Tests. Szenen bleiben dünn.
9. **Gebäude und Wirtschaft.** Gebäude (`Building`, `StaticBody3D`) haben wie Einheiten Team, Leben und
   keinen Eingabe-/KI-Code. Die Wirtschaft (`MatchEconomy`) gehört zur Partie-Szene, nicht zu einem Autoload,
   damit „Nochmal“ alles sauber zurücksetzt. Ein Team ist besiegt, wenn sein HQ fällt oder es weder Einheiten
   noch Produktionsgebäude hat (`MatchRules`). Bewaffnete Verteidigung (Schützengraben, Geschützturm) ist eine
   **stationäre Einheit** (`DefenseStructure`, `UnitData.is_structure`): Sie wird über das Baumenü errichtet
   (`BuildingData` mit ihrer Szene), hat AI- und Spieler-Controller wie jede Einheit, nimmt aber keine
   Marschbefehle an und gehört nicht zu KI-Wellen. Unbewaffnete Hindernisse (Panzersperre) sind Gebäude; `BuildingData.explosive_only`
   lässt nur Waffen mit Sprengwirkung wirken, `dismantle_time` erlaubt feindlichen Soldaten den Abbau.
   Jede Basis startet mit den Türmen an den Markern `StartDefenses` der Karte. Verteidigung zählt für die
   Siegbedingung nicht als Einheit. Kein Gebäude darf Ausgänge von Produktionsgebäuden zustellen.
   Wasser (`WaterBody`) bremst Infanterie über `Unit.terrain_speed_factor`; Bodenfahrzeuge stoßen an eine Sperre
   auf Physikebene 5 (`vehicle_blocker`) und umfahren Wasser, weil die Karte es im Fahrzeug-Navmesh ausspart.
10. **Zwei Rohstoffe.** Geld (`TeamEconomy.money`) bezahlt Truppen und Gebäude und kommt stetig aus Grundeinkommen
   und Nachschubpunkten. Metall (`TeamEconomy.metal`) bezahlt Fahrzeuge (`UnitData.metal_cost`) und kommt nur durch
   Bergung zerstörter feindlicher Fahrzeuge (`MatchEconomy`) plus eine kleine Notreserve. Beide haben eine
   Obergrenze. Balancing-Grenzen stehen als Tests in `tests/unit/test_balance.gd` (Rechnungen in `BalanceMath`).
11. **Befehle und Anzeigen.** Ein Rechtsklick auf einen sichtbaren Feind wird zu `AIController.attack(ziel)`. Das
   ersetzt immer alle Befehle, hat Vorrang vor näheren Feinden, und nach dem Abschuss wählt die KI selbst das nächste
   Ziel in Sichtweite (`pick_next_target`). Lebensbalken und roter Zielkreis sind reine Darstellung
   (`StatusMarkers` an Unit/Building). Gesteuert werden sie von Auswahl, `AttackMarkers` und HUD, nie von der Spiellogik.
12. **Karten.** Jede Karte erbt von `GameMap` und hat eine `MapInfo` (`src/data/maps/*.tres`, Liste in
   `MapCatalog`). Grenzen, Zoom, Licht, Nebel, Sichtweiten-Dunst, Farbstimmung und Minikarte kommen aus der Karte,
   nie aus festen Zahlen. Die Bildstimmung (Battlefield-2-artig, nicht nachgebaut) steht in docs/ART_DIRECTION.md;
   der Dunst rückt mit der Kamerahöhe nach hinten, damit über dem Schlachtfeld kein Schleier liegt.
   `MatchSetup` tauscht den Knoten „Map“ in main.tscn vor dem Start gegen die gewählte Karte. Neue Karten bauen
   ihren Inhalt in `_build_layout()` mit den Helfern von `ProceduralMap`; alles Blockierende liegt unter „Navigation“.
   Navmeshes werden nur beim Kartenstart synchron gebacken; im Spiel `GameMap.rebake_navigation()` (Hintergrund).
13. **Kanten und Wegfindung.** Die Navmeshes verbinden Stufen nur bis eine Zelle (`GameMap.NAV_MAX_CLIMB`), Fahrzeuge
   nur Hänge bis `GameMap.VEHICLE_MAX_SLOPE`. Bodeneinheiten steigen per `Unit.move_with_step()` über Kanten bis
   `UnitData.step_height`. Erhöhte Flächen (Brücken, Rampen) bekommen Auffahrten und seitliche Geländer
   (`ProceduralMap.add_bridge`/`add_ramp`), damit niemand seitlich hinaufsteigt oder abstürzt. Nach Kartenänderungen
   muss `tools/nav_audit` grün sein (läuft in der CI). Fußtruppen-Navmeshes werden mit `GameMap.NAV_AGENT_RADIUS`
   (0,75 m, größer als die Kapsel) gebacken, damit Pfade Kanten mit Abstand umrunden.
   **Gruppen:** `CommandOrders.order_move` verteilt Formationsplätze ohne kreuzende Wege (`FormationMath`), stellt
   Fahrzeuge hinter die Fußtruppen und gibt allen eine gemeinsame `MoveGroup` (Tempo der langsamsten Einheit).
   Der `AIController` weicht Nachbarn aus (`GroupSteering`), nicht aber an Pfadecken; im Gedränge kurz vor dem Ziel gilt
   eine Einheit als angekommen. `tools/group_audit` prüft das (läuft in der CI).
14. **Auswahl.** Doppelklick = alle sichtbaren eigenen Einheiten desselben Typs, Gruppen (`ControlGroups`) über
   Strg/Shift + Zahl. Gebäude sehen nach `BuildingData.visual_style` aus (`BuildingVisuals`), Teamfarbe nur als Akzent.
15. **Keine Netzwerkannahmen jetzt, aber keine Sackgassen.** Spielzustand ändert sich nur in der
   Spiellogik, nie direkt im Eingabe-Code.

## Code-Konventionen

- Offizieller GDScript-Styleguide; Einrückung mit **Tabs**.
- Bezeichner (Klassen, Funktionen, Variablen, Signale, Input-Aktionen) auf **Englisch**;
  Kommentare, Doku, Commit-Nachrichten und PR-Texte auf **Deutsch**.
- Dateien `snake_case.gd`/`.tscn`, Klassen `PascalCase` mit `class_name`, Konstanten `UPPER_SNAKE_CASE`,
  private Member mit `_`-Präfix.
- Öffentliche Funktionen bekommen einen `##`-Doc-Kommentar.
- Keine Warnungen aus dem Editor einchecken (ungenutzte Variablen mit `_` präfixen).
- Eingaben nur über benannte Input-Aktionen aus `project.godot` (z. B. `cmd_select`, `possess`),
  nie über feste Tasten im Code.
- Platzhaltergrafik (CSG, Primitive) ist ausdrücklich erwünscht, bis die Mechanik steht.

## Versionen, Releases und Updates

- Die Spielversion steht in `project.godot` unter `application/config/version` (SemVer, z. B. `0.1.0-alpha.2`).
- **Ein Release entsteht durch Merge nach `main`:** Version in `project.godot` erhöhen und
  `docs/releases/v<version>.md` anlegen. `.github/workflows/release.yml` sieht beim Push auf `main` die neue
  Version ohne Tag, baut Windows/Linux, legt Tag und Release an (Vorabversion, wenn die Version ein `-` enthält)
  und hängt die Downloads an. Ohne Notizdatei oder bei schon vorhandenem Tag passiert nichts.
- **Vor jedem Release** die Version in `project.godot` auf genau den Tag (ohne `v`) setzen, sonst bietet der
  Updater dieselbe Version immer wieder an.
- `UpdateService` (Autoload, `src/update/`) prüft nur im exportierten Spiel die GitHub-Releases-API. Fehler dürfen
  den Start nie blockieren. Der Dateitausch läuft über ein Hilfsskript (`UpdateScript`) nach dem Beenden.
- Die Dateinamen der Downloads (`ComConMIXBF-<tag>-windows.zip`, `-linux.tar.gz`) sind Teil der Update-Schnittstelle.

## Arbeitsweise mit Claude

- **Ein Arbeitspaket (AP) = ein Branch = ein Pull Request.** Die APs stehen in `docs/ROADMAP.md`.
  Ausnahme Phase 4: ein Pull Request pro Block (Robins Entscheidung).
- **Optik:** Anzeigen nutzen `HudStyle`; Einheitenmodelle tragen Tarnfarben (`Teams.model_tint`), Signalfarben
  (`Teams.color_of`) nur für Markierungen, Minikarte und Akzente.
- **Assets:** Jede Datei unter `assets/` braucht eine Zeile in `assets/CREDITS.md` (Test `test_assets.gd`).
  Größenbudget statt Git LFS. Grafikqualität kommt aus `GraphicsSettings`, nie fest im Code.
- Vor dem Start: AP und Abnahmekriterien lesen; bei Unklarheit die wahrscheinlichste Auslegung
  wählen und im PR nennen.
- Im PR: was geändert wurde, **manuelle Prüfschritte** (Claude sieht das gerenderte Spiel nicht),
  Testergebnis, ggf. offene Punkte. Im AP in `docs/ROADMAP.md` das Kästchen abhaken.
- Robin spielt jeden Stand an und gibt Rückmeldung; Feedback wird als neue APs oder Fixes erfasst.
- Neue Architekturentscheidungen hier in CLAUDE.md festhalten.
