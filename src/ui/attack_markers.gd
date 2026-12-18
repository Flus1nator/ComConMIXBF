class_name AttackMarkers
extends Node
## Markiert, was gerade angegriffen wird (nur Darstellung, liest Zustand, ändert keinen Spielzustand):
## - Roter Kreis am Boden unter jedem Feind, den eigene Einheiten gezielt angreifen sollen oder gerade beschießen.
## - Lebensbalken über der übernommenen Einheit (zusätzlich zu den ausgewählten).

## Wie oft (s) die Markierungen neu berechnet werden.
@export var refresh_interval: float = 0.15
## Team, dessen Angriffe markiert werden.
@export var team: Teams.Team = Teams.PLAYER_TEAM

var _marked: Array[Node3D] = []
var _possessed: Unit = null
var _left: float = 0.0


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = refresh_interval
	refresh()


## Berechnet die Markierungen sofort neu.
func refresh() -> void:
	var targets := collect_targets(get_tree(), team)
	for node in _marked:
		if is_instance_valid(node) and not targets.has(node):
			node.call("set_targeted", false)
	for node in targets:
		node.call("set_targeted", true)
	_marked = targets
	_update_possessed()


## Alle Ziele, die Einheiten von `attacker_team` gezielt angreifen sollen oder gerade beschießen.
static func collect_targets(tree: SceneTree, attacker_team: Teams.Team) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in tree.get_nodes_in_group("team_%d" % attacker_team):
		var unit := node as Unit
		if unit == null or not unit.is_alive():
			continue
		var ai := unit.ai_controller as AIController
		if ai == null or not ai.is_active():
			continue
		var ordered := ai.get_attack_target()
		if ordered != null and _is_live_target(ordered) and not result.has(ordered):
			result.append(ordered)
		if ai.state == AIController.State.ATTACK and is_instance_valid(ai.target) and _is_live_target(ai.target) and not result.has(ai.target):
			result.append(ai.target)
	return result


static func _is_live_target(node: Node3D) -> bool:
	if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	if node is Unit:
		return (node as Unit).is_alive()
	if node is Building:
		return (node as Building).is_alive()
	return false


func _update_possessed() -> void:
	var current: Unit = null
	if has_node("/root/ModeManager") and ModeManager.possessed_unit is Unit:
		current = ModeManager.possessed_unit as Unit
	if current == _possessed:
		return
	if is_instance_valid(_possessed) and _possessed.status_markers != null:
		_possessed.status_markers.show_health(_possessed.is_selected)
	_possessed = current
	if _possessed != null and _possessed.status_markers != null:
		_possessed.status_markers.show_health(true)
