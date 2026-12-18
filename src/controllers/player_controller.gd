class_name PlayerController
extends UnitController
## Direkte Steuerung einer Infanterie-Einheit durch den Spieler (Ego-Perspektive).
##
## Wird vom ModeManager beim Übernehmen aktiviert (Architekturregel 3). Setzt wie
## die KI nur Intents (Architekturregel 4): Bewegung, Blickrichtung, Sprinten,
## Springen, Schießen, Nachladen.

## Mausempfindlichkeit in Grad pro Pixel.
@export var mouse_sensitivity: float = 0.15
## Maximale Neigung nach oben/unten in Grad.
@export var max_pitch: float = 85.0

var _yaw: float = 0.0
var _pitch: float = 0.0


## Bewegungsvektor in Weltkoordinaten aus Eingabe (x = rechts, y = hinten) und Blickwinkel.
static func move_vector(input: Vector2, yaw: float) -> Vector3:
	return Vector3(input.x, 0.0, input.y).limit_length(1.0).rotated(Vector3.UP, yaw)


func activate(target_unit: Node3D) -> void:
	super(target_unit)
	var u := target_unit as Unit
	u.clear_intents()
	_yaw = u.rotation.y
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


func _physics_process(_delta: float) -> void:
	if unit == null:
		return
	var u := unit as Unit
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	u.move_direction = move_vector(input, _yaw)
	# Sprinten nur vorwärts, wie in Shootern üblich.
	u.wants_sprint = Input.is_action_pressed("sprint") and input.y < 0.0
	u.wants_fire = wants_fire_now(u)


## Schießen nur bei gefangener Maus; halbautomatische Waffen nur einmal pro Druck.
func wants_fire_now(u: Unit) -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	if u.weapon != null and not u.weapon.data.automatic:
		return Input.is_action_just_pressed("fire")
	return Input.is_action_pressed("fire")


## Dreht die Blickrichtung um eine Mausbewegung (Pixel).
func apply_look_delta(relative: Vector2) -> void:
	_yaw -= deg_to_rad(relative.x * mouse_sensitivity)
	_pitch = clampf(_pitch - deg_to_rad(relative.y * mouse_sensitivity),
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
