# Spieltest-Checkliste v0.3

Kurzer Durchgang (ca. 15 Minuten) für jede neue Testversion. Auffälligkeiten mit Version (Fenstertitel),
Schritt und, wenn möglich, Screenshot melden. Bei Abstürzen hilft die Logdatei
`%APPDATA%\Godot\app_userdata\ComConMIXBF\logs\godot.log`.

## Start, Menü und Update

- [ ] Hauptmenü erscheint, unten links steht die Version; „Gegner“ lässt Leicht/Normal/Schwer wählen.
- [ ] Gibt es eine neuere Version, erscheint oben rechts der Update-Hinweis; „Jetzt aktualisieren“ startet neu.
- [ ] Esc im Gefecht: Pausenmenü, Spiel steht; „Weiter“, „Hauptmenü“, „Beenden“ funktionieren.

## Basis und Wirtschaft

- [ ] Oben rechts: Nachschub mit Einkommen; Soldaten im Ring eines Nachschubpunkts nehmen ihn ein (Fahne steigt).
- [ ] HQ anklicken: „Kaserne bauen“ und „Fabrik bauen“; Vorschau grün/rot mit Grund, Linksklick baut, Rechtsklick/Esc bricht ab.
- [ ] Baustelle wächst, danach produziert das Gebäude; Warteschlange, Abbrechen (Erstattung) und Sammelpunkt (Rechtsklick).
- [ ] Fabrik ist ohne fertige Kaserne gesperrt („Benötigt: Kaserne“).

## Panzer

- [ ] Panzer befehligen: dreht erst, dann fährt er; setzt bei Zielen hinter sich zurück.
- [ ] Übernehmen: W/S fahren, A/D lenken, Maus dreht den Turm, Linksklick schießt (alle 3,5 s), Rechtsklick zoomt.
- [ ] E im Panzer: aussteigen; E als Soldat neben leerem Panzer: einsteigen. Leere Panzer lassen sich nicht übernehmen.
- [ ] Gewehre richten an Panzern kaum etwas aus, die Kanone tötet Soldaten mit einem Treffer.

## Neue Einheiten (Phase 3)

- [ ] Scharfschütze (Kaserne): Rechtsklick öffnet das Zielfernrohr, Geschosse fallen auf große Entfernung sichtbar ab.
- [ ] Artillerie (Fabrik): Strg + Rechtsklick auf den Boden befiehlt Feuer auf den Punkt; übernommen zeigt ein roter
      Ring den Einschlag; zu nahe Ziele (unter 35 m) werden nicht beschossen.
- [ ] Flugfeld (HQ, braucht Fabrik): baut Hubschrauber und Kampfjets.
- [ ] Hubschrauber übernehmen: Leertaste steigt, Strg sinkt, W/A/S/D fliegt, landet nur am Boden.
- [ ] Kampfjet übernehmen: W/S regeln den Schub, Maus lenkt, fliegt nie langsamer als die Mindestgeschwindigkeit.
- [ ] Flugabwehrpanzer (Fabrik): holt Luftfahrzeuge schnell herunter, gegen Bodenziele schwach;
      Gewehre und Panzerkanonen treffen Luftfahrzeuge kaum oder gar nicht.
- [ ] Panzer fahren um Ecken, ohne hängenzubleiben.

## Nebel und Gegner

- [ ] Kommandoansicht: Karte im Nebel, rote Einheiten nur in Sichtweite; rote Gebäude bleiben nach dem Entdecken sichtbar.
- [ ] Direktmodus: kein Nebel.
- [ ] Rot besetzt Nachschubpunkte, baut Fabrik und Flugfeld und schickt mit der Zeit größere Angriffswellen.
- [ ] Rot baut gemischte Truppen (Scharfschützen, Artillerie, Luftfahrzeuge) und antwortet auf eigene
      Hubschrauber mit Flugabwehr.
- [ ] Eigene Einheiten nahe der roten Basis: Rot verteidigt.
- [ ] Rechtsklick auf ein sichtbares feindliches Gebäude: die Auswahl greift es an.

## Sieg und Niederlage

- [ ] Rotes HQ zerstört: „Sieg!“ mit Ergebnismenü („Nochmal“, „Hauptmenü“).
- [ ] Eigenes HQ verloren: „Niederlage!“.

## Debug

- [ ] F3 zeigt FPS, Modus und Controller je Einheit. FPS im großen Gefecht notieren.
