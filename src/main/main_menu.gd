class_name MainMenu
extends Control
## Hauptmenü: Startszene des Spiels. „Gefecht starten“ lädt die Partie, „Beenden“ schließt das Spiel.

const BATTLE_SCENE := "res://src/main/main.tscn"
const MENU_MUSIC := &"music_menu"
const CLICK_SOUND := &"ui_click"

var _start_button: Button
var _quit_button: Button


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_start_button.grab_focus()
	var audio := Sfx.service(self)
	if audio != null:
		audio.call("play_music", MENU_MUSIC)


## Startet ein neues Gefecht.
func start_battle() -> void:
	MatchSetup.start(get_tree())


## Beschreibungstext einer Karte für das Menü (Name, Größe, Charakter).
static func map_text(info: MapInfo) -> String:
	if info == null:
		return ""
	return "%s · %d × %d m\n%s" % [info.display_name, roundi(info.bounds.size.x), roundi(info.bounds.size.y),
		info.description]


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

	var map_row := HBoxContainer.new()
	var map_label := Label.new()
	map_label.text = "Karte:"
	map_row.add_child(map_label)
	var maps := OptionButton.new()
	maps.name = "Maps"
	var infos := MapCatalog.all()
	for info in infos:
		maps.add_item(info.display_name)
		if info.id == MapCatalog.selected_id:
			maps.select(maps.item_count - 1)
	maps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(maps)
	column.add_child(map_row)
	var map_description := Label.new()
	map_description.name = "MapDescription"
	map_description.custom_minimum_size = Vector2(420, 0)
	map_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_description.text = map_text(MapCatalog.selected())
	column.add_child(map_description)
	maps.item_selected.connect(func(index: int) -> void:
		MapCatalog.selected_id = infos[index].id
		map_description.text = map_text(infos[index]))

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
	button.pressed.connect(func() -> void: Sfx.play_ui(self, CLICK_SOUND))
	parent.add_child(button)
	return button
