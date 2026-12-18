extends GutTest
## Tests für WeaponState: Feuerrate, Magazin, Nachladen, Streuung.


func _data(fire_rate: float = 10.0, magazine: int = 3, reload_time: float = 1.5) -> WeaponData:
	var data := WeaponData.new()
	data.fire_rate = fire_rate
	data.magazine_size = magazine
	data.reload_time = reload_time
	return data


func test_starts_with_full_magazine() -> void:
	var state := WeaponState.new(_data())
	assert_eq(state.ammo, 3)
	assert_true(state.can_fire())


func test_fire_rate_limits_shots() -> void:
	var state := WeaponState.new(_data(10.0, 30))
	assert_true(state.try_fire())
	assert_false(state.try_fire(), "zweiter Schuss sofort danach ist zu früh")
	state.tick(0.05)
	assert_false(state.try_fire())
	state.tick(0.051)
	assert_true(state.try_fire(), "nach 0,1 s (10 Schuss/s) geht der nächste")


func test_shots_per_second_match_fire_rate() -> void:
	var state := WeaponState.new(_data(8.0, 1000))
	var shots := 0
	for i in 600:  # 10 Sekunden in 1/60-Schritten
		if state.try_fire():
			shots += 1
		state.tick(1.0 / 60.0)
	assert_between(shots, 78, 82)


func test_magazine_runs_empty() -> void:
	var state := WeaponState.new(_data(1000.0, 3))
	for i in 3:
		assert_true(state.try_fire())
		state.tick(0.01)
	assert_eq(state.ammo, 0)
	assert_false(state.try_fire())


func test_reload_takes_reload_time() -> void:
	var state := WeaponState.new(_data(1000.0, 3, 1.5))
	state.try_fire()
	assert_true(state.start_reload())
	assert_true(state.is_reloading())
	assert_false(state.can_fire(), "während des Nachladens kein Schuss")
	assert_false(state.tick(1.0))
	assert_eq(state.ammo, 2)
	assert_true(state.tick(0.6), "nach 1,5 s fertig")
	assert_eq(state.ammo, 3)
	assert_false(state.is_reloading())


func test_reload_refused_when_full_or_running() -> void:
	var state := WeaponState.new(_data())
	assert_false(state.start_reload(), "volles Magazin")
	state.try_fire()
	assert_true(state.start_reload())
	assert_false(state.start_reload(), "läuft schon")


func test_spread_zero_is_exact() -> void:
	var rng := RandomNumberGenerator.new()
	assert_eq(WeaponState.apply_spread(Vector3(0, 0, -2), 0.0, rng), Vector3(0, 0, -1))


func test_spread_stays_within_cone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for dir: Vector3 in [Vector3.FORWARD, Vector3.UP, Vector3(1, -1, 0.3)]:
		for i in 200:
			var result := WeaponState.apply_spread(dir, 5.0, rng)
			assert_almost_eq(result.length(), 1.0, 0.001)
			assert_true(rad_to_deg(result.angle_to(dir)) <= 5.001)
