class_name Artillery
extends Tank
## Artillerie: Fahrwerk und Besatzung wie der Panzer, aber Rohr für Steilfeuer und Kamera, die nur
## mit dem Turm dreht (nicht mit dem Rohr kippt). Im Direktmodus zeigt eine Zielfläche am Einschlagpunkt,
## wo die Granate Schaden macht: Fläche und äußerer Ring = Flächenschaden-Radius, innerer Ring = Bereich
## mit mindestens halbem Schaden. Rot = in Reichweite, grau = zu nah oder zu weit.

## Wie weit (s) die Bahn für die Einschlagvorschau vorausberechnet wird.
const PREVIEW_TIME := 15.0
const PREVIEW_STEP := 0.1

## Farben der Zielfläche: in Reichweite / außerhalb.
const ZONE_COLOR := Color(1.0, 0.25, 0.2)
const ZONE_OUT_OF_RANGE_COLOR := Color(0.6, 0.6, 0.6)
## Breite der Ringe (m).
const RING_WIDTH := 0.35

var _impact_marker: Node3D
var _zone_materials: Array[StandardMaterial3D] = []

@onready var _camera_yaw: Node3D = $CameraYaw


func _ready() -> void:
	super()
	_build_impact_marker()


## Radien der Zielfläche: x = Flächenschaden-Radius, y = Radius mit mindestens halbem Schaden.
static func damage_zone_radii(weapon_data: WeaponData) -> Vector2:
	if weapon_data == null or weapon_data.splash_radius <= 0.0:
		return Vector2(1.0, 0.5)
	return Vector2(weapon_data.splash_radius, weapon_data.splash_radius * 0.5)


## Liegt `impact` (waagerecht gemessen von `origin`) zwischen Mindest- und Höchstreichweite?
static func is_in_range(origin: Vector3, impact: Vector3, weapon_data: WeaponData) -> bool:
	var distance := Vector2(impact.x - origin.x, impact.z - origin.z).length()
	return distance >= weapon_data.min_range and distance <= weapon_data.max_range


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
		var in_range := is_in_range(global_position, impact as Vector3, weapon.data)
		var color := ZONE_COLOR if in_range else ZONE_OUT_OF_RANGE_COLOR
		for material in _zone_materials:
			material.albedo_color = Color(color, material.albedo_color.a)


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


func _build_impact_marker() -> void:
	_impact_marker = Node3D.new()
	_impact_marker.name = "ImpactZone"
	_impact_marker.top_level = true
	_impact_marker.visible = false
	add_child(_impact_marker)
	var radii := damage_zone_radii(weapon.data if weapon != null else null)
	var disc := CylinderMesh.new()
	disc.top_radius = radii.x
	disc.bottom_radius = radii.x
	disc.height = 0.04
	_add_zone_part(disc, 0.22)
	for radius: float in [radii.x, radii.y]:
		var ring := TorusMesh.new()
		ring.inner_radius = maxf(radius - RING_WIDTH * 0.5, 0.05)
		ring.outer_radius = radius + RING_WIDTH * 0.5
		_add_zone_part(ring, 0.9)


func _add_zone_part(mesh: PrimitiveMesh, alpha: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(ZONE_COLOR, alpha)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = material
	_zone_materials.append(material)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_impact_marker.add_child(part)
