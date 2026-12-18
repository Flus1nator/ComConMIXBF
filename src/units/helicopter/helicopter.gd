class_name Helicopter
extends Unit
## Hubschrauber: schwebt, steigt und sinkt über vertical_input, dreht zur Blickrichtung und fliegt mit
## move_direction. Am Boden (gelandet) fliegt er erst los, wenn er abhebt. Wie jede Einheit ohne
## Eingabe- und KI-Code; Rechnungen in HeliMath.

## Höchste Neigung der Zelle beim Fliegen (Grad, nur Darstellung).
const MAX_TILT_DEGREES := 12.0
## Rotordrehzahl in Umdrehungen pro Sekunde (nur Darstellung).
const ROTOR_SPEED := 4.0

@onready var _rotor: Node3D = get_node_or_null("Rotor")
@onready var _body_mesh: Node3D = get_node_or_null("Body")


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


## Höhe über Grund (Strahl nach unten, ignoriert sich selbst). Ohne Boden: Weltposition y.
func get_altitude() -> float:
	if not is_inside_tree():
		return global_position.y
	var from := global_position + Vector3.UP * 0.2
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 500.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return global_position.y
	return maxf(global_position.y - (hit["position"] as Vector3).y, 0.0)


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
	material.albedo_color = Teams.color_of(team).lerp(Color(0.25, 0.27, 0.25), 0.35)
	for path in ["Body", "Body/Tail", "Body/Cockpit"]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = material
