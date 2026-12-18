class_name WeaponComponent
extends Node3D
## Waffe einer Einheit: Hitscan oder, mit data.projectile_speed > 0, Projektil mit Flugzeit. Die Einheit ruft try_fire() mit Augenposition und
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
const TRACER_TIME := 0.07
const EXPLOSION_TIME := 0.6
const IMPACT_SOUND := &"bullet_impact"
const IMPACT_METAL_SOUND := &"bullet_impact_metal"
## Ab diesem sichtbaren Radius (m) klingt eine Explosion schwer.
const LARGE_EXPLOSION_RADIUS := 2.5

@export var data: WeaponData

var state: WeaponState
var rng := RandomNumberGenerator.new()

var _flash: OmniLight3D
var _flash_left: float = 0.0
## [MeshInstance3D, verbleibende Zeit]
var _impacts: Array = []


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
## `spread_factor` verkleinert die Streuung (z. B. data.aim_spread_factor beim Zielen mit Zoom).
func try_fire(origin: Vector3, direction: Vector3, shooter: Unit = null, spread_factor: float = 1.0) -> bool:
	if state.ammo <= 0 and not state.is_reloading():
		reload()
		return false
	if not state.try_fire():
		return false
	var dir := WeaponState.apply_spread(direction, data.spread_degrees * maxf(spread_factor, 0.0), rng)
	_play_fire_feedback(dir)
	if data.projectile_speed > 0.0 and is_inside_tree():
		_launch_projectile(origin, dir, shooter)
		fired.emit(origin, origin + dir * data.max_range, null)
		ammo_changed.emit(state.ammo, data.magazine_size)
		if state.ammo <= 0:
			reload()
		return true
	var end_point := origin + dir * data.max_range
	var collider: Object = null
	var hit_normal := Vector3.UP
	if is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(origin, end_point)
		if shooter != null:
			query.exclude = [shooter.get_rid()]
		var result := get_world_3d().direct_space_state.intersect_ray(query)
		if not result.is_empty():
			end_point = result["position"]
			collider = result["collider"]
			hit_normal = result["normal"]
	_show_effects(end_point, collider != null, collider, hit_normal)
	fired.emit(origin, end_point, collider)
	ammo_changed.emit(state.ammo, data.magazine_size)
	_apply_hit(end_point, collider, shooter)
	if state.ammo <= 0:
		reload()
	return true


## Schwerkraft für Geschosse dieser Waffe (m/s²).
func projectile_gravity() -> float:
	return Ballistics.GRAVITY * data.gravity_scale


func _launch_projectile(origin: Vector3, direction: Vector3, shooter: Unit) -> void:
	var projectile := Projectile.new()
	projectile.gravity = projectile_gravity()
	if shooter != null:
		projectile.exclude = [shooter.get_rid()]
	# Unter die Szene hängen, nicht unter die Waffe: das Geschoss fliegt weiter, auch wenn der Schütze fällt.
	var shooter_ref: WeakRef = weakref(shooter) if shooter != null else null
	projectile.impacted.connect(func(point: Vector3, collider: Object) -> void:
		var who: Unit = shooter_ref.get_ref() as Unit if shooter_ref != null else null
		_on_projectile_impacted(point, collider, who, shooter != null))
	var holder: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	holder.add_child(projectile)
	projectile.launch(origin, direction, data.projectile_speed, data.max_range)


func _on_projectile_impacted(point: Vector3, collider: Object, shooter: Unit, had_shooter: bool) -> void:
	if not is_inside_tree():
		return
	# Ist der Schütze inzwischen gefallen, verfällt der Treffer (Freund/Feind ist nicht mehr prüfbar).
	if had_shooter and shooter == null:
		return
	_show_effects(point, collider != null, collider)
	_apply_hit(point, collider, shooter)


## Verrechnet einen Treffer (direkt und Fläche) an `collider` bei `end_point`.
func _apply_hit(end_point: Vector3, collider: Object, shooter: Unit) -> void:
	var target := collider as Unit
	if target != null and should_damage(shooter, target):
		var applied := target.take_damage(damage_against(data, target), shooter)
		hit_unit.emit(target, applied)
	var building := collider as Building
	if building != null and should_damage_building(shooter, building):
		var building_damage := building.take_damage(data.damage * building_factor(data, building.data), shooter)
		hit_building.emit(building, building_damage)
	if data.splash_radius > 0.0 and collider != null and is_inside_tree():
		apply_splash(end_point, shooter, collider)


## Flächenschaden um `center` an feindlichen Einheiten und Gebäuden (das direkt getroffene Ziel ausgenommen).
func apply_splash(center: Vector3, shooter: Unit, direct_hit: Object = null) -> void:
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit == null or unit == direct_hit or not should_damage(shooter, unit):
			continue
		var falloff := splash_falloff(unit.global_position.distance_to(center), data.splash_radius)
		if falloff > 0.0:
			var factor := damage_factor(data, unit)
			hit_unit.emit(unit, unit.take_damage(data.splash_damage * falloff * factor, shooter))
	for node in get_tree().get_nodes_in_group("buildings"):
		var building := node as Building
		if building == null or building == direct_hit or not should_damage_building(shooter, building):
			continue
		var falloff := splash_falloff(building.global_position.distance_to(center), data.splash_radius + 4.0)
		if falloff > 0.0:
			building.take_damage(data.splash_damage * falloff * building_factor(data, building.data), shooter)


