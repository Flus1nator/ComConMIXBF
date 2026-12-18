class_name Tank
extends Unit
## Panzer: Kettenfahrwerk (TankMath), Turm folgt der Blickrichtung, Kanone mit Flächenschaden.
## Wie jede Einheit ohne Eingabe- und KI-Code; Controller setzen dieselben Intents wie beim Soldaten.

## Szene der Besatzung, wenn der Panzer mit Besatzung gestartet ist und jemand aussteigt.
const CREW_SCENE := "res://src/units/soldier/soldier.tscn"

## Grenzen für die Rohrneigung (Grad).
@export_range(-45.0, 0.0) var min_pitch_degrees: float = -8.0
@export_range(0.0, 89.0) var max_pitch_degrees: float = 18.0
## Hat der Panzer eine Besatzung? Ohne Besatzung ist er untätig.
@export var has_crew: bool = true
## Eingestiegener Soldat (aus dem Baum genommen) oder null.
var crew: Unit = null


func _physics_process(delta: float) -> void:
	var drive := TankMath.drive(rotation.y, move_direction, data.move_speed * terrain_speed_factor, deg_to_rad(data.turn_speed), delta)
	rotation.y = drive.x
	var forward := -global_basis.z
	var target := Vector3(forward.x, 0.0, forward.z).normalized() * drive.y
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, data.acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	_apply_look(delta)
	_apply_aim(delta)
	wants_jump = false
	move_and_slide()
	_apply_weapon_intents()


func has_operator() -> bool:
	return has_crew


## Darf `soldier` einsteigen? (Gleiches Team, Panzer leer und intakt; Bauwerke können nicht einsteigen.)
func can_board(soldier: Unit) -> bool:
	return soldier != null and soldier != self and not (soldier is Tank) and not soldier.is_structure() and is_alive() \
		and not has_crew and soldier.team == team and soldier.is_alive()


## Nimmt `soldier` als Besatzung auf. Der Soldat muss vorher aus dem Baum genommen sein.
func board(soldier: Unit) -> void:
	crew = soldier
	has_crew = true


## Besatzung steigt aus: gibt den Soldaten zurück (gespeichert oder neu erzeugt, noch nicht im Baum).
## Der Panzer ist danach leer und untätig.
func disembark() -> Unit:
	if not has_crew:
		return null
	var soldier := crew
	crew = null
	has_crew = false
	if soldier == null:
		soldier = (load(CREW_SCENE) as PackedScene).instantiate() as Unit
		soldier.team = team
	clear_intents()
	return soldier


## Ausstiegspunkt neben der Wanne (rechts).
func get_exit_position() -> Vector3:
	return global_position + global_basis.x.normalized() * 3.2 + Vector3.UP * 0.1


func _exit_tree() -> void:
	# Besatzung stirbt mit dem Panzer.
	if is_queued_for_deletion() and crew != null and is_instance_valid(crew):
		crew.queue_free()
		crew = null


## Turm (Head) dreht zur Blickrichtung, das Rohr neigt sich in Grenzen.
func _apply_look(delta: float) -> void:
	head.rotation.x = clampf(aim_pitch, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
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
	material.albedo_color = Teams.color_of(team).lerp(Color(0.2, 0.22, 0.16), 0.2)
	for path in ["Body", "Head/Turret", "Head/Barrel", "Head/Barrel2"]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = material
