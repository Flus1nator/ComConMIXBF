extends GutTest
## Tests für AP 3.7: Luftabwehr und Schadensfaktoren Luft/Boden.

const FlakScene := preload("res://src/units/flak/flak.tscn")
const FlakData := preload("res://src/data/units/flak.tres")
const Flak := preload("res://src/data/weapons/flak_cannon.tres")
const Rifle := preload("res://src/data/weapons/rifle.tres")
const Cannon := preload("res://src/data/weapons/cannon.tres")
const Howitzer := preload("res://src/data/weapons/howitzer.tres")
const HeliScene := preload("res://src/units/helicopter/helicopter.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")
const SoldierScene := preload("res://src/units/soldier/soldier.tscn")
const FactoryScene := preload("res://src/buildings/factory/factory.tscn")


func test_damage_factors_against_air_and_ground() -> void:
	var heli: Unit = HeliScene.instantiate()
	var soldier: Unit = SoldierScene.instantiate()
	add_child_autofree(heli)
	heli.global_position = Vector3(800, 30, 800)
	soldier.position = Vector3(810, 0.1, 800)
	add_child_autofree(soldier)
	assert_eq(WeaponComponent.damage_against(Flak, heli), Flak.damage, "Flak voll gegen Luft")
	assert_almost_eq(WeaponComponent.damage_against(Flak, soldier), Flak.damage * 0.25, 0.001, "schwach am Boden")
	assert_lt(WeaponComponent.damage_against(Rifle, heli), 3.0, "Gewehr kaum gegen Luft")
	assert_eq(WeaponComponent.damage_against(Cannon, heli), 0.0, "Panzerkanone nicht gegen Luft")
	assert_false(Howitzer.can_hit_air())
	assert_true(Flak.can_hit_ground())


func test_ground_vehicle_factor_still_applies() -> void:
	var tank: Unit = TankScene.instantiate()
	tank.position = Vector3(-800, 0.2, 800)
	add_child_autofree(tank)
	assert_almost_eq(WeaponComponent.damage_against(Flak, tank), Flak.damage * 0.25 * 0.3, 0.001)


func test_factory_builds_flak() -> void:
	var factory: Building = FactoryScene.instantiate()
	add_child_autofree(factory)
	assert_true(factory.get_production().options.has(FlakData))


func test_flak_prefers_aircraft_over_closer_ground_target() -> void:
	_add_floor(Vector3(800, 0, -800))
	var flak: Unit = FlakScene.instantiate()
	flak.team = Teams.Team.BLUE
	flak.position = Vector3(800, 0.2, -800)
	add_child_autofree(flak)
	var soldier: Unit = SoldierScene.instantiate()
	soldier.team = Teams.Team.RED
	soldier.position = Vector3(800, 0.1, -820)
	add_child_autofree(soldier)
	var heli: Unit = HeliScene.instantiate()
	heli.team = Teams.Team.RED
	heli.position = Vector3(800, 25, -880)
	add_child_autofree(heli)
	heli.ai_controller.deactivate()
	soldier.ai_controller.deactivate()
	await wait_physics_frames(10)
	assert_eq((flak.ai_controller as AIController).target, heli)


func test_tank_ignores_aircraft() -> void:
	_add_floor(Vector3(-800, 0, -800))
	var tank: Unit = TankScene.instantiate()
	tank.team = Teams.Team.BLUE
	tank.position = Vector3(-800, 0.2, -800)
	add_child_autofree(tank)
	var heli: Unit = HeliScene.instantiate()
	heli.team = Teams.Team.RED
	heli.position = Vector3(-800, 15, -840)
	add_child_autofree(heli)
	heli.ai_controller.deactivate()
	await wait_physics_frames(10)
	assert_null((tank.ai_controller as AIController).target)


func _add_floor(pos: Vector3) -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(pos.x, -0.5, pos.z)
	add_child_autofree(floor_body)
