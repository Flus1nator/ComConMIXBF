extends GutTest
## Tests für Nachschub (TeamEconomy), Einnahme (CaptureLogic), HUD-Text und Siegbedingung mit HQ.

const EconomyRes := preload("res://src/data/economy/default_economy.tres")

var _economy: TeamEconomy


func before_each() -> void:
	_economy = TeamEconomy.new(EconomyRes)


func test_starts_with_start_money() -> void:
	assert_eq(_economy.money, float(EconomyRes.start_money))


func test_income_grows_with_points() -> void:
	assert_almost_eq(_economy.income_per_second(0), EconomyRes.base_income, 0.001)
	assert_almost_eq(_economy.income_per_second(2), EconomyRes.base_income + 2.0 * EconomyRes.point_income, 0.001)


func test_tick_adds_income() -> void:
	_economy.tick(10.0, 1)
	var expected := EconomyRes.start_money + 10.0 * (EconomyRes.base_income + EconomyRes.point_income)
	assert_almost_eq(_economy.money, expected, 0.001)


func test_spend_and_refuse_overspend() -> void:
	assert_true(_economy.try_spend(100))
	assert_almost_eq(_economy.money, EconomyRes.start_money - 100.0, 0.001)
	assert_false(_economy.try_spend(100000))
	assert_almost_eq(_economy.money, EconomyRes.start_money - 100.0, 0.001, "Fehlkauf darf nichts abziehen")
	_economy.refund(100)
	assert_almost_eq(_economy.money, float(EconomyRes.start_money), 0.001)


func test_negative_cost_is_rejected() -> void:
	assert_false(_economy.try_spend(-50))


func test_capture_single_soldier_takes_capture_time() -> void:
	var control := 0.0
	for _i in 80:
		control = CaptureLogic.step(control, 1, 0, 0.1, 8.0)
	assert_almost_eq(control, 1.0, 0.001)
	assert_eq(CaptureLogic.owner_after(CaptureLogic.NO_TEAM, control), Teams.Team.BLUE)


func test_capture_contested_or_empty_does_not_move() -> void:
	assert_eq(CaptureLogic.step(0.3, 2, 1, 1.0, 8.0), 0.3)
	assert_eq(CaptureLogic.step(0.3, 0, 0, 1.0, 8.0), 0.3)


func test_capture_speed_is_capped() -> void:
	var five := CaptureLogic.step(0.0, 5, 0, 1.0, 8.0)
	var ten := CaptureLogic.step(0.0, 10, 0, 1.0, 8.0)
	assert_almost_eq(ten, five, 0.0001)
	assert_lt(CaptureLogic.step(0.0, 0, 1, 1.0, 8.0), 0.0, "Rot schiebt Richtung -1")


func test_more_units_capture_faster() -> void:
	# Eine Einheit wie bisher (capture_time), jede weitere beschleunigt bis zum Fünffachen.
	var one := CaptureLogic.step(0.0, 1, 0, 1.0, 8.0)
	assert_almost_eq(one, 1.0 / 8.0, 0.0001)
	for count in range(2, CaptureLogic.MAX_SPEED_FACTOR + 1):
		assert_almost_eq(CaptureLogic.step(0.0, count, 0, 1.0, 8.0), count / 8.0, 0.0001)
	assert_eq(CaptureLogic.speed_factor(0), 0)
	assert_eq(CaptureLogic.speed_factor(4), 4)
	assert_eq(CaptureLogic.speed_factor(20), CaptureLogic.MAX_SPEED_FACTOR)


func test_owner_is_neutralised_before_capture() -> void:
	# Blau hält, Rot drückt zurück: erst bei 0 wird der Punkt neutral, bei -1 gehört er Rot.
	assert_eq(CaptureLogic.owner_after(Teams.Team.BLUE, 0.4), Teams.Team.BLUE)
	assert_eq(CaptureLogic.owner_after(Teams.Team.BLUE, 0.0), CaptureLogic.NO_TEAM)
	assert_eq(CaptureLogic.owner_after(CaptureLogic.NO_TEAM, -0.5), CaptureLogic.NO_TEAM)
	assert_eq(CaptureLogic.owner_after(CaptureLogic.NO_TEAM, -1.0), Teams.Team.RED)


func test_supply_point_node_changes_owner() -> void:
	var point := SupplyPoint.new()
	add_child_autofree(point)
	point.set_physics_process(false)
	watch_signals(point)
	point.advance(EconomyRes.capture_time + 0.1, 0, 1)
	assert_eq(point.owner_team, Teams.Team.RED)
	assert_signal_emitted_with_parameters(point, "owner_changed", [Teams.Team.RED])


