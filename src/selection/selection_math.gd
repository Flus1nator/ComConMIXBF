class_name SelectionMath
extends RefCounted
## Reine Rechenfunktionen der Auswahl (testbar ohne Szene).

## Ab dieser Mausstrecke (Pixel) gilt ein Klick als Ziehen.
const DRAG_THRESHOLD := 6.0


## Normalisiertes Rechteck aus zwei beliebigen Eckpunkten.
static func rect_from_points(a: Vector2, b: Vector2) -> Rect2:
	var top_left := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	return Rect2(top_left, (a - b).abs())


static func is_drag(start: Vector2, end: Vector2, threshold: float = DRAG_THRESHOLD) -> bool:
	return start.distance_to(end) >= threshold


## Einheiten, deren Bildschirmposition im Rechteck liegt.
## project(unit) liefert die Bildschirmposition (Vector2) oder null, wenn die
## Einheit hinter der Kamera ist.
static func units_in_rect(units: Array, rect: Rect2, project: Callable) -> Array:
	var result: Array = []
	for unit in units:
		var screen = project.call(unit)
		if screen is Vector2 and rect.grow(0.5).has_point(screen):
			result.append(unit)
	return result


## Neue Auswahl nach einer Aktion.
## additive = Shift gedrückt: Klick schaltet um, Rechteck ergänzt.
## toggle = es war ein Einzelklick.
static func combine(current: Array, picked: Array, additive: bool, toggle: bool) -> Array:
	if not additive:
		return picked.duplicate()
	var result := current.duplicate()
	for unit in picked:
		if result.has(unit):
			if toggle:
				result.erase(unit)
		else:
			result.append(unit)
	return result


## Einheiten vom selben Typ (gleiche UnitData) wie `reference`, z. B. für den Doppelklick.
static func same_type(units: Array, reference: Object) -> Array:
	if reference == null:
		return []
	var wanted: Variant = reference.get("data")
	return units.filter(func(u): return u is Object and is_instance_valid(u) and (u as Object).get("data") == wanted)
