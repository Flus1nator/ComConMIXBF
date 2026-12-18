extends GutTest
## Tests für Nachschub (TeamEconomy), Einnahme (CaptureLogic), HUD-Text und Siegbedingung mit HQ.

const EconomyRes := preload("res://src/data/economy/default_economy.tres")

var _economy: TeamEconomy


func before_each() -> void:
	_economy = TeamEconomy.new(EconomyRes)


func test_starts_with_start_supply() -> void:
	assert_eq(_economy.supply, float(EconomyRes.start_supply))


func test_income_grows_with_points() -> void:
	assert_almost_eq(_economy.income_per_second(0), EconomyRes.base_income, 0.001)
	assert_almost_eq(_economy.income_per_second(2), EconomyRes.base_income + 2.0 * EconomyRes.point_income, 0.001)


func test_tick_adds_income() -> void:
	_economy.tick(10.0, 1)
	var expected := EconomyRes.start_supply + 10.0 * (EconomyRes.base_income + EconomyRes.point_income)
	assert_almost_eq(_economy.supply, expected, 0.001)


func test_spend_and_refuse_overspend() -> void:
	assert_true(_economy.try_spend(100))
	assert_almost_eq(_economy.supply, EconomyRes.start_supply - 100.0, 0.001)
	assert_false(_economy.try_spend(100000))
	assert_almost_eq(_economy.supply, EconomyRes.start_supply - 100.0, 0.001, "Fehlkauf darf nichts abziehen")
	_economy.refund(100)
	assert_almost_eq(_economy.supply, float(EconomyRes.start_supply), 0.001)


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
	var three := CaptureLogic.step(0.0, 3, 0, 1.0, 8.0)
	var ten := CaptureLogic.step(0.0, 10, 0, 1.0, 8.0)
	assert_almost_eq(ten, three, 0.0001)
	assert_lt(CaptureLogic.step(0.0, 0, 1, 1.0, 8.0), 0.0, "Rot schiebt Richtung -1")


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
	assert_eq(SupplyHud.format_supply(412.7, 5.0, 1), "Nachschub 412  (+5/s · 1 Punkt)")
	assert_eq(SupplyHud.format_supply(0.0, 2.5, 0), "Nachschub 0  (+2.5/s · 0 Punkte)")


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
