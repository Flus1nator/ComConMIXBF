class_name UnitCycle
extends RefCounted
## Reihenfolge für das direkte Wechseln zwischen eigenen Einheiten (AP 1.13).
##
## Ist die aktuelle Einheit Teil einer Auswahl mit mindestens zwei Einheiten, wird
## durch die Auswahl geblättert (in Auswahlreihenfolge). Sonst durch alle eigenen
## Einheiten, sortiert nach Entfernung zur Einheit, bei der das Blättern begann.
## Die Reihenfolge bleibt fest, solange sich die Kandidaten nicht ändern; so springt
## „weiter“ nicht zwischen zwei Nachbarn hin und her.

var _order: Array[Node3D] = []
var _uses_selection: bool = false


## Nächste (step = +1) oder vorige (step = -1) Einheit nach `current`, oder null.
## candidates = alle lebenden eigenen Einheiten, selection = aktuelle Auswahl.
func step(current: Node3D, candidates: Array, selection: Array, direction: int) -> Node3D:
	var pool := _filter(candidates)
	if pool.is_empty():
		return null
	var preferred := _filter(selection.filter(func(u: Variant) -> bool: return pool.has(u)))
	var use_selection := preferred.size() >= 2 and preferred.has(current)
	var wanted: Array[Node3D] = preferred if use_selection else pool
	if use_selection != _uses_selection or not _order.has(current) or not _contains_all(_order, wanted):
		_order = build_order(current, wanted, use_selection)
		_uses_selection = use_selection
	else:
		# Nur Einheiten weggefallen (z. B. gefallen): Reihenfolge behalten.
		_order.assign(_order.filter(func(u: Variant) -> bool: return is_instance_valid(u) and wanted.has(u)))
	if _order.is_empty():
		return null
	var index := _order.find(current)
	if index < 0:
		return _order[0]
	var next_index := wrapi(index + signi(direction), 0, _order.size())
	var next := _order[next_index]
	return null if next == current else next


## Vergisst die gemerkte Reihenfolge (z. B. beim Wechsel in die Kommandoansicht).
func reset() -> void:
	_order.clear()
	_uses_selection = false


## Baut die Reihenfolge: Auswahl unverändert, sonst nach Entfernung zu `origin`.
static func build_order(origin: Node3D, units: Array[Node3D], keep_order: bool) -> Array[Node3D]:
	var result: Array[Node3D] = units.duplicate()
	if keep_order or origin == null or not is_instance_valid(origin):
		return result
	var center := origin.global_position
	result.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return center.distance_squared_to(a.global_position) < center.distance_squared_to(b.global_position))
	return result


static func _filter(units: Array) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for u: Variant in units:
		# Erst is_instance_valid: „is“ auf freigegebene Objekte erzeugt einen Fehler.
		if not is_instance_valid(u) or not (u is Node3D):
			continue
		if not (u as Node3D).is_queued_for_deletion():
			if u is Unit and not (u as Unit).is_alive():
				continue
			if not result.has(u):
				result.append(u)
	return result


## Enthält a alle Einheiten aus b?
static func _contains_all(a: Array[Node3D], b: Array[Node3D]) -> bool:
	for u in b:
		if not a.has(u):
			return false
	return true
