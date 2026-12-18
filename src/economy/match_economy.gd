class_name MatchEconomy
extends Node
## Wirtschaft der Partie: ein TeamEconomy je Team, Einkommen aus Nachschubpunkten.

@export var data: EconomyData = preload("res://src/data/economy/default_economy.tres")

var _teams: Dictionary = {}


func _ready() -> void:
	for team: Teams.Team in [Teams.Team.BLUE, Teams.Team.RED]:
		_teams[team] = TeamEconomy.new(data)


func _physics_process(delta: float) -> void:
	for team: Teams.Team in _teams:
		(_teams[team] as TeamEconomy).tick(delta, points_held(team))


## Nachschub-Konto eines Teams.
func get_team(team: Teams.Team) -> TeamEconomy:
	return _teams.get(team)


## Anzahl der Nachschubpunkte, die `team` gerade hält.
func points_held(team: Teams.Team) -> int:
	var count := 0
	if not is_inside_tree():
		return 0
	for node in get_tree().get_nodes_in_group("supply_points"):
		var point := node as SupplyPoint
		if point != null and point.owner_team == team:
			count += 1
	return count


## Einkommen pro Sekunde eines Teams im Moment.
func income_of(team: Teams.Team) -> float:
	return get_team(team).income_per_second(points_held(team))
