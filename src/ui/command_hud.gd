class_name CommandHud
extends Control
## HUD für die Kommandoansicht: Anzahl und Leben der ausgewählten Einheiten.
## Die Hauptszene setzt `selection`; sichtbar nur im Kommandomodus (mode_changed).

## Auswahl, deren Einheiten angezeigt werden (von der Hauptszene gesetzt).
var selection: SelectionManager

var _label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 20)
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_label)
	ModeManager.mode_changed.connect(_on_mode_changed)
	visible = ModeManager.is_command_mode()


func _process(_delta: float) -> void:
	if not visible:
		return
	_label.text = summary_text([] if selection == null else selection.get_selected())
	if selection != null:
		var line := groups_text(selection.groups)
		if not line.is_empty():
			_label.text += "\n" + line


## Zusammenfassung der Auswahl, z. B. "3 Einheiten ausgewählt · Leben 240 / 300".
static func summary_text(units: Array) -> String:
	var count := 0
	var current := 0.0
	var maximum := 0.0
	for u: Variant in units:
		if not is_instance_valid(u) or not (u is Unit):
			continue
		var unit := u as Unit
		count += 1
		current += unit.health.current_health
		maximum += unit.health.max_health
	if count == 0:
		return "Keine Einheit ausgewählt"
	var noun := "Einheit" if count == 1 else "Einheiten"
	return "%d %s ausgewählt · Leben %d / %d" % [count, noun, ceili(current), roundi(maximum)]


## Kurzübersicht der Gruppen, z. B. "[1] 4 Soldat  [2] 2 Panzer" (leer ohne Gruppen).
static func groups_text(groups: ControlGroups) -> String:
	var parts: Array[String] = []
	for i in ControlGroups.GROUP_COUNT:
		var members := groups.members(i)
		if members.is_empty():
			continue
		var counts := {}
		for unit in members:
			var label := "Einheit"
			if unit is Unit and (unit as Unit).data != null:
				label = (unit as Unit).data.display_name
			counts[label] = int(counts.get(label, 0)) + 1
		var names: Array[String] = []
		for label: String in counts:
			names.append("%d %s" % [counts[label], label])
		parts.append("[%s] %s" % [ControlGroups.key_label(i), ", ".join(names)])
	return "  ".join(parts)


func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	visible = new_mode == ModeManager.Mode.COMMAND