func test_supply_hud_text() -> void:
	assert_eq(SupplyHud.format_resources(412.7, 5.0, 1, 300.4, 1200), "Geld 412  (+5/s · 1 Punkt)   Metall 300 / 1200")
	assert_eq(SupplyHud.format_resources(0.0, 2.5, 0, 0.0, 1200), "Geld 0  (+2.5/s · 0 Punkte)   Metall 0 / 1200")


func test_starts_with_metal() -> void:
	assert_eq(_economy.metal, float(EconomyRes.start_metal))


func test_spend_needs_money_and_metal() -> void:
	_economy.money = 1000.0
	_economy.metal = 100.0
	assert_false(_economy.try_spend(300, 150), "zu wenig Metall")
	assert_almost_eq(_economy.money, 1000.0, 0.001, "Fehlkauf darf kein Geld abziehen")
	assert_true(_economy.try_spend(300, 100))
	assert_almost_eq(_economy.money, 700.0, 0.001)
	assert_almost_eq(_economy.metal, 0.0, 0.001)
	_economy.refund(300, 100)
	assert_almost_eq(_economy.metal, 100.0, 0.001)
	assert_false(_economy.try_spend(0, -5))


func test_money_is_capped() -> void:
	_economy.money = float(EconomyRes.money_cap) - 10.0
	_economy.tick(100.0, 3)
	assert_almost_eq(_economy.money, float(EconomyRes.money_cap), 0.001)
	# Über der Grenze (z. B. Erstattung) wird nichts abgezogen.
	_economy.money = float(EconomyRes.money_cap) + 50.0
	_economy.tick(1.0, 0)
	assert_almost_eq(_economy.money, float(EconomyRes.money_cap) + 50.0, 0.001)


func test_metal_has_no_regular_income() -> void:
	_economy.metal = 500.0
	_economy.tick(600.0, 5)
	assert_almost_eq(_economy.metal, 500.0, 0.001, "Nachschubpunkte bringen kein Metall")


func test_metal_reserve_refills_slowly_up_to_reserve() -> void:
	_economy.metal = 0.0
	_economy.tick(10.0, 0)
	assert_almost_eq(_economy.metal, 10.0 * EconomyRes.metal_reserve_rate, 0.001)
	_economy.tick(10000.0, 0)
	assert_almost_eq(_economy.metal, float(EconomyRes.metal_reserve), 0.001, "nie über die Notreserve")


func test_salvage_only_from_vehicles_and_capped() -> void:
	var tank: UnitData = load("res://src/data/units/tank.tres")
	var soldier: UnitData = load("res://src/data/units/soldier.tres")
	assert_eq(TeamEconomy.salvage_for(soldier, 0.6), 0)
	assert_eq(TeamEconomy.salvage_for(tank, 0.6), floori(tank.metal_cost * 0.6))
	_economy.metal = float(EconomyRes.metal_cap) - 10.0
	assert_eq(_economy.add_metal(100), 10, "nur bis zur Obergrenze")
	assert_almost_eq(_economy.metal, float(EconomyRes.metal_cap), 0.001)


func test_match_economy_salvages_destroyed_enemy_vehicle() -> void:
	var economy := MatchEconomy.new()
	add_child_autofree(economy)
	var tank: Unit = load("res://src/units/tank/tank.tscn").instantiate()
	tank.team = Teams.Team.RED
	tank.position = Vector3(900, 0.2, 900)
	add_child_autofree(tank)
	var blue := economy.get_team(Teams.Team.BLUE)
	var red := economy.get_team(Teams.Team.RED)
	blue.metal = 0.0
	red.metal = 0.0
	economy.on_unit_destroyed(tank)
	assert_almost_eq(blue.metal, float(TeamEconomy.salvage_for(tank.data, EconomyRes.salvage_share)), 0.001,
		"Blau birgt Metall aus dem roten Panzer")
	assert_almost_eq(red.metal, 0.0, 0.001, "eigene Verluste bringen nichts")


func test_defeated_without_hq() -> void:
	assert_true(MatchRules.is_defeated(10, false, 2))


func test_not_defeated_with_hq_and_units_or_production() -> void:
	assert_false(MatchRules.is_defeated(3, true, 0))
	assert_false(MatchRules.is_defeated(0, true, 1))
	assert_true(MatchRules.is_defeated(0, true, 0))


func test_winner_from_states() -> void:
	var states := {
		Teams.Team.BLUE: {"units": 4, "hq": true, "producers": 0},
		Teams.Team.RED: {"units": 6, "hq": false, "producers": 1},
	}
	assert_eq(MatchRules.winner_from_states(states), Teams.Team.BLUE)
	states[Teams.Team.RED]["hq"] = true
	assert_eq(MatchRules.winner_from_states(states), MatchRules.NO_WINNER)
