class_name ProductionPanel
extends PanelContainer
## Kommando-UI für ein ausgewähltes Gebäude: Name, Leben, Bauknöpfe, Warteschlange, Gebäudebau.
## Die Hauptszene setzt `selection`. Sichtbar nur im Kommandomodus mit ausgewähltem Gebäude.

## Auswahl, deren Gebäude angezeigt wird (von der Hauptszene gesetzt).
var selection: SelectionManager:
	set(value):
		selection = value
		if selection != null:
			selection.building_selection_changed.connect(_on_building_selection_changed)

## Der Spieler will ein Gebäude errichten (Baumodus starten).
signal build_requested(data: BuildingData)

## Rohstoff-Konto des Spielers für die Gebäudeknöpfe (von der Hauptszene gesetzt).
var account: TeamEconomy
## Prüft Bauvoraussetzungen: func(data: BuildingData) -> String ("" = erfüllt).
var requirements_check: Callable

var _building: Building
var _title: Label
var _queue_label: Label
var _buttons: HBoxContainer
var _cancel_button: Button
var _option_buttons: Dictionary = {}
var _build_buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	add_child(column)
	_title = Label.new()
	column.add_child(_title)
	_buttons = HBoxContainer.new()
	column.add_child(_buttons)
	_queue_label = Label.new()
	column.add_child(_queue_label)
	_cancel_button = Button.new()
	_cancel_button.text = "Letzten Auftrag abbrechen"
	_cancel_button.pressed.connect(_on_cancel_pressed)
	column.add_child(_cancel_button)
	visible = false
	ModeManager.mode_changed.connect(func(_new: int, _old: int) -> void: _refresh_visibility())


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_building) or _building.is_queued_for_deletion():
		_show_building(null)
		return
	_title.text = "%s · Leben %d / %d" % [_building.get_display_name(), ceili(_building.health.current_health),
		roundi(_building.health.max_health)]
	for data: BuildingData in _build_buttons:
		var button := _build_buttons[data] as Button
		var lacking: String = requirements_check.call(data) if requirements_check.is_valid() else ""
		button.disabled = account == null or not account.can_afford(data.cost) or not lacking.is_empty()
		button.tooltip_text = lacking
	if not _building.is_complete():
		_queue_label.text = "Im Bau: %d %%" % roundi(_building.construction_ratio() * 100.0)
		_cancel_button.visible = false
		_buttons.visible = false
		return
	_buttons.visible = true
	var production := _building.get_production()
	if production == null:
		_queue_label.text = "Gebäude errichten: auswählen, dann Platz anklicken" if not _build_buttons.is_empty() \
			else "Produziert nichts"
		_cancel_button.visible = false
		return
	_queue_label.text = queue_text(production.queue)
	_cancel_button.visible = not production.queue.items.is_empty()
	for data: UnitData in _option_buttons:
		var button: Button = _option_buttons[data]
		button.disabled = production.queue.is_full() or production.account == null \
			or not production.account.can_afford_unit(data)


## Kosten für Knöpfe, z. B. "300 G · 150 M" oder "100 G".
static func cost_text(money: int, metal: int = 0) -> String:
	if metal <= 0:
		return "%d G" % money
	return "%d G · %d M" % [money, metal]


## Text der Warteschlange, z. B. "Im Bau: Soldat 40 % · danach 2 weitere".
static func queue_text(queue: ProductionQueue) -> String:
	if queue.items.is_empty():
		return "Warteschlange leer"
	var text := "Im Bau: %s %d %%" % [queue.items[0].display_name, roundi(queue.current_ratio() * 100.0)]
	var waiting := queue.items.size() - 1
	if waiting == 1:
		text += " · danach 1 weiterer"
	elif waiting > 1:
		text += " · danach %d weitere" % waiting
	return text


func _on_building_selection_changed(building: Building) -> void:
	_show_building(building)


func _show_building(building: Building) -> void:
	_building = building
	for child in _buttons.get_children():
		child.queue_free()
	_option_buttons.clear()
	_build_buttons.clear()
	if building != null and building.data != null:
		for data: BuildingData in building.data.build_options:
			var build_button := Button.new()
			build_button.text = "%s bauen (%s)" % [data.display_name, cost_text(data.cost)]
			build_button.custom_minimum_size = Vector2(160, 40)
			build_button.pressed.connect(func() -> void: build_requested.emit(data))
			_buttons.add_child(build_button)
			_build_buttons[data] = build_button
	if building != null and building.get_production() != null:
		for data: UnitData in building.get_production().options:
			var button := Button.new()
			button.text = "%s (%s)" % [data.display_name, cost_text(data.cost, data.metal_cost)]
			if data.metal_cost > 0:
				button.tooltip_text = "Metall gibt es nur durch zerstörte feindliche Fahrzeuge"
			button.custom_minimum_size = Vector2(140, 40)
			button.pressed.connect(_on_option_pressed.bind(data))
			_buttons.add_child(button)
			_option_buttons[data] = button
	_refresh_visibility()


func _refresh_visibility() -> void:
	visible = is_instance_valid(_building) and ModeManager.is_command_mode()


func _on_option_pressed(data: UnitData) -> void:
	if is_instance_valid(_building) and _building.get_production() != null:
		_building.get_production().order_unit(data)


func _on_cancel_pressed() -> void:
	if is_instance_valid(_building) and _building.get_production() != null:
		_building.get_production().cancel_last()
