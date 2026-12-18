class_name Sfx
extends RefCounted
## Kurzer Zugang zum Autoload „Audio“ für Komponenten. Ohne Autoload (z. B. in Tests) passiert nichts.


## Spielt `id` an `position`, wenn der Autoload „Audio“ da ist.
static func play_3d(context: Node, id: StringName, position: Vector3, volume_offset_db: float = 0.0) -> void:
	var audio := service(context)
	if audio != null and id != &"":
		audio.call("play_3d", id, position, volume_offset_db)


## Spielt `id` ohne Position (Oberfläche, Funk).
static func play_ui(context: Node, id: StringName) -> void:
	var audio := service(context)
	if audio != null and id != &"":
		audio.call("play_ui", id)


## Der Autoload „Audio“ oder null.
static func service(context: Node) -> Node:
	if context == null or not context.is_inside_tree():
		return null
	return context.get_tree().root.get_node_or_null("Audio")
