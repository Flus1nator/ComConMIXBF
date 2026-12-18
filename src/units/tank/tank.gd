class_name Tank
extends Unit
## Panzer: Kettenfahrwerk (TankMath), Turm folgt der Blickrichtung, Kanone mit Flächenschaden.
## Wie jede Einheit ohne Eingabe- und KI-Code; Controller setzen dieselben Intents wie beim Soldaten.

const MIN_PITCH := deg_to_rad(-8.0)
const MAX_PITCH := deg_to_rad(18.0)


func _physics_process(delta: float) -> void:
	var drive := TankMath.drive(rotation.y, move_direction, data.move_speed, deg_to_rad(data.turn_speed), delta)
	rotation.y = drive.x
	var forward := -global_basis.z
	var target := Vector3(forward.x, 0.0, forward.z).normalized() * drive.y
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, data.acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	_apply_look(delta)
	wants_jump = false
	move_and_slide()
	_apply_weapon_intents()


## Turm (Head) dreht zur Blickrichtung, das Rohr neigt sich in Grenzen.
func _apply_look(delta: float) -> void:
	head.rotation.x = clampf(aim_pitch, MIN_PITCH, MAX_PITCH)
	var flat := Vector3(look_direction.x, 0.0, look_direction.z)
	if flat.length_squared() < 0.0001:
		return
	var world_yaw := atan2(-flat.x, -flat.z)
	var speed := deg_to_rad(data.turret_turn_speed)
	if snap_look:
		speed *= 4.0
	head.rotation.y = TankMath.turret_step(head.rotation.y, rotation.y, world_yaw, speed, delta)


## Wanne und Turm in Teamfarbe.
func _apply_team_color() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Teams.color_of(team).lerp(Color(0.3, 0.32, 0.25), 0.35)
	for path in ["Body", "Head/Turret", "Head/Barrel"]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = material
