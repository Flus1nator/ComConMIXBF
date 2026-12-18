class_name SupplyPoint
extends Node3D
## Nachschubpunkt auf der Karte: Soldaten nehmen ihn durch Anwesenheit ein (CaptureLogic).
## Das gehaltene Team bekommt zusätzliches Einkommen (MatchEconomy zählt die Punkte).

## Besitzer hat gewechselt (CaptureLogic.NO_TEAM = neutral).
signal owner_changed(new_owner: int)

const NEUTRAL_COLOR := Color(0.75, 0.75, 0.7)

@export var data: EconomyData = preload("res://src/data/economy/default_economy.tres")
## Anzeigename (HUD, Log).
@export var display_name: String = "Nachschubpunkt"

## -1 (Rot) … 0 (neutral) … +1 (Blau).
var control: float = 0.0
var owner_team: int = CaptureLogic.NO_TEAM

var _ring_material: StandardMaterial3D
var _flag_material: StandardMaterial3D
var _flag: MeshInstance3D
var _speed_label: Label3D


func _ready() -> void:
	add_to_group("supply_points")
	_build()
	_update_visuals()


func _physics_process(delta: float) -> void:
	var counts := count_units_in_radius()
	advance(delta, counts[0], counts[1])


## Rechnet die Einnahme für `delta` Sekunden mit den gegebenen Anzahlen weiter.
func advance(delta: float, blue_count: int, red_count: int) -> void:
	var new_control := CaptureLogic.step(control, blue_count, red_count, delta, data.capture_time)
	_update_speed_label(new_control, blue_count, red_count)
	if is_equal_approx(new_control, control):
		return
	control = new_control
	var new_owner := CaptureLogic.owner_after(owner_team, control)
	if new_owner != owner_team:
		owner_team = new_owner
		owner_changed.emit(owner_team)
		print("[SupplyPoint] %s gehört jetzt %s" % [display_name, _owner_name()])
	_update_visuals()


## Lebende Einheiten je Team im Einnahmeradius (waagerechter Abstand): [blau, rot].
func count_units_in_radius() -> Array[int]:
	var result: Array[int] = [0, 0]
	if not is_inside_tree():
		return result
	var center := global_position
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit == null or not unit.is_alive() or unit.is_queued_for_deletion():
			continue
		var offset := unit.global_position - center
		if Vector2(offset.x, offset.z).length() > data.capture_radius or absf(offset.y) > 4.0:
			continue
		result[0 if unit.team == Teams.Team.BLUE else 1] += 1
	return result


func _owner_name() -> String:
	return "niemandem" if owner_team == CaptureLogic.NO_TEAM else Teams.name_of(owner_team as Teams.Team)


## Zeigt während der Einnahme das Tempo („×3“), wenn mehrere Einheiten im Kreis stehen.
func _update_speed_label(new_control: float, blue_count: int, red_count: int) -> void:
	if _speed_label == null:
		return
	var count := blue_count if red_count == 0 else (red_count if blue_count == 0 else 0)
	var factor := CaptureLogic.speed_factor(count)
	var moving := not is_equal_approx(new_control, control)
	_speed_label.visible = moving and factor > 1
	if _speed_label.visible:
		_speed_label.text = "×%d" % factor
		_speed_label.modulate = Teams.color_of(Teams.Team.BLUE if blue_count > 0 else Teams.Team.RED).lightened(0.3)


func _build() -> void:
	var ring := MeshInstance3D.new()
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = data.capture_radius
	ring_mesh.bottom_radius = data.capture_radius
	ring_mesh.height = 0.06
	ring.mesh = ring_mesh
	_ring_material = StandardMaterial3D.new()
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = _ring_material
	ring.position.y = 0.05
	add_child(ring)

	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.08
	pole_mesh.height = 6.0
	pole.mesh = pole_mesh
	pole.position.y = 3.0
	add_child(pole)

	_flag = MeshInstance3D.new()
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(1.6, 1.0, 0.05)
	_flag.mesh = flag_mesh
	_flag_material = StandardMaterial3D.new()
	_flag.material_override = _flag_material
	add_child(_flag)

	_speed_label = Label3D.new()
	_speed_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_speed_label.font_size = 96
	_speed_label.outline_size = 18
	_speed_label.pixel_size = 0.01
	_speed_label.no_depth_test = true
	_speed_label.position.y = 7.2
	_speed_label.visible = false
	add_child(_speed_label)


func _update_visuals() -> void:
	if _ring_material == null:
		return
	var color := NEUTRAL_COLOR
	if owner_team != CaptureLogic.NO_TEAM:
		color = Teams.color_of(owner_team as Teams.Team)
	elif control != 0.0:
		var leaning := Teams.Team.BLUE if control > 0.0 else Teams.Team.RED
		color = NEUTRAL_COLOR.lerp(Teams.color_of(leaning), absf(control))
	_ring_material.albedo_color = Color(color, 0.35)
	_flag_material.albedo_color = color
	# Fahne steigt mit dem Einnahmefortschritt.
	_flag.position = Vector3(0.85, 1.0 + 4.5 * absf(control), 0)
