class_name GroupSteering
extends RefCounted
## Rechnungen für geordnete Gruppenbewegung (testbar ohne Szene):
## - Abstand halten: sanftes Abstoßen von zu nahen Einheiten, damit sich niemand gegenseitig blockiert.
## - Gemeinsames Tempo: eine Gruppe läuft im Tempo der langsamsten Einheit, Vorläufer warten, Nachzügler holen auf.

## Zusätzlicher Sicherheitsabstand zwischen zwei Einheiten (m) beim Ausweichen.
const SEPARATION_MARGIN := 0.7
## Untergrenze des Gruppentempos (Anteil der eigenen Höchstgeschwindigkeit).
const MIN_SPEED_FACTOR := 0.25
## Vorläufer bremsen zusätzlich auf diesen Anteil.
const LEADER_SLOWDOWN := 0.7


## Abstoßung von Nachbarn: Richtung (waagerecht) weg von allen Einheiten, die näher als die Summe der Radien plus
## `margin` stehen. Je tiefer die Überlappung, desto stärker; größere Nachbarn (Panzer) schieben stärker.
## Länge des Ergebnisses ungefähr 0 bis 1 pro Nachbar.
static func separation(position: Vector3, radius: float, neighbor_positions: Array, neighbor_radii: Array,
		margin: float = SEPARATION_MARGIN) -> Vector3:
	var push := Vector3.ZERO
	for i in neighbor_positions.size():
		var other: Vector3 = neighbor_positions[i]
		var other_radius: float = neighbor_radii[i] if i < neighbor_radii.size() else radius
		var offset := Vector3(position.x - other.x, 0.0, position.z - other.z)
		var distance := offset.length()
		var wanted := radius + other_radius + margin
		if distance >= wanted:
			continue
		var away := offset / distance if distance > 0.001 else Vector3(1.0, 0.0, 0.0)
		var weight := clampf(other_radius / maxf(radius, 0.1), 0.5, 2.0)
		push += away * (1.0 - distance / wanted) * weight
	return push


## Mischt die Wegrichtung mit der Abstoßung. Die Einheit weicht seitlich aus, läuft aber nie rückwärts gegen ihren
## Weg; die Länge der Wegrichtung (= Tempo) bleibt erhalten.
static func blend(path_direction: Vector3, push: Vector3, strength: float = 1.0) -> Vector3:
	var amount := path_direction.length()
	if amount < 0.0001:
		return Vector3.ZERO
	var forward := path_direction / amount
	var result := forward + Vector3(push.x, 0.0, push.z) * strength
	var along := result.dot(forward)
	if along < 0.15:
		result += forward * (0.15 - along)
	return result.normalized() * amount


## Tempoanteil (0 bis 1) einer Einheit in einer Gruppe.
## own_speed/slowest_speed: Höchsttempo der Einheit und der langsamsten Einheit der Gruppe.
## own_remaining/group_remaining: Restweg der Einheit und durchschnittlicher Restweg der Gruppe (m).
## Wer mehr als `tolerance` hinter der Gruppe liegt, läuft mit voller Kraft; wer davor liegt, bremst.
static func speed_factor(own_speed: float, slowest_speed: float, own_remaining: float, group_remaining: float,
		tolerance: float = 4.0) -> float:
	if own_speed <= 0.0 or slowest_speed <= 0.0:
		return 1.0
	var base := clampf(slowest_speed / own_speed, MIN_SPEED_FACTOR, 1.0)
	var lag := own_remaining - group_remaining
	if lag > tolerance:
		return 1.0
	if lag < -tolerance:
		return maxf(base * LEADER_SLOWDOWN, MIN_SPEED_FACTOR)
	return base
