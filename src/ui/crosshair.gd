class_name Crosshair
extends Control
## Fadenkreuz im Direktmodus. Der Abstand der vier Striche zeigt die aktuelle Waffenstreuung (beim Zielen
## mit Zoom enger), Fahrzeuge bekommen einen Ring. Nach einem Treffer blinkt ein X (weiß = Treffer,
## rot = Ziel zerstört). Das Fadenkreuz sitzt auf dem Punkt, den die Waffe trifft; bei Fahrzeugen mit
## Kamera hinter dem Turm ist das nicht genau die Bildmitte. Liest nur Zustand, ändert nichts.

## Wie lange die Trefferanzeige sichtbar bleibt (s).
const HIT_MARKER_TIME := 0.25
## Kleinster Abstand der Striche von der Mitte (Pixel).
const MIN_GAP := 4.0
## Länge eines Strichs (Pixel).
const LINE_LENGTH := 9.0
const LINE_COLOR := Color(1.0, 1.0, 1.0, 0.9)
const OUTLINE_COLOR := Color(0.0, 0.0, 0.0, 0.6)
const KILL_COLOR := Color(1.0, 0.25, 0.2)

var _unit: Unit
var _weapon: WeaponComponent
var _hit_left := 0.0
var _hit_was_kill := false
var _aim_point := Vector2.ZERO
var _gap := MIN_GAP
var _ring := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var node: Variant = ModeManager.possessed_unit
	_unit = node as Unit if is_instance_valid(node) else null
	_track_weapon(_unit.weapon if _unit != null else null)
	if _hit_left > 0.0:
		_hit_left = maxf(_hit_left - delta, 0.0)
	if _unit != null and is_visible_in_tree():
		var camera := get_viewport().get_camera_3d()
		_aim_point = aim_screen_position(_unit, camera)
		var fov := camera.fov if camera != null else 75.0
		_gap = spread_gap(_unit.current_spread_degrees(), fov, get_viewport_rect().size.y)
		_ring = _unit.data != null and _unit.data.is_vehicle
	queue_redraw()


## Abstand der Striche (Pixel) für eine Streuung von `spread_degrees` bei vertikalem Sichtfeld `fov_degrees`.
static func spread_gap(spread_degrees: float, fov_degrees: float, viewport_height: float) -> float:
	if fov_degrees <= 0.0 or viewport_height <= 0.0:
		return MIN_GAP
	var half_view := tan(deg_to_rad(clampf(fov_degrees, 1.0, 179.0)) * 0.5)
	var pixels := tan(deg_to_rad(clampf(spread_degrees, 0.0, 45.0))) / half_view * viewport_height * 0.5
	return maxf(pixels, MIN_GAP)


## Bildschirmpunkt, den die Waffe von `unit` gerade trifft (Bildmitte, wenn das nicht bestimmbar ist).
func aim_screen_position(unit: Unit, camera: Camera3D) -> Vector2:
	var center := get_viewport_rect().size * 0.5
	if camera == null or unit.weapon == null or unit.weapon.data.indirect or not unit.is_inside_tree():
		return center
	var origin := unit.get_eye_position()
	var end := origin + unit.get_aim_direction() * unit.weapon.data.max_range
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [unit.get_rid()]
	var hit := unit.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		end = hit["position"]
	if camera.is_position_behind(end):
		return center
	return camera.unproject_position(end)


## Zeigt die Trefferanzeige (`kill` = Ziel zerstört, rot).
func register_hit(kill: bool) -> void:
	_hit_left = HIT_MARKER_TIME
	_hit_was_kill = kill


## Ist gerade eine Trefferanzeige sichtbar?
func is_showing_hit() -> bool:
	return _hit_left > 0.0


func _track_weapon(weapon: WeaponComponent) -> void:
	if weapon == _weapon:
		return
	if _weapon != null and is_instance_valid(_weapon):
		_weapon.hit_unit.disconnect(_on_hit_unit)
		_weapon.hit_building.disconnect(_on_hit_building)
	_weapon = weapon
	if _weapon != null:
		_weapon.hit_unit.connect(_on_hit_unit)
		_weapon.hit_building.connect(_on_hit_building)


func _on_hit_unit(target: Unit, damage: float) -> void:
	if damage > 0.0:
		register_hit(not is_instance_valid(target) or not target.is_alive())


func _on_hit_building(target: Building, damage: float) -> void:
	if damage > 0.0:
		register_hit(not is_instance_valid(target) or not target.is_alive())


func _draw() -> void:
	if _unit == null:
		return
	var center := _aim_point
	if _ring:
		var radius := _gap + LINE_LENGTH * 0.5
		draw_arc(center, radius, 0.0, TAU, 48, OUTLINE_COLOR, 4.0)
		draw_arc(center, radius, 0.0, TAU, 48, LINE_COLOR, 2.0)
	else:
		for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var from := center + direction * _gap
			var to := center + direction * (_gap + LINE_LENGTH)
			draw_line(from, to, OUTLINE_COLOR, 4.0)
			draw_line(from, to, LINE_COLOR, 2.0)
	draw_circle(center, 1.5, LINE_COLOR)
	if _hit_left > 0.0:
		var color := KILL_COLOR if _hit_was_kill else LINE_COLOR
		for direction: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(center + direction * 5.0, center + direction * 11.0, color, 2.5)
