class_name DamageStages
extends Node3D
## Schadensstufen (AP 4.8, 4.10): ab halbem Leben qualmt ein Fahrzeug oder Gebäude, ab einem Viertel brennt es.
## Reine Darstellung, hört nur auf `HealthComponent.health_changed`.

enum Stage { INTACT, SMOKING, BURNING }

const SMOKE_BELOW := 0.5
const FIRE_BELOW := 0.25

## Größe des Objekts (Breite) für Partikelmenge und -größe.
var object_size: float = 3.0
var stage: Stage = Stage.INTACT
var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _fire_light: OmniLight3D


## Stufe zu einem Lebensanteil (0–1).
static func stage_for(ratio: float) -> Stage:
	if ratio <= 0.0:
		return Stage.INTACT
	if ratio < FIRE_BELOW:
		return Stage.BURNING
	if ratio < SMOKE_BELOW:
		return Stage.SMOKING
	return Stage.INTACT


## Verbindet die Anzeige mit einer Lebensanzeige.
func watch(health: HealthComponent) -> void:
	health.health_changed.connect(func(current: float, maximum: float) -> void:
		set_ratio(current / maxf(maximum, 0.001)))


## Setzt den Lebensanteil und schaltet Rauch und Feuer.
func set_ratio(ratio: float) -> void:
	var next := stage_for(ratio)
	if next == stage:
		return
	stage = next
	_ensure_nodes()
	_smoke.emitting = stage != Stage.INTACT
	_fire.emitting = stage == Stage.BURNING
	_fire_light.visible = stage == Stage.BURNING


func _process(_delta: float) -> void:
	if _fire_light != null and _fire_light.visible:
		_fire_light.light_energy = 2.5 + randf() * 1.5


func _ensure_nodes() -> void:
	if _smoke != null:
		return
	_smoke = _particles("Smoke", int(clampf(object_size * 4.0, 8.0, 40.0)), 3.0)
	_smoke.direction = Vector3.UP
	_smoke.spread = 12.0
	_smoke.initial_velocity_min = 1.0
	_smoke.initial_velocity_max = 2.2
	_smoke.gravity = Vector3(0.5, 0.8, 0.2)
	_smoke.scale_amount_min = object_size * 0.25
	_smoke.scale_amount_max = object_size * 0.55
	_smoke.color = Color(0.12, 0.12, 0.12, 0.6)
	_smoke.mesh = _quad(false)
	_fire = _particles("Fire", int(clampf(object_size * 5.0, 10.0, 50.0)), 0.7)
	_fire.direction = Vector3.UP
	_fire.spread = 18.0
	_fire.initial_velocity_min = 0.8
	_fire.initial_velocity_max = 2.0
	_fire.gravity = Vector3(0, 2.0, 0)
	_fire.scale_amount_min = object_size * 0.12
	_fire.scale_amount_max = object_size * 0.3
	_fire.color = Color(1.0, 0.5, 0.12, 0.9)
	_fire.mesh = _quad(true)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.55, 0.2)
	_fire_light.omni_range = object_size * 2.5
	_fire_light.visible = false
	add_child(_fire_light)


func _particles(node_name: String, amount: int, lifetime: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = node_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.local_coords = false
	particles.emitting = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = object_size * 0.25
	add_child(particles)
	return particles


static func _quad(additive: bool) -> QuadMesh:
	var mesh := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = WeaponEffects._scorch()
	if additive:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = material
	return mesh
