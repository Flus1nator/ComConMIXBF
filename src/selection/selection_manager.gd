class_name SelectionManager
extends Node
## Auswahl eigener Einheiten in der Kommandoansicht.
##
## Linksklick wählt eine Einheit, Shift+Klick schaltet um, Ziehen zieht ein
## Auswahlrechteck (Shift ergänzt). Klick ins Leere hebt die Auswahl auf.
## Doppelklick wählt alle sichtbaren eigenen Einheiten desselben Typs (Shift ergänzt).
## Strg + Zahl speichert die Auswahl als Gruppe, Shift + Zahl ergänzt sie, Zahl wählt sie,
## zweimal Zahl springt mit der Kamera zur Gruppe (`group_focus_requested`).
## Nur Einheiten des Spielerteams sind auswählbar.

## Die Auswahl hat sich geändert.
signal selection_changed(units: Array)
## Ausgewähltes eigenes Gebäude hat sich geändert (null = keins).
signal building_selection_changed(building: Building)
## Gruppe zweimal schnell abgerufen: Kamera soll zu `world_position` springen.
signal group_focus_requested(world_position: Vector3)
## Eine Gruppe wurde gespeichert oder ergänzt.
signal groups_changed

## Physik-Ebenen, die ein Klick trifft.
@export_flags_3d_physics var click_mask: int = 1
@export var box_color: Color = Color(0.4, 0.8, 1.0, 0.18)
@export var box_border_color: Color = Color(0.4, 0.8, 1.0, 0.9)

var _selected: Array = []
## Ausgewähltes eigenes Gebäude (schließt Einheitenauswahl aus).
var selected_building: Building
var _press_position: Vector2
var _pressing := false
var _box: Panel
## Einheitengruppen (Strg + Zahl).
var groups := ControlGroups.new()


func _ready() -> void:
	_create_box()
	if has_node("/root/ModeManager"):
		ModeManager.mode_changed.connect(_on_mode_changed)


