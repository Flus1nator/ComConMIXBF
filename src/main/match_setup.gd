class_name MatchSetup
extends RefCounted
## Startet eine Partie auf der gewählten Karte (AP 4.15). Die Partie-Szene (main.tscn) enthält die Testkarte als
## Knoten „Map“; vor dem Einhängen wird sie gegen die gewählte Karte getauscht. So bleibt main.tscn für Tests
## und Demo unverändert nutzbar.

const BATTLE_SCENE := preload("res://src/main/main.tscn")


## Erzeugt die Partie-Szene mit der Karte `info` (noch nicht im Baum).
static func create_battle(info: MapInfo) -> Node:
	var battle := BATTLE_SCENE.instantiate()
	if info != null:
		replace_map(battle, info)
	return battle


## Tauscht den Kartenknoten „Map“ gegen die Szene aus `info`, falls sie sich unterscheidet.
static func replace_map(battle: Node, info: MapInfo) -> void:
	var old := battle.get_node_or_null("Map")
	if old == null or info.scene_path.is_empty() or old.scene_file_path == info.scene_path:
		if old is GameMap and (old as GameMap).info == null:
			(old as GameMap).info = info
		return
	var scene := load(info.scene_path) as PackedScene
	if scene == null:
		push_warning("Karte %s nicht ladbar" % info.scene_path)
		return
	var map := scene.instantiate()
	map.name = "Map"
	if map is GameMap and (map as GameMap).info == null:
		(map as GameMap).info = info
	var index := old.get_index()
	battle.remove_child(old)
	old.free()
	battle.add_child(map)
	battle.move_child(map, index)


## Wechselt zur Partie auf der gewählten Karte.
static func start(tree: SceneTree) -> void:
	tree.paused = false
	var battle := create_battle(MapCatalog.selected())
	var old := tree.current_scene
	tree.root.add_child(battle)
	tree.current_scene = battle
	if old != null:
		old.queue_free()
