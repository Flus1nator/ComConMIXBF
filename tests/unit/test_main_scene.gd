extends GutTest
## Szenentest: Hauptszene stellt beide Teams auf.

const MainScene := preload("res://src/main/main.tscn")

var _main: Node3D


func before_all() -> void:
	_main = MainScene.instantiate()
	add_child(_main)


func after_all() -> void:
	ModeManager.release()
	_main.free()


func test_six_soldiers_and_one_tank_per_team() -> void:
	for team: Teams.Team in [Teams.Team.BLUE, Teams.Team.RED]:
		var units: Array = _main.get_team_units(team).filter(func(u: Unit) -> bool: return not u.is_structure())
		var tanks := units.filter(func(u: Unit) -> bool: return u is Tank)
		assert_eq(units.size() - tanks.size(), 6, "Soldaten")
		assert_eq(tanks.size(), 1, "Panzer")


func test_each_base_starts_with_two_turrets_at_front_corners() -> void:
	for team: Teams.Team in [Teams.Team.BLUE, Teams.Team.RED]:
		var turrets: Array = _main.get_team_units(team).filter(func(u: Unit) -> bool: return u.is_structure())
		assert_eq(turrets.size(), 2, "zwei Start-Türme")
		var hq_z := 93.0 if team == Teams.Team.BLUE else -93.0
		var xs: Array[float] = []
		for turret: DefenseStructure in turrets:
			assert_true(turret.is_complete(), "fertig gebaut")
			assert_true(turret.ai_controller.is_active(), "verteidigt selbst")
			assert_lt(absf(turret.global_position.z), absf(hq_z) - 25.0, "vor dem HQ")
			xs.append(turret.global_position.x)
		assert_lt(minf(xs[0], xs[1]), -15.0, "linke Ecke")
		assert_gt(maxf(xs[0], xs[1]), 15.0, "rechte Ecke")


func test_tanks_use_vehicle_navigation_map() -> void:
	var map: TestMap = _main.get_node("TestMap")
	for unit: Unit in _main.get_team_units(Teams.Team.BLUE):
		if unit.is_structure():
			continue  # Türme bewegen sich nicht und haben keinen NavigationAgent3D.
		var agent := unit.get_node("NavigationAgent3D") as NavigationAgent3D
		var expected := map.vehicle_navigation_map if unit is Tank else map.navigation_region.get_navigation_map()
		assert_eq(agent.get_navigation_map(), expected, "Falsche Navigationskarte für %s" % unit.name)


func test_teams_start_in_their_zones() -> void:
	for unit in _main.get_team_units(Teams.Team.BLUE):
		assert_gte(unit.global_position.z, 60.0, "Blaue Einheit nicht in der südlichen Startzone")
	for unit in _main.get_team_units(Teams.Team.RED):
		assert_lte(unit.global_position.z, -60.0, "Rote Einheit nicht in der nördlichen Startzone")


func test_possess_without_selection_does_nothing() -> void:
	_main.selection.clear_selection()
	ModeManager.possess_requested.emit()
	assert_true(ModeManager.is_command_mode())


func test_possess_request_takes_selected_soldier() -> void:
	var blue: Array = _main.get_team_units(Teams.Team.BLUE)
	_main.selection.select_units([blue[2]])
	ModeManager.possess_requested.emit()
	assert_eq(ModeManager.possessed_unit, blue[2])
	assert_true(ModeManager.is_direct_mode())
	assert_eq((ModeManager.possessed_unit as Unit).team, Teams.Team.BLUE)
	ModeManager.release()


func test_switch_unit_jumps_to_other_blue_soldier_in_direct_mode() -> void:
	var blue: Array = _main.get_team_units(Teams.Team.BLUE)
	_main.selection.clear_selection()
	ModeManager.possess(blue[0])
	var next: Unit = _main.switch_unit(1)
	assert_not_null(next)
	assert_ne(next, blue[0])
	assert_eq(next.team, Teams.Team.BLUE)
	assert_eq(ModeManager.possessed_unit, next)
	assert_true(ModeManager.is_direct_mode(), "kein Umweg über die Kommandoansicht")
	ModeManager.release()


func test_switch_unit_cycles_through_selection() -> void:
	var blue: Array = _main.get_team_units(Teams.Team.BLUE)
	_main.selection.select_units([blue[1], blue[3]])
	ModeManager.possess(blue[1])
	assert_eq(_main.switch_unit(1), blue[3])
	assert_eq(_main.switch_unit(1), blue[1])
	ModeManager.release()
	_main.selection.clear_selection()


func test_next_unit_action_emits_request_in_direct_mode_only() -> void:
	watch_signals(ModeManager)
	var press := InputEventAction.new()
	press.action = "next_unit"
	press.pressed = true
	ModeManager._unhandled_input(press)
	assert_signal_not_emitted(ModeManager, "switch_unit_requested")
	ModeManager.possess(_main.get_team_units(Teams.Team.BLUE)[0])
	ModeManager._unhandled_input(press)
	assert_signal_emitted_with_parameters(ModeManager, "switch_unit_requested", [1])
	ModeManager.release()


func test_huds_follow_mode() -> void:
	var command_hud: CommandHud = _main.get_node("Hud/CommandHud")
	var direct_hud: Control = _main.get_node("Hud/DirectHud")
	assert_eq(command_hud.selection, _main.selection)
	assert_true(command_hud.visible)
	assert_false(direct_hud.visible)
	ModeManager.possess(_main.get_team_units(Teams.Team.BLUE)[0])
	assert_false(command_hud.visible)
	assert_true(direct_hud.visible)
	ModeManager.release()
	assert_true(command_hud.visible)


