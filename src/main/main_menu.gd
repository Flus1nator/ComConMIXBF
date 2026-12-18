class_name MainMenu
extends Control
## Hauptmenü: Startszene des Spiels. „Gefecht starten“ lädt die Partie, „Beenden“ schließt das Spiel.

const BATTLE_SCENE := "res://src/main/main.tscn"

var _start_button: Button
var _quit_button: Button


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_start_button.grab_focus()


## Startet ein neues Gefecht.
func start_battle() -> void:
	get_tree().change_scene_to_file(BATTLE_SCENE)


## Versionstext für die Anzeige unten links.
static func version_text() -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	return "Version %s" % version if not version.is_empty() else ""


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.12, 0.15, 0.13)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)

	var title := Label.new()
	title.text = "ComConMIXBF"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Kommandiere deine Truppen – oder übernimm sie selbst."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)

	var difficulty_row := HBoxContainer.new()
	var difficulty_label := Label.new()
	difficulty_label.text = "Gegner:"
	difficulty_row.add_child(difficulty_label)
	var difficulty := OptionButton.new()
	difficulty.name = "Difficulty"
	for entry: String in MatchSettings.DIFFICULTY_NAMES:
		difficulty.add_item(entry)
	difficulty.select(MatchSettings.difficulty)
	difficulty.item_selected.connect(func(index: int) -> void:
		MatchSettings.difficulty = index as MatchSettings.Difficulty)
	difficulty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	difficulty_row.add_child(difficulty)
	column.add_child(difficulty_row)

	_start_button = _add_button(column, "Gefecht starten")
	_start_button.pressed.connect(start_battle)
	var options_button := _add_button(column, "Optionen")
	var options := OptionsMenu.new()
	options.name = "Options"
	center.add_child(options)
	options_button.pressed.connect(func() -> void:
		column.visible = false
		options.open())
	options.closed.connect(func() -> void:
		column.visible = true
		options_button.grab_focus())
	_quit_button = _add_button(column, "Beenden")
	_quit_button.pressed.connect(func() -> void: get_tree().quit())

	var version := Label.new()
	version.text = version_text()
	version.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	version.position = Vector2(16, -36)
	add_child(version)

	var banner := PanelContainer.new()
	banner.set_script(load("res://src/ui/update_banner.gd"))
	add_child(banner)


func _add_button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280, 48)
	parent.add_child(button)
	return button
