class_name BuildingPlacer
extends Node3D
## Baumodus der Kommandoansicht: Vorschau am Mauszeiger, Linksklick baut, Rechtsklick/Esc bricht ab.
## Prüft den Platz (PlacementRules + Physikabfrage) und meldet den Bauwunsch per Signal nach oben.

## Der Spieler hat einen gültigen Platz gewählt.
signal placement_confirmed(data: BuildingData, transform: Transform3D)
## Baumodus beendet (gebaut oder abgebrochen).
signal placement_ended

## Für den Bodenpunkt unter der Maus.
@export var orders: CommandOrders

## Gebäudetyp im Baumodus (null = kein Baumodus).
var data: BuildingData
var team: Teams.Team = Teams.PLAYER_TEAM
## Liefert das Nachschubkonto für die Kostenprüfung (von der Hauptszene gesetzt).
var account: TeamEconomy
var economy_data: EconomyData = preload("res://src/data/economy/default_economy.tres")
## Prüft Bauvoraussetzungen: func(data: BuildingData) -> String ("" = erfüllt). Von der Hauptszene gesetzt.
var requirements_check: Callable
## Letzter geprüfter Platz und ob er gültig war.
var current_transform: Transform3D
var current_problem: String = ""

var _ghost: MeshInstance3D
var _ghost_material: StandardMaterial3D
var _label: Label3D


func _ready() -> void:
	_ghost = MeshInstance3D.new()
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.material_override = _ghost_material
	_ghost.visible = false
	add_child(_ghost)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 64
	_label.outline_size = 12
	_label.no_depth_test = true
	_label.visible = false
	add_child(_label)
	if has_node("/root/ModeManager"):
		ModeManager.mode_changed.connect(func(_new: int, _old: int) -> void: cancel())


func is_active() -> bool:
	return data != null


## Startet den Baumodus für `building_data`.
func start(building_data: BuildingData) -> void:
	data = building_data
	var mesh := BoxMesh.new()
	mesh.size = data.size
	_ghost.mesh = mesh
	_ghost.visible = true
	print("[BuildingPlacer] Baumodus: %s" % data.display_name)


## Bricht den Baumodus ab.
func cancel() -> void:
	if data == null:
		return
	data = null
	_ghost.visible = false
	_label.visible = false
	placement_ended.emit()


## Prüft einen Bauplatz (Mittelpunkt am Boden). Gibt den Grund zurück, warum es nicht geht ("" = ok).
func check_placement(building_data: BuildingData, center: Vector3) -> String:
	var positions := anchor_positions(get_tree(), team, building_data)
	if requirements_check.is_valid():
		var lacking: String = requirements_check.call(building_data)
		if not lacking.is_empty():
			return lacking
	var can_afford := account == null or account.can_afford(building_data.cost)
	var problem := PlacementRules.problem(center, building_data.size, positions, economy_data.build_radius,
		is_blocked(building_data, center), can_afford)
	if problem.is_empty() and PlacementRules.blocks_exit(center, building_data.size, exit_points(get_tree())):
		return "Versperrt einen Gebäudeausgang"
	return problem


## Ausgänge aller Produktionsgebäude: Tor und Platz davor (Bauregel „Ausgang frei lassen“, Spieler und KI).
static func exit_points(tree: SceneTree) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for node in tree.get_nodes_in_group("buildings"):
		var building := node as Building
		if building == null or not building.is_alive() or building.get_production() == null:
			continue
		var spawn := building.get_production().get_spawn_transform()
		points.append(spawn.origin)
		points.append(spawn.origin - spawn.basis.z * 6.0)
	return points


## Punkte, in deren Nähe (EconomyData.build_radius) `team` bauen darf: eigene Gebäude, bei
## Verteidigungsbauwerken zusätzlich gehaltene Nachschubpunkte. Für Spieler und KI gleich.
static func anchor_positions(tree: SceneTree, for_team: Teams.Team, building_data: BuildingData) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for node in tree.get_nodes_in_group("team_%d" % for_team):
		if node is Building and (node as Building).is_alive() and not (node as Building).is_queued_for_deletion():
			positions.append((node as Building).global_position)
	if building_data != null and building_data.is_defense:
		for node in tree.get_nodes_in_group("supply_points"):
			var point := node as SupplyPoint
			if point != null and point.owner_team == for_team:
				positions.append(point.global_position)
	return positions


## Steht etwas (Gebäude, Einheit, Hindernis) auf der Grundfläche? Der Boden zählt nicht.
func is_blocked(building_data: BuildingData, center: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var shape := BoxShape3D.new()
	# Etwas Abstand rundherum, damit Einheiten an Gebäuden vorbeikommen.
	shape.size = Vector3(building_data.size.x + 1.5, building_data.size.y, building_data.size.z + 1.5)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center + Vector3.UP * (building_data.size.y * 0.5 + 0.3))
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Ausrichtung neuer Gebäude: Front (-Z) zeigt Richtung Gegner.
static func facing_basis(for_team: Teams.Team) -> Basis:
	return Basis.IDENTITY if for_team == Teams.Team.BLUE else Basis(Vector3.UP, PI)


func _process(_delta: float) -> void:
	if data == null or orders == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var point: Variant = orders.ground_point(camera, get_viewport().get_mouse_position())
	if point == null:
		_ghost.visible = false
		_label.visible = false
		return
	var center := PlacementRules.snap(point as Vector3)
	current_transform = Transform3D(facing_basis(team), center)
	current_problem = check_placement(data, center)
	_ghost.visible = true
	_ghost.global_transform = Transform3D(current_transform.basis, center + Vector3.UP * data.size.y * 0.5)
	var ok := current_problem.is_empty()
	_ghost_material.albedo_color = Color(0.3, 1.0, 0.3, 0.45) if ok else Color(1.0, 0.25, 0.2, 0.45)
	_label.visible = true
	_label.text = "%s (%s)" % [data.display_name, ProductionPanel.cost_text(data.cost)] if ok else current_problem
	_label.global_position = center + Vector3.UP * (data.size.y + 2.0)


func _input(event: InputEvent) -> void:
	# Esc bricht den Baumodus ab, bevor das Pausenmenü sie bekommt.
	if data != null and event.is_action_pressed("pause"):
		cancel()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if data == null:
		return
	if event.is_action_pressed("cmd_select"):
		if current_problem.is_empty() and _ghost.visible:
			var chosen := data
			var where := current_transform
			cancel()
			placement_confirmed.emit(chosen, where)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cmd_order"):
		cancel()
		get_viewport().set_input_as_handled()
