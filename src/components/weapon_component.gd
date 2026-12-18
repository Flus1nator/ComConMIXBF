class_name WeaponComponent
extends Node3D
## Hitscan-Waffe einer Einheit. Die Einheit ruft try_fire() mit Augenposition und
## Blickrichtung auf (Aufrufe nach unten); Treffer und Munition melden Signale.
## Schaden nur an feindlichen Einheiten (kein Eigenbeschuss).

## Ein Schuss wurde abgegeben. collider = getroffenes Objekt oder null.
signal fired(origin: Vector3, end_point: Vector3, collider: Object)
## Eine Einheit wurde getroffen und hat Schaden genommen.
signal hit_unit(target: Unit, damage: float)
## Ein feindliches Gebäude wurde getroffen.
signal hit_building(target: Building, damage: float)
## Munition hat sich geändert.
signal ammo_changed(ammo: int, magazine_size: int)
signal reload_started
signal reload_finished

const FLASH_TIME := 0.05
const IMPACT_TIME := 0.25

@export var data: WeaponData

var state: WeaponState
var rng := RandomNumberGenerator.new()

var _flash: OmniLight3D
var _flash_left: float = 0.0
## [MeshInstance3D, verbleibende Zeit]
var _impacts: Array = []
var _impact_mesh: SphereMesh


func _ready() -> void:
	if data == null:
		data = WeaponData.new()
	state = WeaponState.new(data)
	rng.randomize()
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.4)
	_flash.light_energy = 4.0
	_flash.omni_range = 3.0
	_flash.visible = false
	add_child(_flash)
	_impact_mesh = SphereMesh.new()
	_impact_mesh.radius = 0.08
	_impact_mesh.height = 0.16
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.9, 0.3)
	_impact_mesh.material = material


func _physics_process(delta: float) -> void:
	if state.tick(delta):
		reload_finished.emit()
		ammo_changed.emit(state.ammo, data.magazine_size)


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash.visible = _flash_left > 0.0
	for i in range(_impacts.size() - 1, -1, -1):
		var entry: Array = _impacts[i]
		entry[1] = float(entry[1]) - delta
		if float(entry[1]) <= 0.0:
			(entry[0] as Node).queue_free()
			_impacts.remove_at(i)


## Schießt, wenn die Waffe bereit ist. Leeres Magazin startet das Nachladen.
## Gibt true zurück, wenn ein Schuss abgegeben wurde.
func try_fire(origin: Vector3, direction: Vector3, shooter: Unit = null) -> bool:
	if state.ammo <= 0 and not state.is_reloading():
		reload()
		return false
	if not state.try_fire():
		return false
	var dir := WeaponState.apply_spread(direction, data.spread_degrees, rng)
	var end_point := origin + dir * data.max_range
	var collider: Object = null
	if is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(origin, end_point)
		if shooter != null:
			query.exclude = [shooter.get_rid()]
		var result := get_world_3d().direct_space_state.intersect_ray(query)
		if not result.is_empty():
			end_point = result["position"]
			collider = result["collider"]
	_show_effects(end_point, collider != null)
	fired.emit(origin, end_point, collider)
	ammo_changed.emit(state.ammo, data.magazine_size)
	var target := collider as Unit
	if target != null and should_damage(shooter, target):
		var applied := target.take_damage(data.damage, shooter)
		hit_unit.emit(target, applied)
	var building := collider as Building
	if building != null and should_damage_building(shooter, building):
		var building_damage := building.take_damage(data.damage * data.building_damage_factor, shooter)
		hit_building.emit(building, building_damage)
	if state.ammo <= 0:
		reload()
	return true


## Startet das Nachladen (falls nicht voll).
func reload() -> void:
	if state.start_reload():
		reload_started.emit()


## Bekommt das Ziel Schaden? Nur lebende Feinde; ohne Schützen (z. B. Falle) jeder.
## Gebäude nehmen nur von Feinden Schaden (ohne Schützen: immer).
static func should_damage_building(shooter: Unit, target: Building) -> bool:
	if target == null or not target.is_alive():
		return false
	return shooter == null or Teams.are_enemies(shooter.team, target.team)


static func should_damage(shooter: Unit, target: Unit) -> bool:
	if target == null or not target.is_alive() or target == shooter:
		return false
	return shooter == null or shooter.is_enemy_of(target)


func _show_effects(end_point: Vector3, did_hit: bool) -> void:
	_flash_left = FLASH_TIME
	_flash.visible = true
	if not did_hit or not is_inside_tree():
		return
	var impact := MeshInstance3D.new()
	impact.mesh = _impact_mesh
	impact.top_level = true
	impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(impact)
	impact.global_position = end_point
	_impacts.append([impact, IMPACT_TIME])
