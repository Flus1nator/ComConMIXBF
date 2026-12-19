class_name MoveGroup
extends RefCounted
## Gemeinsamer Bewegungsbefehl mehrerer Einheiten (von `CommandOrders.order_move` angelegt).
## Jede Einheit trägt die Gruppe im Befehl ("group"); daraus berechnet sie ihr Tempo (`GroupSteering.speed_factor`).

## Mitglieder (Units). Ungültige oder abgezogene Einheiten werden beim Rechnen übersprungen.
var members: Array = []
## Höchsttempo der langsamsten Einheit (m/s).
var slowest_speed: float = 0.0

var _remaining_frame: int = -1
var _remaining_mean: float = 0.0


func _init(units: Array = []) -> void:
	members = units.duplicate()
	slowest_speed = 0.0
	for u: Variant in members:
		if u is Unit and (u as Unit).data != null:
			var speed := (u as Unit).data.move_speed
			slowest_speed = speed if slowest_speed <= 0.0 else minf(slowest_speed, speed)


## Durchschnittlicher waagerechter Restweg (m) aller Mitglieder, die noch diesen Gruppenbefehl ausführen.
## Wird höchstens einmal pro Physikschritt neu berechnet.
func mean_remaining() -> float:
	var frame := Engine.get_physics_frames()
	if frame == _remaining_frame:
		return _remaining_mean
	_remaining_frame = frame
	var total := 0.0
	var count := 0
	for u: Variant in members:
		if not is_instance_valid(u) or not (u is Unit):
			continue
		var unit := u as Unit
		var ai := unit.ai_controller as AIController
		if ai == null or not unit.is_alive():
			continue
		var order := ai.get_current_order()
		if order.get("group") != self:
			continue
		total += remaining_of(unit, order["target"])
		count += 1
	_remaining_mean = total / count if count > 0 else 0.0
	return _remaining_mean


## Waagerechter Abstand einer Einheit zu ihrem Ziel (m).
static func remaining_of(unit: Node3D, target: Vector3) -> float:
	return Vector2(target.x - unit.global_position.x, target.z - unit.global_position.z).length()


## Tempoanteil für ein Mitglied (1 = volle Geschwindigkeit).
func speed_factor_for(unit: Unit, target: Vector3) -> float:
	if members.size() < 2 or unit.data == null:
		return 1.0
	return GroupSteering.speed_factor(unit.data.move_speed, slowest_speed, remaining_of(unit, target),
		mean_remaining())
