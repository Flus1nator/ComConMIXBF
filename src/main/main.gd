extends Node3D
## Einstiegsszene: Testkarte, Kommandokamera, Startaufstellung.
## Wird in Phase 1 schrittweise erweitert (siehe docs/ROADMAP.md).

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")

## Soldaten pro Team zu Spielbeginn.
@export var soldiers_per_team: int = 6

@onready var _map: TestMap = $TestMap
@onready var _units: Node3D = $Units
@onready var selection: SelectionManager = $SelectionManager
@onready var orders: CommandOrders = $CommandOrders
@onready var _mode_label: Label = $Hud/ModeLabel
@onready var _command_hud: CommandHud = $Hud/CommandHud
@onready var _result_label: Label = $Hud/ResultLabel
@onready var pause_menu: PauseMenu = $PauseMenu

## Siegerteam, sobald die Partie entschieden ist (sonst MatchRules.NO_WINNER).
var winner: int = MatchRules.NO_WINNER

var _cycle := UnitCycle.new()


func _ready() -> void:
	print("[Main] Testkarte geladen (Godot %s)" % Engine.get_version_info().string)
	_spawn_team(Teams.Team.BLUE)
	_spawn_team(Teams.Team.RED)
	_command_hud.selection = selection
	ModeManager.possess_requested.connect(_on_possess_requested)
	ModeManager.mode_changed.connect(_on_mode_changed)
	ModeManager.switch_unit_requested.connect(_on_switch_unit_requested)
	GameEvents.unit_died.connect(_on_unit_died)
	_result_label.visible = false
	_update_mode_label(ModeManager.mode)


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
	var next := _cycle.step(current, get_team_units(Teams.PLAYER_TEAM), selection.get_selected(), direction)
	if next == null or not ModeManager.possess(next):
		return null
	return next as Unit


## Prüft die Siegbedingung (nach jedem Tod, sobald die Einheit entfernt ist).
func check_match_end() -> void:
	if winner != MatchRules.NO_WINNER:
		return
	var counts: Dictionary = {}
	for team: Teams.Team in [Teams.Team.BLUE, Teams.Team.RED]:
		var alive := 0
		for unit in get_team_units(team):
			if unit.is_alive():
				alive += 1
		counts[team] = alive
	var result := MatchRules.winner(counts)
	if result == MatchRules.NO_WINNER:
		return
	winner = result
	_result_label.text = MatchRules.result_text(result)
	_result_label.visible = true
	pause_menu.show_result("Partie beendet")
	GameEvents.match_ended.emit(result)


func _on_unit_died(_unit: Node3D) -> void:
	check_match_end.call_deferred()


func _on_switch_unit_requested(direction: int) -> void:
	switch_unit(direction)


func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	_update_mode_label(new_mode)
	if new_mode == ModeManager.Mode.COMMAND:
		_cycle.reset()


func _update_mode_label(mode: int) -> void:
	var hint := "Linksklick: auswählen · Rechtsklick: bewegen · F: Übernehmen · Doppelklick: direkt übernehmen" if mode == ModeManager.Mode.COMMAND else "Linksklick: schießen · R: nachladen · V/C: nächste/vorige Einheit · Tab: Kommandoansicht"
	_mode_label.text = "Modus: %s   (%s)" % [ModeManager.mode_name(mode), hint]
