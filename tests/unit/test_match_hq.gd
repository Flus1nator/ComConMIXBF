extends GutTest
## Szenentest: Hauptquartiere, Nachschubpunkte und Niederlage bei HQ-Verlust.

const MainScene := preload("res://src/main/main.tscn")

var _main: Node3D


func before_all() -> void:
	_main = MainScene.instantiate()
	add_child(_main)


func after_all() -> void:
	ModeManager.release()
	get_tree().paused = false
	_main.free()


func test_each_team_has_hq() -> void:
	var map: TestMap = _main.get_node("TestMap")
	assert_not_null(map.get_headquarters(Teams.Team.BLUE))
	assert_not_null(map.get_headquarters(Teams.Team.RED))
	assert_true(_main.team_state(Teams.Team.BLUE)["hq"])


func test_map_has_three_neutral_supply_points() -> void:
	var map: TestMap = _main.get_node("TestMap")
	var points := map.get_supply_points()
	assert_eq(points.size(), 3)
	for point in points:
		assert_eq(point.owner_team, CaptureLogic.NO_TEAM)


func test_economy_pays_income() -> void:
	var account: TeamEconomy = _main.economy.get_team(Teams.Team.BLUE)
	var before := account.money
	await wait_physics_frames(10)
	assert_gt(account.money, before)


func test_supply_hud_shows_resources() -> void:
	await wait_frames(2)
	var label: Label = _main.get_node("Hud/SupplyHud")
	assert_string_contains(label.text, "Geld")
	assert_string_contains(label.text, "Metall")


# Muss der letzte Test sein: zerstört das rote HQ.
func test_zz_destroying_red_hq_wins() -> void:
	watch_signals(GameEvents)
	var map: TestMap = _main.get_node("TestMap")
	var hq := map.get_headquarters(Teams.Team.RED)
	hq.take_damage(100000.0)
	await wait_frames(3)
	assert_eq(_main.winner, Teams.Team.BLUE)
	assert_signal_emitted_with_parameters(GameEvents, "match_ended", [Teams.Team.BLUE])
