extends Node3D
## Einstiegsszene: Testkarte, Kommandokamera, Startaufstellung.
## Wird in Phase 1 schrittweise erweitert (siehe docs/ROADMAP.md).

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")
const TurretScene := preload("res://src/units/defense/turret.tscn")

## Soldaten pro Team zu Spielbeginn.
@export var soldiers_per_team: int = 6
## Panzer pro Team zu Spielbeginn.
@export var tanks_per_team: int = 1
## Fertige Geschütztürme an den vorderen Ecken jeder Basis zu Spielbeginn.
@export var start_turrets: bool = true

@onready var _map: GameMap = $Map
@onready var _units: Node3D = $Units
@onready var selection: SelectionManager = $SelectionManager
@onready var orders: CommandOrders = $CommandOrders
@onready var _mode_label: Label = $Hud/ModeLabel
@onready var _command_hud: CommandHud = $Hud/CommandHud
@onready var _result_label: Label = $Hud/ResultLabel
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var economy: MatchEconomy = $Economy
@onready var _supply_hud: SupplyHud = $Hud/SupplyHud
@onready var placer: BuildingPlacer = $BuildingPlacer
@onready var commander: CommanderAI = $CommanderAI

## Siegerteam, sobald die Partie entschieden ist (sonst MatchRules.NO_WINNER).
var winner: int = MatchRules.NO_WINNER

var _cycle := UnitCycle.new()
var _produced_count: Dictionary = {}


func _ready() -> void:
	print("[Main] Karte %s geladen (Godot %s)" % [map_name(), Engine.get_version_info().string])
	_apply_map_settings()
	# Jede Einheit (Start, Produktion, Aussteigen) bekommt die passende Navigationskarte.
	_units.child_entered_tree.connect(_on_unit_entered)
	_spawn_team(Teams.Team.BLUE)
	_spawn_team(Teams.Team.RED)
	_command_hud.selection = selection
	var command_camera := get_node_or_null("CommandCamera") as CommandCamera
	if command_camera != null:
		selection.group_focus_requested.connect(command_camera.focus_on)
	_supply_hud.economy = economy
	var panel := $Hud/ProductionPanel as ProductionPanel
	panel.selection = selection
	panel.account = economy.get_team(Teams.PLAYER_TEAM)
	panel.build_requested.connect(placer.start)
	placer.account = economy.get_team(Teams.PLAYER_TEAM)
	placer.requirements_check = func(data: BuildingData) -> String:
		return BuildRequirements.problem_text(data, completed_building_types(Teams.PLAYER_TEAM))
	panel.requirements_check = placer.requirements_check
	placer.placement_confirmed.connect(_on_placement_confirmed)
	commander.setup(economy.get_team(commander.team), _map, orders, place_building, placement_problem,
		get_team_buildings, get_team_units)
	commander.difficulty = MatchSettings.difficulty
	commander.think_interval = MatchSettings.ai_think_interval(MatchSettings.difficulty)
	economy.get_team(commander.team).income_multiplier = MatchSettings.ai_income_multiplier(MatchSettings.difficulty)
	ModeManager.possess_requested.connect(_on_possess_requested)
	ModeManager.mode_changed.connect(_on_mode_changed)
	ModeManager.switch_unit_requested.connect(_on_switch_unit_requested)
	GameEvents.unit_died.connect(_on_unit_died)
	GameEvents.building_destroyed.connect(_on_building_destroyed)
	for node in get_tree().get_nodes_in_group("buildings"):
		register_building(node as Building)
	_result_label.visible = false
	HudStyle.style_label(_mode_label, 14)
	_mode_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_mode_label(ModeManager.mode)
	_create_minimap()
	var markers := AttackMarkers.new()
	markers.name = "AttackMarkers"
	add_child(markers)
	var radio := get_node_or_null("RadioCallouts") as RadioCallouts
	if radio != null:
		radio.watch_orders(orders)
		radio.watch_headquarters(_map.get_headquarters(Teams.PLAYER_TEAM))


## Anzeigename der aktuellen Karte.
func map_name() -> String:
	return _map.info.display_name if _map.info != null else "Testkarte"


## Die Karte dieser Partie.
func get_map() -> GameMap:
	return _map


## Kamera-Grenzen und Zoom, Licht und Nebel des Krieges kommen aus der Karte (AP 4.15).
func _apply_map_settings() -> void:
	var bounds := _map.get_bounds()
	PlacementRules.map_bounds = bounds.grow(-2.0)
	var camera := get_node_or_null("CommandCamera") as CommandCamera
	if camera != null:
		camera.bounds = bounds.grow(-5.0)
		camera.max_distance = maxf(bounds.size.x, bounds.size.y) * 1.05
	var lighting := get_node_or_null("WorldLighting") as WorldLighting
	if lighting != null and _map.info != null:
		lighting.apply_map(_map.info)
	var fog := get_node_or_null("FogOfWar") as FogOfWar
	if fog != null:
		fog.configure(maxf(bounds.size.x, bounds.size.y) * 0.5, _map.ground_height)