func _unhandled_input(event: InputEvent) -> void:
	if has_node("/root/ModeManager") and not ModeManager.is_command_mode():
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var index := _group_index_of(event)
		if index >= 0:
			_handle_group_key(index)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.is_action("cmd_select"):
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.double_click:
			_pressing = false
			_select_same_type_at(mouse.position)
		elif mouse.pressed:
			_pressing = true
			_press_position = mouse.position
		elif _pressing:
			_pressing = false
			_box.visible = false
			_finish_selection(_press_position, mouse.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pressing:
		var motion := event as InputEventMouseMotion
		if SelectionMath.is_drag(_press_position, motion.position):
			var rect := SelectionMath.rect_from_points(_press_position, motion.position)
			_box.position = rect.position
			_box.size = rect.size
			_box.visible = true


## Aktuell ausgewählte (lebende) Einheiten.
func get_selected() -> Array:
	return _selected.filter(func(u): return is_instance_valid(u) and not u.is_queued_for_deletion())


func has_selection() -> bool:
	return not get_selected().is_empty()


## Setzt die Auswahl (nur eigene Einheiten werden übernommen).
func select_units(units: Array, additive: bool = false, toggle: bool = false) -> void:
	var own := units.filter(_is_selectable)
	if not own.is_empty():
		select_building(null)
	_set_selection(SelectionMath.combine(get_selected(), own, additive, toggle))


func clear_selection() -> void:
	_set_selection([])
	select_building(null)


## Wählt ein eigenes Gebäude aus (null = Gebäudeauswahl aufheben). Hebt die Einheitenauswahl auf.
func select_building(building: Building) -> void:
	if building != null and (building.team != Teams.PLAYER_TEAM or not building.is_alive()):
		return
	if building == selected_building:
		return
	if is_instance_valid(selected_building):
		selected_building.set_selected(false)
		if selected_building.tree_exiting.is_connected(_on_building_removed):
			selected_building.tree_exiting.disconnect(_on_building_removed)
	selected_building = building
	if building != null:
		if not _selected.is_empty():
			_set_selection([])
		building.set_selected(true)
		building.tree_exiting.connect(_on_building_removed)
	building_selection_changed.emit(building)


## Ausgewähltes Gebäude, falls es noch steht.
func get_selected_building() -> Building:
	if is_instance_valid(selected_building) and not selected_building.is_queued_for_deletion():
		return selected_building
	return null


## Wählt alle eigenen Einheiten, deren Bildschirmposition im Rechteck liegt.
func box_select(rect: Rect2, camera: Camera3D, additive: bool) -> void:
	var candidates := get_tree().get_nodes_in_group("units").filter(_is_selectable)
	var project := func(unit: Unit) -> Variant:
		var pos := unit.global_position + Vector3.UP * 0.9
		if camera.is_position_behind(pos):
			return null
		return camera.unproject_position(pos)
	select_units(SelectionMath.units_in_rect(candidates, rect, project), additive)


## Einheit unter einer Bildschirmposition (oder null).
func pick_unit(screen_position: Vector2, camera: Camera3D) -> Unit:
	return pick_object(screen_position, camera) as Unit


## Objekt (Einheit, Gebäude, Gelände) unter einer Bildschirmposition (oder null).
func pick_object(screen_position: Vector2, camera: Camera3D) -> Object:
	var from := camera.project_ray_origin(screen_position)
	var to := from + camera.project_ray_normal(screen_position) * 2000.0
	var query := PhysicsRayQueryParameters3D.create(from, to, click_mask)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	return hit["collider"]


## Wählt alle eigenen Einheiten vom Typ `reference`, die gerade auf dem Bildschirm sind.
func select_same_type(reference: Unit, camera: Camera3D, additive: bool = false) -> void:
	if reference == null or not _is_selectable(reference):
		return
	var screen := get_viewport().get_visible_rect()
	var candidates := get_tree().get_nodes_in_group("units").filter(_is_selectable)
	var project := func(unit: Unit) -> Variant:
		var pos := unit.global_position + Vector3.UP * 0.9
		if camera.is_position_behind(pos):
			return null
		return camera.unproject_position(pos)
	var visible_units := SelectionMath.units_in_rect(candidates, screen, project)
	var same := SelectionMath.same_type(visible_units, reference)
	if not same.has(reference):
		same.append(reference)
	select_units(same, additive)


## Speichert die aktuelle Auswahl als Gruppe `index` (ersetzt sie).
func assign_group(index: int) -> void:
	groups.assign(index, get_selected())
	groups_changed.emit()


## Wählt die Gruppe `index`. Gibt die Mitglieder zurück.
func recall_group(index: int) -> Array:
	var members := groups.members(index)
	if not members.is_empty():
		select_units(members)
	return members


## Doppelklick auf eine eigene Einheit: alle sichtbaren Einheiten desselben Typs auswählen.
func _select_same_type_at(screen_position: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var unit := pick_unit(screen_position, camera)
	if unit != null and _is_selectable(unit):
		select_same_type(unit, camera, Input.is_action_pressed("cmd_add_to_selection"))


func _group_index_of(event: InputEvent) -> int:
	for i in ControlGroups.GROUP_COUNT:
		if event.is_action_pressed("group_%d" % (i + 1)):
			return i
	return -1


func _handle_group_key(index: int) -> void:
	if Input.is_action_pressed("cmd_group_assign"):
		assign_group(index)
	elif Input.is_action_pressed("cmd_add_to_selection"):
		groups.add(index, get_selected())
		groups_changed.emit()
	else:
		var members := recall_group(index)
		var now := Time.get_ticks_msec() / 1000.0
		if groups.register_recall(index, now) and not members.is_empty():
			var positions: Array = members.map(func(u): return (u as Unit).global_position)
			group_focus_requested.emit(FormationMath.centroid(positions))


func _finish_selection(start: Vector2, end: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var additive := Input.is_action_pressed("cmd_add_to_selection")
	if SelectionMath.is_drag(start, end):
		box_select(SelectionMath.rect_from_points(start, end), camera, additive)
		return
	var picked := pick_object(end, camera)
	var unit := picked as Unit
	var building := picked as Building
	if unit != null and _is_selectable(unit):
		select_units([unit], additive, true)
	elif building != null and building.team == Teams.PLAYER_TEAM and not additive:
		select_building(building)
	elif not additive:
		clear_selection()


func _is_selectable(unit: Variant) -> bool:
	return unit is Unit and is_instance_valid(unit) and (unit as Unit).team == Teams.PLAYER_TEAM \
		and (unit as Unit).is_alive()


func _set_selection(units: Array) -> void:
	for unit in get_selected():
		if not units.has(unit):
			(unit as Unit).set_selected(false)
			if unit.tree_exiting.is_connected(_on_unit_removed.bind(unit)):
				unit.tree_exiting.disconnect(_on_unit_removed.bind(unit))
	for unit in units:
		(unit as Unit).set_selected(true)
		if not unit.tree_exiting.is_connected(_on_unit_removed.bind(unit)):
			unit.tree_exiting.connect(_on_unit_removed.bind(unit))
	_selected = units
	selection_changed.emit(get_selected())


func _on_unit_removed(unit: Unit) -> void:
	_selected.erase(unit)
	selection_changed.emit(get_selected())


func _on_building_removed() -> void:
	selected_building = null
	building_selection_changed.emit(null)


func _on_mode_changed(_new_mode: int, _old_mode: int) -> void:
	_pressing = false
	_box.visible = false


func _create_box() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_box = Panel.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = box_color
	style.border_color = box_border_color
	style.set_border_width_all(1)
	_box.add_theme_stylebox_override("panel", style)
	_box.visible = false
	layer.add_child(_box)
