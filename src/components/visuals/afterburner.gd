class_name Afterburner
extends Node3D
## Nachbrenner-Flamme am Heck eines Jets (AP 4.9): Länge und Helligkeit wachsen mit dem Tempo.

var top_speed: float = 60.0
var _flame: MeshInstance3D
var _material: StandardMaterial3D
var _light: OmniLight3D
var _unit: Unit


## Stärke (0–1) der Flamme bei `speed`.
static func intensity_for(speed: float, top: float) -> float:
	return clampf(speed / maxf(top, 0.1), 0.15, 1.0)


func _ready() -> void:
	_unit = get_parent() as Unit
	_flame = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.35
	cone.bottom_radius = 0.0
	cone.height = 2.0
	cone.radial_segments = 10
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.albedo_color = Color(1.0, 0.55, 0.25, 0.8)
	cone.material = _material
	_flame.mesh = cone
	_flame.rotation_degrees.x = -90.0
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.3)
	_light.omni_range = 6.0
	add_child(_light)


func _process(_delta: float) -> void:
	if _unit == null:
		return
	var amount := intensity_for(_unit.velocity.length(), top_speed) * (0.9 + randf() * 0.2)
	_flame.scale = Vector3(1.0, amount, 1.0)
	_flame.position.z = amount
	_material.albedo_color.a = 0.4 + amount * 0.5
	_light.light_energy = amount * 3.0