func test_debug_overlay_toggles() -> void:
	var overlay: Label = _main.get_node("Hud/DebugOverlay")
	assert_false(overlay.visible)
	var press := InputEventAction.new()
	press.action = "toggle_debug"
	press.pressed = true
	overlay._unhandled_input(press)
	assert_true(overlay.visible)
	overlay._unhandled_input(press)
	assert_false(overlay.visible)


func test_barracks_are_registered() -> void:
	var blue_buildings: Array = _main.get_team_buildings(Teams.Team.BLUE)
	var barracks: Array = blue_buildings.filter(func(b: Building) -> bool: return b.get_production() != null)
	assert_eq(barracks.size(), 1, "Blau braucht eine Kaserne")
	var production: ProductionComponent = (barracks[0] as Building).get_production()
	assert_eq(production.account, _main.economy.get_team(Teams.Team.BLUE))


func test_spawned_unit_walks_to_rally_point() -> void:
	var barracks: Building = _main.get_team_buildings(Teams.Team.BLUE).filter(
		func(b: Building) -> bool: return b.get_production() != null)[0]
	var production := barracks.get_production()
	var before: int = _main.get_team_units(Teams.Team.BLUE).size()
	var unit: Unit = _main.spawn_unit(production.options[0], Teams.Team.BLUE,
		production.get_spawn_transform(), production.get_rally_point())
	assert_not_null(unit)
	assert_eq(_main.get_team_units(Teams.Team.BLUE).size(), before + 1)
	assert_lt(unit.global_position.distance_to(barracks.global_position), 12.0, "Einheit nicht am Ausgang")
	await wait_physics_frames(30)
	assert_eq((unit.ai_controller as AIController).state, AIController.State.MOVE)
	unit.take_damage(10000.0)
	await wait_frames(2)


func test_select_building_and_set_rally_point() -> void:
	var barracks: Building = _main.get_team_buildings(Teams.Team.BLUE).filter(
		func(b: Building) -> bool: return b.get_production() != null)[0]
	_main.selection.select_units([_main.get_team_units(Teams.Team.BLUE)[0]])
	_main.selection.select_building(barracks)
	assert_eq(_main.selection.get_selected_building(), barracks)
	assert_true(_main.selection.get_selected().is_empty(), "Gebäudeauswahl hebt Einheitenauswahl auf")
	assert_true(_main.orders.set_rally_point(barracks, Vector3(-20, 0, 70)))
	assert_eq(barracks.get_production().get_rally_point(), Vector3(-20, 0, 70))
	_main.selection.clear_selection()
	assert_null(_main.selection.get_selected_building())


func test_placement_checks() -> void:
	var data: BuildingData = load("res://src/data/buildings/barracks.tres")
	var placer: BuildingPlacer = _main.placer
	assert_eq(placer.check_placement(data, Vector3(0, 0, 93)), "Platz ist belegt", "HQ steht dort")
	assert_eq(placer.check_placement(data, Vector3(0, 0, -40)), "Zu weit von der eigenen Basis")
	assert_eq(placer.check_placement(data, Vector3(34, 0, 90)), "")
	placer.start(data)
	assert_true(placer.is_active())
	placer.cancel()
	assert_false(placer.is_active())


func test_place_building_pays_and_starts_construction() -> void:
	var data: BuildingData = load("res://src/data/buildings/barracks.tres")
	var account: TeamEconomy = _main.economy.get_team(Teams.Team.BLUE)
	account.money = 1000.0
	var building: Building = _main.place_building(data, Teams.Team.BLUE, Transform3D(Basis.IDENTITY, Vector3(34, 0, 90)))
	assert_not_null(building)
	assert_almost_eq(account.money, 1000.0 - data.cost, 1.0)
	assert_false(building.is_complete())
	assert_true(_main.get_team_buildings(Teams.Team.BLUE).has(building))
	assert_not_null(building.get_production().account, "Neue Kaserne ist mit dem Konto verbunden")
	account.money = 0.0
	assert_null(_main.place_building(data, Teams.Team.BLUE, Transform3D(Basis.IDENTITY, Vector3(34, 0, 76))),
		"Ohne Nachschub darf nichts gebaut werden")
	building.take_damage(100000.0)
	await wait_frames(2)


# Muss der letzte Test sein: löscht das rote Team aus.
func test_zz_victory_when_red_team_is_wiped_out() -> void:
	watch_signals(GameEvents)
	# Mit stehender Kaserne kann Rot nachbauen: erst Einheiten und Produktion weg = besiegt.
	for building in _main.get_team_buildings(Teams.Team.RED):
		if building.is_producer():
			building.take_damage(100000.0)
	for unit in _main.get_team_units(Teams.Team.RED):
		unit.take_damage(10000.0)
	await wait_frames(3)
	assert_eq(_main.winner, Teams.Team.BLUE)
	assert_signal_emitted_with_parameters(GameEvents, "match_ended", [Teams.Team.BLUE])
	var label: Label = _main.get_node("Hud/ResultLabel")
	assert_true(label.visible)
	assert_string_contains(label.text, "Sieg")
	assert_true(_main.pause_menu.showing_result, "Ergebnismenü fehlt")
