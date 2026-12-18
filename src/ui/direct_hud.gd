extends Control
## HUD für den Direktmodus: Fadenkreuz, Leben und Munition der übernommenen Einheit.
## Reagiert auf mode_changed (Architekturregel 5). Hinweise stehen im Moduslabel.

var _crosshair: Label
var _ammo: Label
var _health: Label
var _health_bar: ProgressBar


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
	var scope := ScopeOverlay.new()
	scope.name = "ScopeOverlay"
	add_child(scope)
	_ammo = Label.new()
	_ammo.add_theme_font_size_override("font_size", 22)
	_ammo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_ammo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_ammo)
	var health_box := VBoxContainer.new()
	health_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	health_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	health_box.custom_minimum_size = Vector2(220, 0)
	add_child(health_box)
	_health = Label.new()
	_health.add_theme_font_size_override("font_size", 22)
	health_box.add_child(_health)
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(220, 14)
	_health_bar.max_value = 1.0
	health_box.add_child(_health_bar)
	ModeManager.mode_changed.connect(_on_mode_changed)
	visible = ModeManager.is_direct_mode()


func _process(_delta: float) -> void:
	if not visible:
		return
	var unit := ModeManager.possessed_unit as Unit
	_crosshair.visible = not ScopeOverlay.is_scoped(unit)
	_ammo.text = ammo_text(unit)
	_health.text = health_text(unit)
	_health_bar.value = 0.0 if unit == null or not is_instance_valid(unit) else unit.health.get_ratio()


## Anzeigetext für das Leben einer Einheit.
static func health_text(unit: Unit) -> String:
	if unit == null or not is_instance_valid(unit) or unit.health == null:
		return ""
	return "Leben %d / %d" % [ceili(unit.health.current_health), roundi(unit.health.max_health)]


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