func _create_minimap() -> void:
	var minimap := Minimap.new()
	minimap.name = "Minimap"
	$Hud.add_child(minimap)
	minimap.setup(_map, get_node_or_null("CommandCamera") as CommandCamera, orders, selection,
		get_node_or_null("FogOfWar") as FogOfWar)


## Alle lebenden Einheiten eines Teams in dieser Partie.
func get_team_units(team: Teams.Team) -> Array[Unit]:
	var result: Array[Unit] = []
	for child in _units.get_children():
		var unit := child as Unit
		if unit != null and unit.team == team and not unit.is_queued_for_deletion():
			result.append(unit)
	return result


func _spawn_team(team: Teams.Team) -> void:
	var points := _map.get_spawn_points(team)
	var facing := Vector3.FORWARD if team == Teams.Team.BLUE else Vector3.BACK
	for i in mini(soldiers_per_team, points.size()):
		var soldier: Unit = SoldierScene.instantiate()
		soldier.team = team
		soldier.name = "%s_Soldier%d" % [Teams.name_of(team), i + 1]
		# Transform vor dem Einfügen setzen (Units liegt im Ursprung): sonst entstehen
		# alle Körper kurz im Ursprung, überlappen und schieben sich gegenseitig weg.
		var spawn := points[i] + Vector3.UP * 0.1
		soldier.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), spawn)
		_units.add_child(soldier)
	for i in tanks_per_team:
		var tank: Unit = TankScene.instantiate()
		tank.team = team
		tank.name = "%s_Tank%d" % [Teams.name_of(team), i + 1]
		var spawn := _map.get_vehicle_spawn(team) + Vector3(i * 6.0, 0.2, 0)
		tank.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), spawn)
		_units.add_child(tank)
	if not start_turrets:
		return
	var sides := ["L", "R"]
	var positions := _map.get_start_defense_positions(team)
	for i in positions.size():
		var turret: Unit = TurretScene.instantiate()
		turret.team = team
		turret.name = "%s_Turm%s" % [Teams.name_of(team), sides[i] if i < sides.size() else str(i + 1)]
		turret.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), positions[i])
		_units.add_child(turret)


## F in der Kommandoansicht: übernimmt die erste ausgewählte Einheit.
func _on_possess_requested() -> void:
	var selected := selection.get_selected()
	if selected.is_empty():
		print("[Main] Keine Einheit ausgewählt – erst eine eigene Einheit anklicken")
		return
	ModeManager.possess(selected[0])


## V/C im Direktmodus: springt direkt in die nächste/vorige eigene Einheit.
## Gibt die neue Einheit zurück (oder null, wenn es keine andere gibt).
func switch_unit(direction: int) -> Unit:
	var current := ModeManager.possessed_unit
	var candidates := get_team_units(Teams.PLAYER_TEAM).filter(func(u: Unit) -> bool: return u.can_be_possessed())
	var next := _cycle.step(current, candidates, selection.get_selected(), direction)
	if next == null or not ModeManager.possess(next):
		return null
	return next as Unit


## Prüft die Siegbedingung (nach jedem Tod, sobald die Einheit entfernt ist).
func check_match_end() -> void:
	if winner != MatchRules.NO_WINNER:
		return
	var states: Dictionary = {}
	for team: Teams.Team in [Teams.Team.BLUE, Teams.Team.RED]:
		states[team] = team_state(team)
	var result := MatchRules.winner_from_states(states)
	if result == MatchRules.NO_WINNER:
		return
	winner = result
	_result_label.text = MatchRules.result_text(result)
	_result_label.visible = true
	pause_menu.show_result("Partie beendet")
	GameEvents.match_ended.emit(result)


## Stand eines Teams für die Siegbedingung: lebende Einheiten, HQ, Produktionsgebäude.
## Stationäre Verteidigung zählt nicht: Ein Team mit nur noch Türmen ist besiegt.
func team_state(team: Teams.Team) -> Dictionary:
	var alive := 0
	for unit in get_team_units(team):
		if unit.is_alive() and not unit.is_structure():
			alive += 1
	var producers := 0
	for building in get_team_buildings(team):
		if building.is_producer():
			producers += 1
	return {"units": alive, "hq": _map.get_headquarters(team) != null, "producers": producers}


## Daten aller fertig gebauten Gebäude eines Teams (für Bauvoraussetzungen).
func completed_building_types(team: Teams.Team) -> Array:
	var types: Array = []
	for building in get_team_buildings(team):
		if building.is_complete() and building.data != null and not types.has(building.data):
			types.append(building.data)
	return types


## Alle stehenden Gebäude eines Teams.
func get_team_buildings(team: Teams.Team) -> Array[Building]:
	var result: Array[Building] = []
	for node in get_tree().get_nodes_in_group("buildings"):
		var building := node as Building
		if building != null and building.team == team and building.is_alive() and not building.is_queued_for_deletion():
			result.append(building)
	return result


