class_name PauseMenu
extends CanvasLayer
## Pausen- und Ergebnismenü der Partie.
## Esc (`pause`) hält das Spiel an und gibt die Maus frei; „Weiter“ stellt den vorigen Zustand wieder her.
## Nach Sieg/Niederlage zeigt es das Ergebnis mit „Nochmal“ und „Hauptmenü“.

const MENU_SCENE := "res://src/main/main_menu.tscn"

## true, solange das Pausenmenü offen ist.
var is_open: bool = false
## true, sobald das Ergebnis angezeigt wird (dann ist keine Pause mehr möglich).
var showing_result: bool = false

var _panel: PanelContainer
var _title: Label
var _resume_button: Button
var _retry_button: Button
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build()
	_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle()
		get_viewport().set_input_as_handled()


## Öffnet oder schließt das Pausenmenü.
func toggle() -> void:
	if is_open:
		resume()
	else:
		pause()


## Hält das Spiel an und zeigt das Menü.
func pause() -> void:
	if is_open or showing_result:
		return
	is_open = true
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_show("Pause", true)


## Setzt das Spiel fort.
func resume() -> void:
	if not is_open:
		return
	is_open = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before
	_panel.visible = false
	var options := find_child("Options", true, false) as Control
	if options != null:
		options.visible = false


## Zeigt das Ergebnis der Partie (Spiel läuft im Hintergrund weiter).
func show_result(text: String) -> void:
	if is_open:
		resume()
	showing_result = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show(text, false)


## Lädt die Partie neu.
func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Zurück ins Hauptmenü.
func to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _show(title: String, can_resume: bool) -> void:
	_title.text = title
	_resume_button.visible = can_resume
	_retry_button.visible = not can_resume
	_panel.visible = true
	(_resume_button if can_resume else _retry_button).grab_focus()


func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 32)
	column.add_child(_title)
	_resume_button = _add_button(column, "Weiter")
	_resume_button.pressed.connect(resume)
	_retry_button = _add_button(column, "Nochmal")
	_retry_button.pressed.connect(restart)
	var options_button := _add_button(column, "Optionen")
	_add_button(column, "Hauptmenü").pressed.connect(to_main_menu)
	var options := OptionsMenu.new()
	options.name = "Options"
	center.add_child(options)
	options_button.pressed.connect(func() -> void:
		_panel.visible = false
		options.open())
	options.closed.connect(func() -> void:
		_panel.visible = true
		options_button.grab_focus())
	_add_button(column, "Beenden").pressed.connect(func() -> void: get_tree().quit())


func _add_button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240, 44)
	parent.add_child(button)
	return button
