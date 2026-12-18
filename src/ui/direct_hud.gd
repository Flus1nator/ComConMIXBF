extends Control
## Minimales HUD für den Direktmodus: Fadenkreuz und Munition.
## Reagiert auf mode_changed (Architekturregel 5); das volle HUD folgt in AP 1.14.

var _crosshair: Label
var _ammo: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair = Label.new()
	_crosshair.text = "+"
	_crosshair.add_theme_font_size_override("font_size", 28)
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)
	_ammo = Label.new()
	_ammo.add_theme_font_size_override("font_size", 22)
	_ammo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_ammo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_ammo)
	ModeManager.mode_changed.connect(_on_mode_changed)
	visible = ModeManager.is_direct_mode()


func _process(_delta: float) -> void:
	if not visible:
		return
	_ammo.text = ammo_text(ModeManager.possessed_unit as Unit)


## Anzeigetext für die Munition einer Einheit.
static func ammo_text(unit: Unit) -> String:
	if unit == null or not is_instance_valid(unit) or unit.weapon == null or unit.weapon.state == null:
		return ""
	var state := unit.weapon.state
	if state.is_reloading():
		return "Lädt nach …"
	return "%d / %d" % [state.ammo, state.data.magazine_size]


func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	visible = new_mode == ModeManager.Mode.DIRECT