## Verbindet ein Gebäude mit der Partie (Nachschub-Konto, fertige Einheiten).
func register_building(building: Building) -> void:
	if building == null:
		return
	var production := building.get_production()
	if production == null:
		return
	production.account = economy.get_team(building.team)
	if not production.unit_ready.is_connected(_on_unit_ready):
		production.unit_ready.connect(_on_unit_ready.bind(building.team))


## Errichtet ein Gebäude (bezahlt, Bau startet, Navmesh wird neu gebacken). null = zu teuer/ungültig.
## Verteidigungsbauwerke mit Einheit als Szene (Schützengraben, Geschützturm) entstehen als DefenseStructure.
func place_building(data: BuildingData, team: Teams.Team, where: Transform3D) -> Node3D:
	if data == null or data.scene_path.is_empty():
		return null
	if BuildRequirements.missing(data, completed_building_types(team)) != null:
		return null
	if not economy.get_team(team).try_spend(data.cost):
		return null
	var node := (load(data.scene_path) as PackedScene).instantiate()
	var structure := node as DefenseStructure
	if structure != null:
		structure.team = team
		structure.transform = where
		_produced_count[team] = int(_produced_count.get(team, 0)) + 1
		structure.name = "%s_%s_N%d" % [Teams.name_of(team), data.display_name, _produced_count[team]]
		_units.add_child(structure)
		structure.start_construction(data.build_time)
		print("[Main] %s baut %s bei %s" % [Teams.name_of(team), data.display_name, where.origin])
		return structure
	var building := node as Building
	building.team = team
	building.transform = where
	_map.navigation_region.add_child(building, true)
	building.start_construction()
	register_building(building)
	# Grundfläche sofort aus den Navmeshes schneiden, damit Einheiten um die Baustelle laufen.
	_map.rebake_navigation()
	print("[Main] %s baut %s bei %s" % [Teams.name_of(team), data.display_name, where.origin])
	return building


## Grund, warum `team` bei `center` kein `data` bauen kann ("" = möglich). Für Spieler und KI gleich.
func placement_problem(data: BuildingData, team: Teams.Team, center: Vector3) -> String:
	var lacking := BuildRequirements.problem_text(data, completed_building_types(team))
	if not lacking.is_empty():
		return lacking
	var positions := BuildingPlacer.anchor_positions(get_tree(), team, data)
	var problem := PlacementRules.problem(center, data.size, positions, economy.data.build_radius,
		placer.is_blocked(data, center), economy.get_team(team).can_afford(data.cost))
	if problem.is_empty() and PlacementRules.blocks_exit(center, data.size, BuildingPlacer.exit_points(get_tree())):
		return "Versperrt einen Gebäudeausgang"
	return problem



func _on_placement_confirmed(data: BuildingData, where: Transform3D) -> void:
	var placed := place_building(data, Teams.PLAYER_TEAM, where)
	if placed is Building:
		selection.select_building(placed as Building)


## Erzeugt eine fertig gebaute Einheit am Ausgang und schickt sie zum Sammelpunkt.
func spawn_unit(data: UnitData, team: Teams.Team, spawn: Transform3D, rally: Vector3) -> Unit:
	if data == null or data.scene_path.is_empty():
		return null
	var scene := load(data.scene_path) as PackedScene
	if scene == null:
		return null
	var unit: Unit = scene.instantiate()
	unit.team = team
	_produced_count[team] = int(_produced_count.get(team, 0)) + 1
	unit.name = "%s_%s_N%d" % [Teams.name_of(team), data.display_name, _produced_count[team]]
	unit.transform = spawn
	_units.add_child(unit)
	orders.order_move([unit], rally)
	return unit


func _on_unit_entered(node: Node) -> void:
	var unit := node as Unit
	if unit != null:
		unit.set_navigation_map(_map.get_navigation_map_for(unit))


func _on_unit_ready(data: UnitData, spawn: Transform3D, rally: Vector3, team: Teams.Team) -> void:
	spawn_unit(data, team, spawn, rally)


func _on_building_destroyed(_building: Node3D) -> void:
	check_match_end.call_deferred()


func _on_unit_died(_unit: Node3D) -> void:
	check_match_end.call_deferred()


func _on_switch_unit_requested(direction: int) -> void:
	switch_unit(direction)


func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	_update_mode_label(new_mode)
	if new_mode == ModeManager.Mode.COMMAND:
		_cycle.reset()


func _update_mode_label(mode: int) -> void:
	var hint := "LMT: auswählen · Doppelklick: ganzer Typ · Strg+Zahl: Gruppe · RMT: Befehl · F: übernehmen" if mode == ModeManager.Mode.COMMAND else "Linksklick: schießen · Rechtsklick: zielen · R: nachladen · E: ein-/aussteigen · V/C: nächste/vorige Einheit · Tab: Kommandoansicht"
	_mode_label.text = "%s\n%s" % [ModeManager.mode_name(mode).to_upper(), hint]
