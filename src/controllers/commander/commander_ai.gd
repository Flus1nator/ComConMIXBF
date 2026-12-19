class_name CommanderAI
extends Node
## KI-Kommandant eines Teams: baut nach CommanderPlan, hält die Produktion am Laufen,
## schickt freie Einheiten zu Nachschubpunkten, sammelt Angriffswellen (WavePlan) und verteidigt die Basis.
##
## Wie der Spieler wirkt er nur über die Partie (eingespeiste Callables) und die AIController
## seiner Einheiten; er steuert keine Einheit direkt.

@export var team: Teams.Team = Teams.Team.RED
## Sekunden zwischen zwei Entscheidungen.
@export var think_interval: float = 1.5
## Wartezeit nach Spielbeginn.
@export var start_delay: float = 3.0
## Einheiten pro Nachschubpunkt.
@export var units_per_point: int = 2
@export var enabled: bool = true
## Schwierigkeitsgrad (Wellengröße, Takt; das Einkommen setzt die Partie).
@export var difficulty: MatchSettings.Difficulty = MatchSettings.Difficulty.NORMAL

const BarracksData := preload("res://src/data/buildings/barracks.tres")
const FactoryData := preload("res://src/data/buildings/factory.tres")
const AirfieldData := preload("res://src/data/buildings/airfield.tres")
const TurretData := preload("res://src/data/buildings/turret.tres")

## Von der Partie gesetzt (siehe setup).
var account: TeamEconomy
var map: GameMap
var orders: CommandOrders
var _place_building: Callable
var _placement_problem: Callable
var _get_buildings: Callable
var _get_units: Callable

## Einheit → Nachschubpunkt, zu dem sie geschickt wurde.
var assignments: Dictionary = {}
## Einheiten der laufenden Angriffswelle.
var wave: Array[Unit] = []
## Anzahl gestarteter Wellen (Log, Tests).
var waves_launched: int = 0
## Sekunden seit Spielbeginn (für die Wellengröße).
var elapsed: float = 0.0
## Gerade wird die Basis verteidigt.
var defending: bool = false
var _left := 0.0


## Verbindet den Kommandanten mit der Partie.
func setup(team_account: TeamEconomy, test_map: GameMap, command_orders: CommandOrders, place_building: Callable,
		placement_problem: Callable, get_buildings: Callable, get_units: Callable) -> void:
	account = team_account
	map = test_map
	orders = command_orders
	_place_building = place_building
	_placement_problem = placement_problem
	_get_buildings = get_buildings
	_get_units = get_units
	_left = start_delay


func _physics_process(delta: float) -> void:
	if not enabled or account == null:
		return
	elapsed += delta
	_left -= delta
	if _left <= 0.0:
		_left = think_interval
		think()


## Eine Entscheidungsrunde: bauen, produzieren, Nachschubpunkte besetzen.
func think() -> void:
	var buildings: Array = _get_buildings.call(team)
	var all_units: Array = _get_units.call(team)
	# Verteidigungsbauwerke kämpfen selbst, zählen aber nicht zur beweglichen Armee.
	var units: Array = all_units.filter(func(u: Unit) -> bool: return not u.is_structure())
	var producers: Array[ProductionComponent] = []
	var state := {"money": account.money, "metal": account.metal, "army": units.size(), "barracks": 0,
		"barracks_complete": 0, "factories": 0, "factories_complete": 0, "airfields": 0, "defenses": all_units.size() - units.size(), "producers": [],
		"own_roles": count_roles(units), "enemy_roles": count_roles(_enemy_units())}
	for building: Building in buildings:
		if building.data == BarracksData:
			state["barracks"] += 1
			if building.is_complete():
				state["barracks_complete"] += 1
		elif building.data == FactoryData:
			state["factories"] += 1
			if building.is_complete():
				state["factories_complete"] += 1
		elif building.data == AirfieldData:
			state["airfields"] += 1
		var production := building.get_production()
		if production != null and not production.options.is_empty():
			producers.append(production)
			state["producers"].append({"options": production.options, "queue": production.queue.items.size(),
				"ready": production.is_ready()})
	for action in CommanderPlan.decide(state, {"barracks": BarracksData, "factory": FactoryData,
			"airfield": AirfieldData, "defense": TurretData}):
		if action["type"] == "build":
			_build(action["building"])
		elif action["type"] == "train":
			producers[int(action["producer"])].order_unit(action["unit"])
	# filter() liefert ein untypisiertes Array; assign() übernimmt es in das typisierte Array[Unit].
	wave.assign(wave.filter(func(u: Variant) -> bool: return is_instance_valid(u) and (u as Unit).is_alive()))
	if _defend_base(units, buildings):
		return
	_send_to_supply_points(units)
	_manage_wave(units)


## Anzahl Einheiten je Rolle (für die Truppenmischung).
static func count_roles(units: Array) -> Dictionary:
	var counts := {}
	for node: Variant in units:
		var unit := node as Unit
		if unit == null or not is_instance_valid(unit) or unit.data == null:
			continue
		counts[unit.data.role] = int(counts.get(unit.data.role, 0)) + 1
	return counts


func _enemy_units() -> Array:
	var result: Array = []
	for node in get_tree().get_nodes_in_group("units"):
		var other := node as Unit
		if other != null and other.is_alive() and other.team != team:
			result.append(other)
	return result


