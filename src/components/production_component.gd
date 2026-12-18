class_name ProductionComponent
extends Node
## Produktion eines Gebäudes: Warteschlange, Sammelpunkt, fertige Einheiten.
## Erzeugt selbst keine Einheiten, sondern meldet sie per Signal nach oben (Architekturregel 6);
## die Partie-Szene erzeugt sie am Ausgang und schickt sie zum Sammelpunkt.

## Eine Einheit ist fertig. spawn = Ausgang des Gebäudes, rally = Sammelpunkt.
signal unit_ready(data: UnitData, spawn: Transform3D, rally: Vector3)
## Warteschlange hat sich geändert (für die UI).
signal queue_changed

## Einheiten, die hier gebaut werden können.
@export var options: Array[UnitData] = []
## Abstand des Ausgangs vor der Gebäudefront (m); für Fahrzeuge größer.
@export var exit_distance: float = 2.5

var queue := ProductionQueue.new()
## Nachschub-Konto des Besitzers (von der Partie-Szene gesetzt).
var account: TeamEconomy
## Sammelpunkt (global). Wird beim ersten Abfragen vor das Gebäude gelegt.
var rally_point: Vector3
var _has_rally := false


func _physics_process(delta: float) -> void:
	if queue.items.is_empty() or not is_ready():
		return
	var finished := queue.tick(delta)
	for data in finished:
		unit_ready.emit(data, get_spawn_transform(), get_rally_point())
	if not finished.is_empty():
		queue_changed.emit()


## Reiht eine Einheit ein (bezahlt sofort). false = nicht möglich.
func order_unit(data: UnitData) -> bool:
	if not options.has(data) or not is_ready():
		return false
	var ok := queue.enqueue(data, account)
	if ok:
		queue_changed.emit()
	return ok


## Bricht den letzten Auftrag ab (Erstattung).
func cancel_last() -> void:
	if queue.cancel_last(account) != null:
		queue_changed.emit()


## Kann produziert werden? (Gebäude fertig gebaut.)
func is_ready() -> bool:
	var building := get_parent() as Building
	return building == null or building.is_complete()


func set_rally_point(point: Vector3) -> void:
	rally_point = point
	_has_rally = true


func get_rally_point() -> Vector3:
	if not _has_rally:
		var spawn := get_spawn_transform()
		return spawn.origin - spawn.basis.z * 6.0
	return rally_point


## Ausgang vor der Front des Gebäudes (Front = -Z des Gebäudes), Blick nach vorn.
func get_spawn_transform() -> Transform3D:
	var building := get_parent() as Node3D
	if building == null or not building.is_inside_tree():
		return Transform3D.IDENTITY
	var depth := 8.0
	var data: Variant = building.get("data")
	if data is BuildingData:
		depth = (data as BuildingData).size.z
	var forward := -building.global_basis.z.normalized()
	var origin := building.global_position + forward * (depth * 0.5 + exit_distance) + Vector3.UP * 0.1
	return Transform3D(Basis.looking_at(forward, Vector3.UP), origin)
