class_name PlayerController
extends UnitController
## Direkte Steuerung einer Einheit durch den Spieler (Ego-Perspektive; beim Panzer Kamera hinter dem Turm).
##
## Wird vom ModeManager beim Übernehmen aktiviert (Architekturregel 3). Setzt wie
## die KI nur Intents (Architekturregel 4): Bewegung, Blickrichtung, Sprinten,
## Springen, Schießen, Nachladen.

## Taste `interact` (E): Ein- oder Aussteigen. Der ModeManager entscheidet und führt es aus.
signal interact_requested

## Lenkwinkel bei Vorwärts-/Rückwärtsfahrt mit A/D in Grad.
const VEHICLE_STEER_DEGREES := 35.0

## Mausempfindlichkeit in Grad pro Pixel.
@export var mouse_sensitivity: float = 0.15
## Maximale Neigung nach oben/unten in Grad.
@export var max_pitch: float = 85.0

var _yaw: float = 0.0
var _pitch: float = 0.0


## Bewegungsvektor in Weltkoordinaten aus Eingabe (x = rechts, y = hinten) und Blickwinkel.
static func move_vector(input: Vector2, yaw: float) -> Vector3:
	return Vector3(input.x, 0.0, input.y).limit_length(1.0).rotated(Vector3.UP, yaw)


## Fahrzeugsteuerung: W/S fahren entlang der Wanne, A/D lenken (allein: auf der Stelle drehen).
## input: x = rechts, y = hinten (wie Input.get_vector). Ergebnis als move_direction für TankMath.
static func vehicle_move_vector(hull_forward: Vector3, input: Vector2) -> Vector3:
	var forward := Vector3(hull_forward.x, 0.0, hull_forward.z).normalized()
	if input.length() < 0.1 or forward.length_squared() < 0.0001:
		return Vector3.ZERO
	if absf(input.y) < 0.1:
		# Nur lenken: Zielrichtung 90° zur Seite, der Panzer dreht auf der Stelle.
		return forward.rotated(Vector3.UP, -signf(input.x) * PI / 2.0)
	var steer := -input.x * deg_to_rad(VEHICLE_STEER_DEGREES)
	if input.y < 0.0:
		return forward.rotated(Vector3.UP, steer)
	# Rückwärts: Ziel hinter dem Panzer; Lenken wie beim Auto (A = Heck nach links).
	return (-forward).rotated(Vector3.UP, -steer)


## Steig-/Sinkachse aus zwei Tasten (+1 steigen, -1 sinken, beide = 0).
static func vertical_axis(up: bool, down: bool) -> float:
	return (1.0 if up else 0.0) - (1.0 if down else 0.0)


func activate(target_unit: Node3D) -> void:
	super(target_unit)
	var u := target_unit as Unit
	u.clear_intents()
	var aim := u.get_aim_direction()
	_yaw = atan2(-aim.x, -aim.z) if Vector2(aim.x, aim.z).length_squared() > 0.0001 else u.rotation.y
	_pitch = 0.0
	_apply_look_intents()
	var camera := u.get_first_person_camera()
	if camera != null:
		camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func deactivate() -> void:
	var u := unit as Unit
	if u != null and is_instance_valid(u):
		u.clear_intents()
		var camera := u.get_first_person_camera()
		if camera != null:
			camera.current = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	super()


func _unhandled_input(event: InputEvent) -> void:
	if unit == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look_delta((event as InputEventMouseMotion).relative)
	elif event.is_action_pressed("jump"):
		(unit as Unit).wants_jump = true
	elif event.is_action_pressed("reload"):
		(unit as Unit).wants_reload = true
	elif event.is_action_pressed("interact"):
		interact_requested.emit()
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if unit == null:
		return
	var u := unit as Unit
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if u.data != null and u.data.is_aircraft:
		# Fliegen: WASD relativ zur Blickrichtung, Leertaste steigen, Strg sinken.
		u.move_direction = move_vector(input, _yaw)
		u.vertical_input = vertical_axis(Input.is_action_pressed("jump"), Input.is_action_pressed("crouch"))
		u.wants_sprint = false
	elif u.data != null and u.data.is_vehicle:
		u.move_direction = vehicle_move_vector(-u.global_basis.z, input)
		u.wants_sprint = false
	else:
		u.move_direction = move_vector(input, _yaw)
		# Sprinten nur vorwärts, wie in Shootern üblich.
		u.wants_sprint = Input.is_action_pressed("sprint") and input.y < 0.0
	u.wants_aim = Input.is_action_pressed("aim")
	u.wants_fire = wants_fire_now(u)


## Schießen nur bei gefangener Maus; halbautomatische Waffen nur einmal pro Druck.
func wants_fire_now(u: Unit) -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	if u.weapon != null and not u.weapon.data.automatic:
		return Input.is_action_just_pressed("fire")
	return Input.is_action_pressed("fire")


## Dreht die Blickrichtung um eine Mausbewegung (Pixel).
## Beim Zielen mit Zoom sinkt die Empfindlichkeit mit dem Sichtfeld, damit feines Zielen möglich ist.
func apply_look_delta(relative: Vector2) -> void:
	var sensitivity := mouse_sensitivity
	if is_instance_valid(unit) and unit is Unit:
		sensitivity *= (unit as Unit).get_zoom_ratio()
	_yaw -= deg_to_rad(relative.x * sensitivity)
	_pitch = clampf(_pitch - deg_to_rad(relative.y * sensitivity),
		deg_to_rad(-max_pitch), deg_to_rad(max_pitch))
	_apply_look_intents()


func get_yaw() -> float:
	return _yaw


func get_pitch() -> float:
	return _pitch


func _apply_look_intents() -> void:
	var u := unit as Unit
	if u == null:
		return
	u.look_direction = Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	u.snap_look = true
	u.aim_pitch = _pitch
