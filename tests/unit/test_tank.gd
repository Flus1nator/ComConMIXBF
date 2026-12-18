extends GutTest
## Tests für Panzer: Fahrwerk, Turm, Schadensmodell.

const TankScene := preload("res://src/units/tank/tank.tscn")
const Rifle := preload("res://src/data/weapons/rifle.tres")
const Cannon := preload("res://src/data/weapons/cannon.tres")
const SoldierScene := preload("res://src/units/soldier/soldier.tscn")


func test_drive_without_input_stands_still() -> void:
	assert_eq(TankMath.drive(0.3, Vector3.ZERO, 9.0, 1.0, 0.1), Vector2(0.3, 0.0))


func test_drive_straight_ahead_full_speed() -> void:
	var result := TankMath.drive(0.0, Vector3.FORWARD, 9.0, 1.0, 0.1)
	assert_almost_eq(result.x, 0.0, 0.0001)
	assert_almost_eq(result.y, 9.0, 0.0001)


func test_drive_sideways_pivots_in_place() -> void:
	# Ziel 90° rechts (+X): erst drehen, nicht fahren.
	var result := TankMath.drive(0.0, Vector3.RIGHT, 9.0, deg_to_rad(75.0), 0.1)
	assert_almost_eq(result.y, 0.0, 0.0001)
	assert_almost_eq(result.x, -deg_to_rad(7.5), 0.0001, "dreht mit turn_speed Richtung +X")


func test_drive_backwards_reverses() -> void:
	var result := TankMath.drive(0.0, Vector3.BACK, 9.0, 1.0, 0.1)
	assert_lt(result.y, 0.0, "fährt rückwärts")
	assert_almost_eq(result.x, 0.0, 0.0001, "wendet nicht")


func test_turret_step_turns_towards_world_yaw() -> void:
	var local := 0.0
	for _i in 30:
		local = TankMath.turret_step(local, 0.5, 0.5 + PI / 2.0, deg_to_rad(90.0), 0.1)
	assert_almost_eq(local, PI / 2.0, 0.0001)


func test_rifle_barely_hurts_tank_cannon_kills_soldier() -> void:
	var tank: Unit = TankScene.instantiate()
	var soldier: Unit = SoldierScene.instantiate()
	add_child_autofree(tank)
	add_child_autofree(soldier)
	assert_lt(WeaponComponent.damage_against(Rifle, tank), 3.0)
	assert_eq(WeaponComponent.damage_against(Cannon, soldier), Cannon.damage)
	assert_gte(WeaponComponent.damage_against(Cannon, soldier), soldier.data.max_health)


func test_splash_falloff() -> void:
	assert_eq(WeaponComponent.splash_falloff(0.0, 5.0), 1.0)
	assert_almost_eq(WeaponComponent.splash_falloff(2.5, 5.0), 0.5, 0.0001)
	assert_eq(WeaponComponent.splash_falloff(6.0, 5.0), 0.0)
	assert_eq(WeaponComponent.splash_falloff(1.0, 0.0), 0.0)


func test_tank_turret_follows_look_direction() -> void:
	var tank: Tank = TankScene.instantiate()
	add_child_autofree(tank)
	tank.ai_controller.deactivate()
	tank.look_direction = Vector3.RIGHT
	await wait_physics_frames(100)
	var aim := tank.get_aim_direction()
	assert_gt(aim.x, 0.95, "Turm zeigt nach +X")
	assert_almost_eq(tank.rotation.y, 0.0, 0.001, "Wanne dreht nicht mit")


func test_splash_hits_nearby_enemy_soldier() -> void:
	var gun := WeaponComponent.new()
	gun.data = Cannon
	add_child_autofree(gun)
	var shooter: Unit = SoldierScene.instantiate()
	shooter.team = Teams.Team.BLUE
	shooter.position = Vector3(50, 0, 0)
	add_child_autofree(shooter)
	var enemy: Unit = SoldierScene.instantiate()
	enemy.team = Teams.Team.RED
	enemy.position = Vector3(0, 0, 2)
	add_child_autofree(enemy)
	var friend: Unit = SoldierScene.instantiate()
	friend.team = Teams.Team.BLUE
	friend.position = Vector3(0, 0, -2)
	add_child_autofree(friend)
	gun.apply_splash(Vector3.ZERO, shooter)
	assert_lt(enemy.health.current_health, enemy.data.max_health, "Feind nimmt Flächenschaden")
	assert_eq(friend.health.current_health, friend.data.max_health, "Kein Eigenbeschuss")