## Feinde an der Basis: alle Einheiten außer der Welle greifen dort an. true = Verteidigung läuft.
func _defend_base(units: Array, buildings: Array) -> bool:
	var enemies: Array[Vector3] = []
	for node in get_tree().get_nodes_in_group("units"):
		var other := node as Unit
		if other != null and other.is_alive() and other.team != team:
			enemies.append(other.global_position)
	var bases: Array[Vector3] = []
	for building: Building in buildings:
		bases.append(building.global_position)
	var threat: Variant = WavePlan.threat_near_base(enemies, bases)
	if threat == null:
		if defending:
			defending = false
			print("[CommanderAI] %s: Basis wieder sicher" % Teams.name_of(team))
		return false
	if not defending:
		defending = true
		print("[CommanderAI] %s verteidigt die Basis bei %s" % [Teams.name_of(team), threat])
	var defenders: Array = []
	for unit: Unit in units:
		if wave.has(unit) or not _is_free_to_command(unit):
			continue
		var ai := unit.ai_controller as AIController
		if ai.is_idle() or assignments.has(unit):
			defenders.append(unit)
			assignments.erase(unit)
	if not defenders.is_empty():
		orders.order_move(defenders, threat)
	return true


## Sammelt freie Einheiten zu einer Welle und führt sie von Ziel zu Ziel.
func _manage_wave(units: Array) -> void:
	if wave.is_empty():
		var pool: Array[Unit] = []
		for unit: Unit in units:
			if assignments.has(unit) or not _is_free_to_command(unit):
				continue
			if (unit.ai_controller as AIController).is_idle():
				pool.append(unit)
		if pool.size() < WavePlan.wave_size(elapsed, difficulty):
			return
		wave = pool
		waves_launched += 1
		print("[CommanderAI] %s startet Welle %d mit %d Einheiten" % [Teams.name_of(team), waves_launched, wave.size()])
		_order_wave_attack(wave)
		return
	# Eingetroffene Einheiten bekommen das nächste Ziel.
	var waiting: Array[Unit] = []
	for unit in wave:
		if _is_free_to_command(unit) and (unit.ai_controller as AIController).is_idle():
			waiting.append(unit)
	if not waiting.is_empty():
		_order_wave_attack(waiting)


func _order_wave_attack(group: Array[Unit]) -> void:
	var hq := map.get_headquarters(team)
	var own_base := hq.global_position if hq != null else Vector3.ZERO
	var enemy_points: Array[Vector3] = []
	for point in map.get_supply_points():
		if point.owner_team != team:
			enemy_points.append(point.global_position)
	var target_point: Variant = WavePlan.nearest_point(own_base, enemy_points)
	if target_point != null:
		orders.order_move(group, target_point)
		return
	var target_building := _nearest_enemy_building(group[0].global_position)
	if target_building == null:
		return
	for unit in group:
		(unit.ai_controller as AIController).attack_building(target_building)


func _nearest_enemy_building(from: Vector3) -> Building:
	var best: Building = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group("buildings"):
		var building := node as Building
		if building == null or building.team == team or not building.is_alive():
			continue
		# Hindernisse (Panzersperren) sind kein Angriffsziel einer Welle.
		if building.data != null and building.data.dismantle_time > 0.0:
			continue
		var distance := from.distance_squared_to(building.global_position)
		if distance < best_distance:
			best_distance = distance
			best = building
	return best


## Kann der Kommandant dieser Einheit Befehle geben? (Lebt, hat KI, wird nicht vom Spieler gesteuert.)
func _is_free_to_command(unit: Unit) -> bool:
	if unit == null or not is_instance_valid(unit) or not unit.can_be_possessed() or unit.is_structure():
		return false
	if has_node("/root/ModeManager") and unit == ModeManager.possessed_unit:
		return false
	var ai := unit.ai_controller as AIController
	return ai != null and ai.is_active()


func _build(data: BuildingData) -> bool:
	var hq := map.get_headquarters(team)
	if hq == null:
		return false
	var forward := -hq.global_basis.z
	for site in CommanderPlan.candidate_sites(hq.global_position, forward):
		var problem: String = _placement_problem.call(data, team, site)
		if problem.is_empty():
			var placed: Node3D = _place_building.call(data, team,
				Transform3D(BuildingPlacer.facing_basis(team), site))
			if placed != null:
				print("[CommanderAI] %s baut %s" % [Teams.name_of(team), data.display_name])
				return true
	return false


func _send_to_supply_points(units: Array) -> void:
	for unit: Variant in assignments.keys():
		if not is_instance_valid(unit) or not (unit as Unit).is_alive():
			assignments.erase(unit)
	for point in map.get_supply_points():
		if point.owner_team == team:
			continue
		var assigned := 0
		for unit: Variant in assignments:
			if assignments[unit] == point:
				assigned += 1
		for unit: Unit in units:
			if assigned >= units_per_point:
				break
			if assignments.has(unit) or wave.has(unit) or not _is_free_to_command(unit):
				continue
			if not (unit.ai_controller as AIController).is_idle():
				continue
			assignments[unit] = point
			orders.order_move([unit], point.global_position)
			assigned += 1
