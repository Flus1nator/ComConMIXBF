class_name CommanderAI
extends Node
## KI-Kommandant eines Teams (Wirtschaft): baut nach CommanderPlan, hält die Produktion am Laufen
## und schickt freie Einheiten zu Nachschubpunkten, die dem Team nicht gehören.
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

const BarracksData := preload("res://src/data/buildings/barracks.tres")
const FactoryData := preload("res://src/data/buildings/factory.tres")

## Von der Partie gesetzt (siehe setup).
var account: TeamEconomy
var map: TestMap
var orders: CommandOrders
var _place_building: Callable
var _placement_problem: Callable
var _get_buildings: Callable
var _get_units: Callable

## Einheit → Nachschubpunkt, zu dem sie geschickt wurde.
var assignments: Dictionary = {}
var _left := 0.0


## Verbindet den Kommandanten mit der Partie.
func setup(team_account: TeamEconomy, test_map: TestMap, command_orders: CommandOrders, place_building: Callable,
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
	_left -= delta
	if _left <= 0.0:
		_left = think_interval
		think()


## Eine Entscheidungsrunde: bauen, produzieren, Nachschubpunkte besetzen.
func think() -> void:
	var buildings: Array = _get_buildings.call(team)
	var units: Array = _get_units.call(team)
	var producers: Array[ProductionComponent] = []
	var state := {"supply": account.supply, "army": units.size(), "barracks": 0, "barracks_complete": 0,
		"factories": 0, "producers": []}
	for building: Building in buildings:
		if building.data == BarracksData:
			state["barracks"] += 1
			if building.is_complete():
				state["barracks_complete"] += 1
		elif building.data == FactoryData:
			state["factories"] += 1
		var production := building.get_production()
		if production != null and not production.options.is_empty():
			producers.append(production)
			state["producers"].append({"unit": production.options[0], "queue": production.queue.items.size(),
				"ready": production.is_ready()})
	for action in CommanderPlan.decide(state, {"barracks": BarracksData, "factory": FactoryData}):
		if action["type"] == "build":
			_build(action["building"])
		elif action["type"] == "train":
			producers[int(action["producer"])].order_unit(action["unit"])
	_send_to_supply_points(units)


func _build(data: BuildingData) -> bool:
	var hq := map.get_headquarters(team)
	if hq == null:
		return false
	var forward := -hq.global_basis.z
	for site in CommanderPlan.candidate_sites(hq.global_position, forward):
		var problem: String = _placement_problem.call(data, team, site)
		if problem.is_empty():
			var building: Building = _place_building.call(data, team,
				Transform3D(BuildingPlacer.facing_basis(team), site))
			if building != null:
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
			if assignments.has(unit) or not unit.can_be_possessed() or unit == ModeManager.possessed_unit:
				continue
			var ai := unit.ai_controller as AIController
			if ai == null or not ai.is_active() or not ai.is_idle():
				continue
			assignments[unit] = point
			orders.order_move([unit], point.global_position)
			assigned += 1
