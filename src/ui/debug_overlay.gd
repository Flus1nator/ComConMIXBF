extends Label
## Debug-Overlay (F3): FPS, Modus und welcher Controller jede Einheit steuert.
## Ein- und ausblenden über die Input-Aktion toggle_debug.


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 14)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 4)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	offset_top = 48.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	text = build_text(Engine.get_frames_per_second(), ModeManager.mode_name(ModeManager.mode),
		get_tree().get_nodes_in_group("units"))


## Text des Overlays (statisch, damit testbar).
static func build_text(fps: float, mode_text: String, units: Array) -> String:
	var lines := PackedStringArray(["FPS: %d" % roundi(fps), "Modus: %s" % mode_text,
		"Einheiten: %d" % units.size()])
	for u: Variant in units:
		if is_instance_valid(u) and u is Unit:
			lines.append(unit_line(u as Unit))
	return "\n".join(lines)


## Eine Zeile je Einheit, z. B. "Blau_Soldier1: KI (Angriff) · 75 LP".
static func unit_line(unit: Unit) -> String:
	return "%s: %s · %d LP" % [unit.name, controller_text(unit), ceili(unit.health.current_health)]


## Wer steuert die Einheit gerade?
static func controller_text(unit: Unit) -> String:
	var ai := unit.ai_controller as AIController
	if ai != null and ai.is_active():
		var states := {AIController.State.IDLE: "untätig", AIController.State.MOVE: "bewegt sich",
			AIController.State.ATTACK: "Angriff"}
		return "KI (%s)" % states.get(ai.state, "?")
	if ModeManager.possessed_unit == unit:
		return "Spieler"
	return "keiner"
