extends GutTest
## Tests für Gebäude: Leben, Zerstörung, Schaden nur von Feinden.

const HqScene := preload("res://src/buildings/hq/hq.tscn")
const SoldierScene := preload("res://src/units/soldier/soldier.tscn")


func _make_hq(team: Teams.Team) -> Building:
	var hq: Building = HqScene.instantiate()
	hq.team = team
	add_child_autofree(hq)
	return hq


func test_hq_uses_data_health() -> void:
	var hq := _make_hq(Teams.Team.RED)
	assert_eq(hq.health.max_health, hq.data.max_health)
	assert_true(hq.is_alive())
	assert_true(hq.is_in_group("buildings"))
	assert_false(hq.is_producer())


func test_hq_is_destroyed() -> void:
	var hq := _make_hq(Teams.Team.RED)
	watch_signals(hq)
	hq.take_damage(hq.data.max_health + 1.0)
	assert_false(hq.is_alive())
	assert_signal_emitted(hq, "destroyed")


func test_only_enemies_damage_buildings() -> void:
	var hq := _make_hq(Teams.Team.RED)
	var blue: Unit = SoldierScene.instantiate()
	blue.team = Teams.Team.BLUE
	var red: Unit = SoldierScene.instantiate()
	red.team = Teams.Team.RED
	add_child_autofree(blue)
	add_child_autofree(red)
	assert_true(WeaponComponent.should_damage_building(blue, hq))
	assert_false(WeaponComponent.should_damage_building(red, hq))
	assert_true(hq.is_enemy_of(blue))
	assert_false(hq.is_enemy_of(red))
