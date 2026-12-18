class_name Artillery
extends Tank
## Artillerie: Fahrwerk und Besatzung wie der Panzer, aber Rohr für Steilfeuer und Kamera, die nur
## mit dem Turm dreht (nicht mit dem Rohr kippt). Im Direktmodus zeigt ein Ring den Einschlagpunkt.

## Wie weit (s) die Bahn für die Einschlagvorschau vorausberechnet wird.
const PREVIEW_TIME := 15.0
const PREVIEW_STEP := 0.1

var _impact_marker: MeshInstance3D

@onready var _camera_yaw: Node3D = $CameraYaw


func _ready() -> void:
	super()
	_impact_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 2.2
	ring.outer_radius = 2.6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.25, 0.2)
	ring.material = material
	_impact_marker.mesh = ring
	_impact_marker.top_level = true
	_impact_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_impact_marker.visible = false
	add_child(_impact_marker)


func _physics_process(delta: float) -> void:
	super(delta)
	_camera_yaw.rotation.y = head.rotation.y


func _process(_delta: float) -> void:
	var show_preview := ModeManager.possessed_unit == self
	if not show_preview:
		_impact_marker.visible = false
		return
	var impact: Variant = predict_impact()
	_impact_marker.visible = impact != null
	if impact != null:
		_impact_marker.global_position = (impact as Vector3) + Vector3.UP * 0.1


## Die Kamera hängt nicht am kippenden Rohr, sondern dreht nur mit dem Turm.
func get_first_person_camera() -> Camera3D:
	return get_node_or_null("CameraYaw/FirstPersonCamera") as Camera3D


## Vorausberechneter Einschlagpunkt bei der aktuellen Rohrstellung (oder null).
func predict_impact() -> Variant:
	if weapon == null or weapon.data.projectile_speed <= 0.0 or not is_inside_tree():
		return null
	var space := get_world_3d().direct_space_state
	var shell_velocity := get_aim_direction() * weapon.data.projectile_speed
	var gravity := weapon.projectile_gravity()
	var point := get_eye_position()
	var time := 0.0
	while time < PREVIEW_TIME:
		var next := Ballistics.position_at(point, shell_velocity, gravity, PREVIEW_STEP)
		shell_velocity = Ballistics.velocity_at(shell_velocity, gravity, PREVIEW_STEP)
		var query := PhysicsRayQueryParameters3D.create(point, next)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			return hit["position"]
		point = next
		time += PREVIEW_STEP
	return null
