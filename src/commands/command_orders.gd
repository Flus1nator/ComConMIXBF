class_name CommandOrders
extends Node
## Befehle aus der Kommandoansicht an die ausgewählten Einheiten.
## Rechtsklick (cmd_order) auf den Boden = Bewegungsbefehl in Formation.
## Shift (cmd_add_to_selection) hängt den Befehl an statt ihn zu ersetzen.
## Strg + Rechtsklick (cmd_force_fire) = Artillerie feuert auf die Position.

## Ein Bewegungsbefehl wurde erteilt.
signal move_ordered(units: Array, target: Vector3)

@export var selection: SelectionManager
## Abstand der Einheiten in der Formation (m).
@export var formation_spacing: float = 2.2
@export_flags_3d_physics var ground_mask: int = 1
@export var marker_color: Color = Color(0.4, 1.0, 0.4, 0.8)


func _unhandled_input(event: InputEvent) -> void:
	if has_node("/root/ModeManager") and not ModeManager.is_command_mode():
		return
	if event is InputEventMouseButton and event.is_action_pressed("cmd_order"):
		var camera := get_viewport().get_camera_3d()
		if camera == null or selection == null:
			return
		var point: Variant = ground_point(camera, (event as InputEventMouseButton).position)
		var clicked := selection.pick_object((event as InputEventMouseButton).position, camera)
		var enemy_building := clicked as Building
		if enemy_building != null and enemy_building.team != Teams.PLAYER_TEAM and enemy_building.visible \
				and not selection.get_selected().is_empty():
			order_attack_building(selection.get_selected(), enemy_building, Input.is_action_pressed("cmd_add_to_selection"))
			_spawn_marker(enemy_building.global_position)
			get_viewport().set_input_as_handled()
			return
		if point != null and Input.is_action_pressed("cmd_force_fire") \
				and order_fire_at(selection.get_selected(), point, Input.is_action_pressed("cmd_add_to_selection")) > 0:
			_spawn_marker(point, Color(1.0, 0.3, 0.2, 0.9))
			get_viewport().set_input_as_handled()
			return
		var building := selection.get_selected_building()
		if point != null and building != null:
			set_rally_point(building, point)
			_spawn_marker(point)
		elif point != null:
			order_move(selection.get_selected(), point, Input.is_action_pressed("cmd_add_to_selection"))
			_spawn_marker(point)
		get_viewport().set_input_as_handled()


## Schickt die Einheiten in Formation zum Ziel. Gibt die Zielpunkte zurück.
func order_move(units: Array, target: Vector3, queue: bool = false) -> Array[Vector3]:
	var movable: Array = units.filter(func(u): return u is Unit and is_instance_valid(u) \
		and (u as Unit).ai_controller is AIController and not (u as Unit).is_structure())
	if movable.is_empty():
		return []
	var positions: Array = movable.map(func(u): return (u as Unit).global_position)
	var targets := FormationMath.formation_targets(positions, target, formation_spacing)
	for i in movable.size():
		((movable[i] as Unit).ai_controller as AIController).move_to(targets[i], queue)
	move_ordered.emit(movable, target)
	return targets


## Befiehlt den Einheiten, ein feindliches Gebäude anzugreifen. Gibt die Anzahl der Empfänger zurück.
func order_attack_building(units: Array, building: Building, queue: bool = false) -> int:
	var count := 0
	for u: Variant in units:
		if not (u is Unit) or not is_instance_valid(u):
			continue
		var ai := (u as Unit).ai_controller as AIController
		if ai == null or (u as Unit).is_structure() or not (u as Unit).is_enemy_of_team(building.team):
			continue
		ai.attack_building(building, queue)
		count += 1
	return count


## Befiehlt allen Einheiten mit indirekter Waffe, auf `point` zu feuern. Gibt die Anzahl der Empfänger zurück.
func order_fire_at(units: Array, point: Vector3, queue: bool = false, shots: int = 0) -> int:
	var count := 0
	for u: Variant in units:
		if not (u is Unit) or not is_instance_valid(u):
			continue
		var ai := (u as Unit).ai_controller as AIController
		if ai == null or not ai.has_indirect_weapon():
			continue
		ai.fire_at(point, shots, queue)
		count += 1
	return count


## Setzt den Sammelpunkt eines Produktionsgebäudes. false = Gebäude produziert nichts.
func set_rally_point(building: Building, point: Vector3) -> bool:
	var production := building.get_production() if building != null else null
	if production == null:
		return false
	production.set_rally_point(point)
	return true


## Bodenpunkt unter einer Bildschirmposition (oder null).
func ground_point(camera: Camera3D, screen_position: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen_position)
	var to := from + camera.project_ray_normal(screen_position) * 2000.0
	var query := PhysicsRayQueryParameters3D.create(from, to, ground_mask)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return null if hit.is_empty() else hit["position"]


func _spawn_marker(point: Vector3, color: Color = Color(0, 0, 0, 0)) -> void:
	var marker := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.6
	mesh.bottom_radius = 0.6
	mesh.height = 0.05
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = marker_color if color.a <= 0.0 else color
	mesh.material = material
	marker.mesh = mesh
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(marker)
	marker.global_position = point + Vector3.UP * 0.05
	var tween := marker.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.8)
	tween.tween_callback(marker.queue_free)
