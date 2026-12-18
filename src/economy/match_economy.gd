class_name MatchEconomy
extends Node
## Wirtschaft der Partie: ein TeamEconomy je Team, Geldeinkommen aus Nachschubpunkten,
## Metall aus der Bergung zerstörter feindlicher Fahrzeuge.

## `team` hat `amount` Metall aus einem zerstörten feindlichen Fahrzeug geborgen.
signal metal_salvaged(team: Teams.Team, amount: int)

@export var data: EconomyData = preload("res://src/data/economy/default_economy.tres")

var _teams: Dictionary = {}


func _ready() -> void:
	for team: Teams.Team in [Teams.Team.BLUE, Teams.Team.RED]:
		_teams[team] = TeamEconomy.new(data)
	if has_node("/root/GameEvents"):
		GameEvents.unit_died.connect(on_unit_destroyed)


func _physics_process(delta: float) -> void:
	for team: Teams.Team in _teams:
		(_teams[team] as TeamEconomy).tick(delta, points_held(team))


## Rohstoff-Konto eines Teams.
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


## Geldeinkommen pro Sekunde eines Teams im Moment.
func income_of(team: Teams.Team) -> float:
	return get_team(team).income_per_second(points_held(team))


## Bergung: Ein zerstörtes Fahrzeug bringt jedem feindlichen Team Metall (TeamEconomy.salvage_for).
func on_unit_destroyed(node: Node3D) -> void:
	var unit := node as Unit
	if unit == null or unit.data == null:
		return
	var amount := TeamEconomy.salvage_for(unit.data, data.salvage_share)
	if amount <= 0:
		return
	for team: Teams.Team in _teams:
		if not Teams.are_enemies(team, unit.team):
			continue
		var gained := (_teams[team] as TeamEconomy).add_metal(amount)
		if gained > 0:
			print("[Economy] %s birgt %d Metall aus %s" % [Teams.name_of(team), gained, unit.data.display_name])
			metal_salvaged.emit(team, gained)
