class_name OptionsMenu
extends PanelContainer
## Optionsmenü (AP 4.3): Grafik-Voreinstellung und Auflösungsskalierung. Ändert nur Einstellungen über den
## Autoload `Settings`, nie den Spielzustand. Wird von Hauptmenü und Pausemenü geöffnet.

## Das Menü wurde geschlossen.
signal closed

var _preset: OptionButton
var _scale: HSlider
var _scale_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


## Öffnet das Menü mit den aktuellen Werten.
func open() -> void:
	var graphics := _graphics()
	_preset.select(int(graphics.preset))
	_scale.value = graphics.render_scale
	_update_scale_label()
	visible = true
	_preset.grab_focus()


## Schließt das Menü.
func close() -> void:
	visible = false
	closed.emit()


## Text für die Auflösungsskalierung (z. B. „Auflösung 75 %“).
static func scale_text(value: float) -> String:
	return "Auflösung %d %%" % roundi(GraphicsSettings.clamp_render_scale(value) * 100.0)


func _graphics() -> GraphicsSettings:
	if has_node("/root/Settings"):
		return get_node("/root/Settings").get("graphics") as GraphicsSettings
	return GraphicsSettings.new()


func _apply() -> void:
	if has_node("/root/Settings"):
		get_node("/root/Settings").call("set_graphics", _preset.selected as GraphicsSettings.Preset, _scale.value)
	_update_scale_label()


func _update_scale_label() -> void:
	_scale_label.text = scale_text(_scale.value)


func _build() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var title := Label.new()
	title.text = "Optionen"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)

	var preset_row := HBoxContainer.new()
	var preset_label := Label.new()
	preset_label.text = "Grafik:"
	preset_label.custom_minimum_size = Vector2(120, 0)
	preset_row.add_child(preset_label)
	_preset = OptionButton.new()
	_preset.name = "Preset"
	for entry: String in GraphicsSettings.PRESET_NAMES:
		_preset.add_item(entry)
	_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset.item_selected.connect(func(_index: int) -> void: _apply())
	preset_row.add_child(_preset)
	column.add_child(preset_row)

	_scale_label = Label.new()
	column.add_child(_scale_label)
	_scale = HSlider.new()
	_scale.name = "RenderScale"
	_scale.min_value = GraphicsSettings.MIN_RENDER_SCALE
	_scale.max_value = GraphicsSettings.MAX_RENDER_SCALE
	_scale.step = 0.05
	_scale.custom_minimum_size = Vector2(320, 24)
	_scale.drag_ended.connect(func(_changed: bool) -> void: _apply())
	_scale.value_changed.connect(func(_value: float) -> void: _update_scale_label())
	column.add_child(_scale)

	var back := Button.new()
	back.text = "Zurück"
	back.custom_minimum_size = Vector2(240, 44)
	back.pressed.connect(close)
	column.add_child(back)
