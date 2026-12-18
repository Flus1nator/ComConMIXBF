# Spieltest-Checkliste v0.1

Kurzer Durchgang (ca. 10 Minuten) für jede neue Testversion. Auffälligkeiten mit Version (Fenstertitel),
Schritt und, wenn möglich, Screenshot melden. Bei Abstürzen hilft die Logdatei
`%APPDATA%\Godot\app_userdata\ComConMIXBF\logs\godot.log`.

## Start und Update

- [ ] Spiel startet, Fenstertitel zeigt die erwartete Version.
- [ ] Gibt es eine neuere Version, erscheint oben rechts der Update-Hinweis; „Jetzt aktualisieren“ startet das Spiel neu mit der neuen Version.
- [ ] Ohne Internet startet das Spiel trotzdem normal.

## Kommandoansicht

- [ ] Je 6 blaue (Süden) und 6 rote (Norden) Soldaten stehen in ihren Startzonen.
- [ ] Kamera: WASD/Bildschirmrand schwenken, Mausrad zoomen, Q/E bzw. mittlere Maustaste drehen; die Kamera bleibt auf der Karte.
- [ ] Auswahl per Klick, Shift+Klick und Rechteck; unten links stehen Anzahl und Leben der Auswahl.
- [ ] Rechtsklick schickt die Auswahl in Formation los, um Hindernisse herum; Shift+Rechtsklick hängt Wegpunkte an.

## Kampf ohne Eingriff

- [ ] Alle Blauen in die rote Zone schicken: Bei Sichtkontakt bleiben sie stehen und schießen, die Roten schießen zurück.
- [ ] Hinter Bunkern und Mauern wird nicht geschossen.
- [ ] Ist eine Seite ausgelöscht, erscheint „Sieg!“ bzw. „Niederlage!“.

## Direktmodus

- [ ] F (oder Doppelklick) übernimmt den ausgewählten Soldaten mit Kameraflug.
- [ ] WASD, Maus, Leertaste, Shift funktionieren; Fadenkreuz, Leben und Munition sind sichtbar.
- [ ] Linksklick schießt (Dauerfeuer), R lädt nach, Gegner fallen nach 4 Treffern, eigene Soldaten nehmen keinen Schaden.
- [ ] V/C springen direkt in den nächsten/vorigen eigenen Soldaten; der verlassene kämpft per KI weiter.
- [ ] Tab führt zurück in die Kommandoansicht; stirbt der übernommene Soldat, geht es automatisch zurück.

## Debug

- [ ] F3 zeigt FPS, Modus und für jede Einheit, ob KI oder Spieler sie steuert.
- [ ] FPS bleiben im Gefecht flüssig (Wert notieren).
