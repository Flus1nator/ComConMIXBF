class_name Helicopter
extends Aircraft
## Hubschrauber: schwebt, steigt und sinkt über vertical_input, dreht zur Blickrichtung und fliegt mit
## move_direction. Am Boden (gelandet) fliegt er erst los, wenn er abhebt. Wie jede Einheit ohne
## Eingabe- und KI-Code; Rechnungen in HeliMath.

## Höchste Neigung der Zelle beim Fliegen (Grad, nur Darstellung).
const MAX_TILT_DEGREES := 12.0
## Rotordrehzahl in Umdrehungen pro Sekunde (nur Darstellung).
const ROTOR_SPEED := 4.0

@onready var _rotor: Node3D = get_node_or_null("Rotor")
@onready var _body_mesh: Node3D = get_node_or_null("Body")


func _ready() -> void:
	super()
	_attach_rotor_model()
	if has_model():
		_body_mesh = get_node("Model")


## Setzt das Rotormodell so unter „Rotor“, dass es um die Nabe dreht (Modell im selben Raum wie die Zelle).
func _attach_rotor_model() -> void:
	if data.rotor_model_scene == null or _rotor == null or not has_model():
		return
	var rotor_model := data.rotor_model_scene.instantiate() as Node3D
	if rotor_model == null:
		return
	_rotor.position = Vector3(model_transform.origin.x, _rotor.position.y, model_transform.origin.z)
	_rotor.add_child(rotor_model)
	rotor_model.transform = _rotor.transform.affine_inverse() * model_transform
	ModelFitter.apply_team_overlay(rotor_model, Teams.color_of(team), 0.2)


func _physics_process(delta: float) -> void:
	var altitude := get_altitude()
	var horizontal := HeliMath.horizontal_velocity(velocity, move_direction, data.move_speed, data.acceleration,
		altitude, delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y = HeliMath.vertical_speed(velocity.y, vertical_input, data.climb_speed, altitude,
		data.max_altitude, data.acceleration, delta)
	_apply_look(delta)
	_apply_aim(delta)
	wants_jump = false
	move_and_slide()
	_apply_weapon_intents()
	_animate(delta, altitude)


## Gelandet: am Boden und ohne Steigwunsch.
func is_landed() -> bool:
	return get_altitude() < 0.6 and vertical_input <= 0.0


func _animate(delta: float, altitude: float) -> void:
	if _rotor != null:
		var spin := ROTOR_SPEED if altitude > 0.3 or vertical_input > 0.0 else ROTOR_SPEED * 0.3
		_rotor.rotate_y(TAU * spin * delta)
	if _body_mesh != null:
		var local := global_basis.inverse() * velocity
		var tilt := HeliMath.tilt(local, data.move_speed, deg_to_rad(MAX_TILT_DEGREES))
		_body_mesh.rotation.x = lerpf(_body_mesh.rotation.x, tilt.x, minf(1.0, 4.0 * delta))
		_body_mesh.rotation.z = lerpf(_body_mesh.rotation.z, tilt.y, minf(1.0, 4.0 * delta))


func _apply_team_color() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Teams.color_of(team).lerp(Color(0.18, 0.2, 0.18), 0.2)
	for path in ["Body", "Body/Tail", "Body/Cockpit"]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = material
