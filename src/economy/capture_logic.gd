class_name CaptureLogic
extends RefCounted
## Einnahme von Nachschubpunkten (reine Logik).
##
## `control` läuft von -1 (Rot hält) über 0 (neutral) bis +1 (Blau hält).
## Ist nur ein Team am Punkt, verschiebt es control in seine Richtung; jede weitere Einheit im Kreis
## beschleunigt die Einnahme (eine Einheit braucht `capture_time`, n Einheiten n-mal so schnell, höchstens fünffach). Sind beide oder keines da, bleibt control stehen.
## Ein gehaltener Punkt wird erst neutral (control erreicht 0) und dann vom anderen Team eingenommen.

const NO_TEAM := -1
const MAX_SPEED_FACTOR := 5
## Rundungstoleranz: aufsummierte Schritte erreichen ±1 sonst evtl. nie ganz.
const EPSILON := 0.0001


## Neuer control-Wert nach `delta` Sekunden.
static func step(control: float, blue_count: int, red_count: int, delta: float, capture_time: float) -> float:
	if capture_time <= 0.0 or delta <= 0.0:
		return control
	var direction := 0.0
	var count := 0
	if blue_count > 0 and red_count == 0:
		direction = 1.0
		count = blue_count
	elif red_count > 0 and blue_count == 0:
		direction = -1.0
		count = red_count
	if direction == 0.0:
		return control
	var speed := float(speed_factor(count)) / capture_time
	var result := clampf(control + direction * speed * delta, -1.0, 1.0)
	if absf(result) > 1.0 - EPSILON:
		result = signf(result)
	elif absf(result) < EPSILON:
		result = 0.0
	return result


## Tempofaktor der Einnahme bei `count` Einheiten eines Teams (0 = keine Einnahme).
static func speed_factor(count: int) -> int:
	return clampi(count, 0, MAX_SPEED_FACTOR)


## Besitzer nach einer control-Änderung.
static func owner_after(previous_owner: int, control: float) -> int:
	if control >= 1.0:
		return Teams.Team.BLUE
	if control <= -1.0:
		return Teams.Team.RED
	if previous_owner == Teams.Team.BLUE and control <= 0.0:
		return NO_TEAM
	if previous_owner == Teams.Team.RED and control >= 0.0:
		return NO_TEAM
	return previous_owner
