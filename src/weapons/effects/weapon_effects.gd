class_name WeaponEffects
extends RefCounted
## Sichtbare Waffeneffekte (AP 4.11): Mündungsfeuer, Einschläge mit Staub oder Funken, Rauchsäulen,
## Trümmer und Brandflecken. Reine Darstellung, alle Knoten räumen sich selbst auf.

enum Surface { GROUND, METAL, CONCRETE }

const SCORCH_LIFETIME := 25.0

static var _scorch_texture: Texture2D
static var _particle_materials: Dictionary = {}


## Oberfläche eines getroffenen Objekts: Fahrzeuge Metall, Gebäude Beton, sonst Boden.
static func surface_of(collider: Object) -> Surface:
	var unit := collider as Unit
	if unit != null and unit.data != null and (unit.data.is_vehicle or unit.data.is_structure):
		return Surface.METAL
	if collider is Building:
		return Surface.CONCRETE
	return Surface.GROUND


## Mündungsfeuer: kurzer, sternförmiger Lichtblitz in Schussrichtung.
static func spawn_muzzle_flash(parent: Node, origin: Vector3, direction: Vector3, size: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var flash := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = Color(1.0, 0.75, 0.35, 0.9)
	material.albedo_texture = _scorch()
	mesh.material = material
	flash.mesh = mesh
	flash.top_level = true
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flash)
	flash.global_position = origin + direction.normalized() * size * 0.4
	_free_after(flash, 0.05)


## Einschlag: Staubwolke auf Boden, Funken auf Metall, Splitter auf Beton.
static func spawn_impact(parent: Node, point: Vector3, normal: Vector3, surface: Surface) -> CPUParticles3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var particles := _burst(parent, point, 10, 0.5)
	particles.direction = normal if normal != Vector3.ZERO else Vector3.UP
	particles.spread = 35.0
	match surface:
		Surface.METAL:
			particles.initial_velocity_min = 4.0
			particles.initial_velocity_max = 9.0
			particles.gravity = Vector3(0, -9.8, 0)
			particles.scale_amount_min = 0.03
			particles.scale_amount_max = 0.06
			particles.mesh = _particle_mesh(&"spark", Color(1.0, 0.8, 0.4), true)
		Surface.CONCRETE:
			particles.initial_velocity_min = 2.0
			particles.initial_velocity_max = 5.0
			particles.gravity = Vector3(0, -9.8, 0)
			particles.scale_amount_min = 0.05
			particles.scale_amount_max = 0.12
			particles.mesh = _particle_mesh(&"chip", Color(0.62, 0.6, 0.56), false)
		_:
			particles.initial_velocity_min = 1.0
			particles.initial_velocity_max = 2.5
			particles.gravity = Vector3(0, -1.5, 0)
			particles.scale_amount_min = 0.25
			particles.scale_amount_max = 0.5
			particles.mesh = _particle_mesh(&"dust", Color(0.42, 0.36, 0.27, 0.7), false)
	particles.emitting = true
	return particles


## Rauchsäule, Trümmer und Brandfleck einer Explosion mit Radius `radius` (m).
static func spawn_explosion_extras(parent: Node, point: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var smoke := _burst(parent, point + Vector3.UP * radius * 0.3, int(clampf(radius * 6.0, 8.0, 30.0)), 3.5)
	smoke.direction = Vector3.UP
	smoke.spread = 25.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.5 + radius * 0.4
	smoke.gravity = Vector3(0.4, 0.6, 0.0)
	smoke.damping_min = 0.5
	smoke.damping_max = 1.0
	smoke.scale_amount_min = radius * 0.6
	smoke.scale_amount_max = radius * 1.2
	smoke.scale_amount_curve = _grow_curve()
	smoke.mesh = _particle_mesh(&"smoke", Color(0.16, 0.15, 0.14, 0.55), false)
	smoke.emitting = true

	var debris := _burst(parent, point, int(clampf(radius * 5.0, 6.0, 24.0)), 1.6)
	debris.direction = Vector3.UP
	debris.spread = 55.0
	debris.initial_velocity_min = 4.0 + radius
	debris.initial_velocity_max = 8.0 + radius * 1.5
	debris.gravity = Vector3(0, -12.0, 0)
	debris.scale_amount_min = 0.08
	debris.scale_amount_max = 0.2 + radius * 0.03
	debris.mesh = _particle_mesh(&"debris", Color(0.22, 0.18, 0.13), false)
	debris.emitting = true

	spawn_scorch(parent, point, radius)


## Brandfleck auf dem Boden, blendet nach `SCORCH_LIFETIME` aus.
static func spawn_scorch(parent: Node, point: Vector3, radius: float) -> Decal:
	var decal := Decal.new()
	decal.texture_albedo = _scorch()
	decal.modulate = Color(0.05, 0.04, 0.03, 0.85)
	decal.size = Vector3(radius * 2.4, 2.0, radius * 2.4)
	decal.upper_fade = 0.3
	decal.lower_fade = 0.3
	decal.cull_mask = 1
	decal.top_level = true
	parent.add_child(decal)
	decal.global_position = point
	decal.rotate_y(randf() * TAU)
	var tween := decal.create_tween()
	tween.tween_interval(SCORCH_LIFETIME * 0.7)
	tween.tween_property(decal, "albedo_mix", 0.0, SCORCH_LIFETIME * 0.3)
	tween.tween_callback(decal.queue_free)
	return decal


## Kamerawackeln (0–1) in `distance` m Abstand zu einer Explosion mit Radius `radius`.
static func shake_strength(distance: float, radius: float) -> float:
	var reach := maxf(radius, 0.5) * 14.0
	if distance >= reach:
		return 0.0
	return (1.0 - distance / reach) * clampf(radius / 4.0, 0.25, 1.0)


static func _burst(parent: Node, point: Vector3, amount: int, lifetime: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.amount = maxi(amount, 1)
	particles.lifetime = lifetime
	particles.top_level = true
	particles.local_coords = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.15
	parent.add_child(particles)
	particles.global_position = point
	_free_after(particles, lifetime + 0.3)
	return particles


static func _particle_mesh(key: StringName, color: Color, additive: bool) -> Mesh:
	if _particle_materials.has(key):
		return _particle_materials[key]
	var mesh := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.albedo_texture = _scorch()
	if additive:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = material
	_particle_materials[key] = mesh
	return mesh


## Weiche, runde Maske (innen deckend, außen transparent) für Flecken und Partikel.
static func _scorch() -> Texture2D:
	if _scorch_texture != null:
		return _scorch_texture
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.55, Color(1, 1, 1, 0.75))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	_scorch_texture = texture
	return texture


static func _grow_curve() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(1.0, 1.0))
	return curve


static func _free_after(node: Node, seconds: float) -> void:
	if node.is_inside_tree():
		node.get_tree().create_timer(seconds, false).timeout.connect(node.queue_free)
