extends GutTest
## Tests für AP 3.2: Ballistik, Projektilwaffe und Scharfschütze.

const UnitScene := preload("res://src/units/unit.tscn")
const SniperScene := preload("res://src/units/sniper/sniper.tscn")
const SniperData := preload("res://src/data/units/sniper.tres")
const SoldierData := preload("res://src/data/units/soldier.tres")
const SniperRifle := preload("res://src/data/weapons/sniper_rifle.tres")
const BarracksScene := preload("res://src/buildings/barracks/barracks.tscn")


func test_drop_grows_with_square_of_distance() -> void:
	var near := Ballistics.drop_at(100.0, 350.0, 9.8)
	var far := Ballistics.drop_at(200.0, 350.0, 9.8)
	assert_almost_eq(near, 0.5 * 9.8 * pow(100.0 / 350.0, 2), 0.0001)
	assert_almost_eq(far, near * 4.0, 0.0001)
	assert_eq(Ballistics.drop_at(100.0, 0.0, 9.8), 0.0, "Hitscan hat keinen Abfall")


func test_position_at_matches_formula() -> void:
	var pos := Ballistics.position_at(Vector3.ZERO, Vector3(0, 0, -100), 10.0, 2.0)
	assert_almost_eq(pos.z, -200.0, 0.0001)
	assert_almost_eq(pos.y, -20.0, 0.0001)


func test_aim_point_compensates_drop() -> void:
	# Ein Geschoss, das auf den ausgeglichenen Punkt zielt, landet auf Zielhöhe.
	var shooter := Vector3(0, 1.6, 0)
	var target := Vector3(0, 1.6, -150)
	var aim := Ballistics.aim_point(shooter, target, Vector3.ZERO, 350.0, 9.8)
	assert_gt(aim.y, target.y, "Zielpunkt liegt über dem Ziel")
	var velocity := (aim - shooter).normalized() * 350.0
	var time := 150.0 / -velocity.z
	var arrive := Ballistics.position_at(shooter, velocity, 9.8, time)
	assert_almost_eq(arrive.y, target.y, 0.05)


func test_aim_point_leads_moving_target() -> void:
	var aim := Ballistics.aim_point(Vector3.ZERO, Vector3(0, 0, -100), Vector3(5, 0, 0), 350.0, 0.0)
	assert_gt(aim.x, 1.0, "Vorhalt in Bewegungsrichtung")


func test_sniper_data_outranges_soldier() -> void:
	assert_gt(SniperData.sight_range, SoldierData.sight_range)
	assert_gt(SniperRifle.damage, 80.0)
	assert_false(SniperRifle.automatic)
	assert_gt(SniperRifle.projectile_speed, 0.0)
	assert_lt(SniperData.aim_fov, ScopeOverlay.SCOPE_FOV, "Zielfernrohr-Zoom")


func test_barracks_offers_sniper() -> void:
	var barracks: Building = BarracksScene.instantiate()
	add_child_autofree(barracks)
	assert_true(barracks.get_production().options.has(SniperData))


func test_sniper_scene_uses_sniper_rifle() -> void:
	var sniper: Unit = SniperScene.instantiate()
	sniper.position = Vector3(50, 0, 50)
	add_child_autofree(sniper)
	assert_eq(sniper.data, SniperData)
	assert_eq(sniper.weapon.data, SniperRifle)


func test_projectile_hits_after_flight_time() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	var enemy := _make_unit(Teams.Team.RED, Vector3(0, 0, -60))
	await wait_physics_frames(2)
	# Viel Leben, damit der Treffer nicht tötet und messbar bleibt.
	enemy.health.setup(500.0)
	# Ohne Schwerkraft, damit der Test nur die Flugzeit prüft.
	shooter.weapon.data.gravity_scale = 0.0
	var origin := shooter.get_eye_position()
	var aim := enemy.global_position + Vector3.UP * 1.0
	assert_true(shooter.weapon.try_fire(origin, (aim - origin).normalized(), shooter))
	assert_eq(enemy.health.current_health, 500.0, "Treffer erst nach der Flugzeit")
	await wait_seconds(0.5)
	assert_almost_eq(enemy.health.current_health, 500.0 - SniperRifle.damage, 0.01, "Projektil hat getroffen")


func test_projectile_drops_under_gravity() -> void:
	var projectile := Projectile.new()
	add_child_autofree(projectile)
	projectile.gravity = 9.8
	# Weit weg von allem, damit der Strahl nichts trifft.
	projectile.launch(Vector3(500, 50, 500), Vector3.FORWARD, 100.0, 1000.0)
	await wait_physics_frames(30)
	var flown := 500.0 - projectile.global_position.z
	assert_gt(flown, 20.0, "Geschoss fliegt vorwärts")
	var time := flown / 100.0
	assert_almost_eq(projectile.global_position.y, 50.0 - 0.5 * 9.8 * time * time, 0.2)


func test_scope_overlay_only_when_aiming_with_scope() -> void:
	var sniper: Unit = SniperScene.instantiate()
	sniper.position = Vector3(-50, 0, 50)
	add_child_autofree(sniper)
	assert_false(ScopeOverlay.is_scoped(sniper))
	sniper.wants_aim = true
	assert_true(ScopeOverlay.is_scoped(sniper))
	var soldier := _make_unit(Teams.Team.BLUE, Vector3(-60, 0, 50))
	soldier.data.aim_fov = 50.0
	soldier.wants_aim = true
	assert_false(ScopeOverlay.is_scoped(soldier), "Normales Zielen ist kein Zielfernrohr")


func _make_unit(team: Teams.Team, pos: Vector3, with_weapon: bool = false) -> Unit:
	var unit: Unit = UnitScene.instantiate()
	unit.team = team
	var data := UnitData.new()
	data.max_health = 100.0
	unit.data = data
	if with_weapon:
		var weapon := WeaponComponent.new()
		weapon.name = "Weapon"
		var weapon_data := SniperRifle.duplicate() as WeaponData
		weapon_data.spread_degrees = 0.0
		weapon.data = weapon_data
		unit.get_node("Head").add_child(weapon)
	unit.position = pos
	add_child_autofree(unit)
	return unit