## Anteil des Flächenschadens bei `distance` (1 im Zentrum, 0 ab `radius`).
static func splash_falloff(distance: float, radius: float) -> float:
	if radius <= 0.0:
		return 0.0
	return clampf(1.0 - distance / radius, 0.0, 1.0)


## Schadensfaktor gegen ein Gebäude: building_damage_factor, aber 0 für Waffen ohne Sprengwirkung gegen
## Gebäude, die nur durch Explosionen zerstört werden können (BuildingData.explosive_only, z. B. Panzersperre).
static func building_factor(weapon_data: WeaponData, target: BuildingData) -> float:
	if target != null and target.explosive_only and not weapon_data.is_explosive():
		return 0.0
	return weapon_data.building_damage_factor


## Schaden eines direkten Treffers gegen `target` (Luft-/Bodenfaktor, Panzerung bei Fahrzeugen).
static func damage_against(weapon_data: WeaponData, target: Unit) -> float:
	return weapon_data.damage * damage_factor(weapon_data, target)


## Schadensfaktor einer Waffe gegen `target`: Luftfahrzeuge nach air_damage_factor, sonst
## ground_damage_factor und bei Fahrzeugen zusätzlich vehicle_damage_factor.
static func damage_factor(weapon_data: WeaponData, target: Unit) -> float:
	if target == null or target.data == null:
		return weapon_data.ground_damage_factor
	return damage_factor_for(weapon_data, target.data)


## Schadensfaktor gegen einen Einheitentyp (ohne Szene, z. B. für BalanceMath).
static func damage_factor_for(weapon_data: WeaponData, unit_data: UnitData) -> float:
	if unit_data == null:
		return weapon_data.ground_damage_factor
	if unit_data.is_aircraft:
		return weapon_data.air_damage_factor
	var factor := weapon_data.ground_damage_factor
	if unit_data.is_vehicle:
		factor *= weapon_data.vehicle_damage_factor
	return factor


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


func _show_effects(end_point: Vector3, did_hit: bool, collider: Object = null, normal: Vector3 = Vector3.UP) -> void:
	_flash_left = FLASH_TIME
	_flash.visible = true
	if not is_inside_tree():
		return
	if data.projectile_speed <= 0.0:
		_spawn_tracer(global_position, end_point)
	if not did_hit:
		return
	if data.is_explosive():
		_spawn_explosion(end_point)
		return
	var surface := WeaponEffects.surface_of(collider)
	WeaponEffects.spawn_impact(self, end_point, normal, surface)
	Sfx.play_3d(self, IMPACT_METAL_SOUND if surface == WeaponEffects.Surface.METAL else IMPACT_SOUND, end_point)


## Schussgeräusch und Mündungsfeuer beim Abfeuern (reine Darstellung).
func _play_fire_feedback(direction: Vector3) -> void:
	if not is_inside_tree():
		return
	Sfx.play_3d(self, data.fire_sound, global_position)
	var size := 1.4 if data.is_explosive() else 0.45
	WeaponEffects.spawn_muzzle_flash(self, global_position, direction, size)


## Größe der sichtbaren Explosion (Radius in m) einer Waffe mit Sprengwirkung.
static func explosion_radius(weapon_data: WeaponData) -> float:
	return clampf(weapon_data.splash_radius * 0.6, 0.8, 6.0)


## Leuchtspur vom Rohr zum Einschlag (kurz sichtbar), damit jeder Schuss erkennbar ist.
func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.5:
		return
	var tracer := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	var thick := data.is_explosive()
	mesh.top_radius = 0.06 if thick else 0.025
	mesh.bottom_radius = mesh.top_radius
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.85, 0.4, 0.9)
	mesh.material = material
	tracer.mesh = mesh
	tracer.top_level = true
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracer)
	var middle := (from + to) * 0.5
	var direction := (to - from).normalized()
	var up_axis := Vector3.FORWARD if absf(direction.dot(Vector3.UP)) > 0.99 else Vector3.UP
	var basis_x := direction.cross(up_axis).normalized()
	var basis_z := basis_x.cross(direction).normalized()
	tracer.global_transform = Transform3D(Basis(basis_x, direction, basis_z), middle)
	_impacts.append([tracer, TRACER_TIME])


## Feuerball am Einschlag: zeigt sichtbar, dass eine Sprengwaffe getroffen hat.
func _spawn_explosion(point: Vector3) -> void:
	var radius := explosion_radius(data)
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.55, 0.1, 0.85)
	mesh.material = material
	ball.mesh = mesh
	ball.top_level = true
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	ball.global_position = point
	ball.scale = Vector3.ONE * 0.3
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.2)
	light.light_energy = 6.0
	light.omni_range = radius * 4.0
	ball.add_child(light)
	var tween := ball.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ball, "scale", Vector3.ONE, EXPLOSION_TIME * 0.4)
	tween.tween_property(material, "albedo_color:a", 0.0, EXPLOSION_TIME)
	tween.tween_property(light, "light_energy", 0.0, EXPLOSION_TIME)
	tween.chain().tween_callback(ball.queue_free)
	WeaponEffects.spawn_explosion_extras(self, point, radius)
	Sfx.play_3d(self, explosion_sound(radius), point)
	GameEvents.explosion_happened.emit(point, radius)


## Geräusch einer Explosion nach ihrem sichtbaren Radius.
static func explosion_sound(radius: float) -> StringName:
	return &"explosion_large" if radius >= LARGE_EXPLOSION_RADIUS else &"explosion_small"