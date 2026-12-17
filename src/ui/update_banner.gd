extends PanelContainer
## Hinweis oben rechts, wenn eine neue Version verfügbar ist.
## Zeigt Fortschritt und Fehler; „Später“ blendet den Hinweis aus.

var _label: Label
var _update_button: Button
var _later_button: Button
var _page_button: Button


func _ready() -> void:
	_build()
	visible = false
	if not has_node("/root/UpdateService"):
		return
	UpdateService.update_available.connect(_on_update_available)
	UpdateService.download_progress.connect(_on_progress)
	UpdateService.update_failed.connect(_on_failed)
	UpdateService.update_ready.connect(_on_ready_to_restart)
	if not UpdateService.latest.is_empty():
		_on_update_available(UpdateService.latest)


func _on_update_available(info: Dictionary) -> void:
	_label.text = "Neue Version %s verfügbar (du hast %s)" % [info["version"], UpdateService.current_version]
	_update_button.disabled = false
	_update_button.visible = true
	_page_button.visible = false
	visible = true


func _on_progress(ratio: float) -> void:
	_update_button.disabled = true
	_label.text = "Lade Update …" if ratio < 0.0 else "Lade Update … %d %%" % int(ratio * 100.0)


func _on_failed(message: String) -> void:
	_label.text = "Update fehlgeschlagen: %s" % message
	_update_button.disabled = false
	_page_button.visible = true
	visible = true


func _on_ready_to_restart() -> void:
	_label.text = "Update wird installiert, das Spiel startet gleich neu …"


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_label = Label.new()
	row.add_child(_label)
	_update_button = Button.new()
	_update_button.text = "Jetzt aktualisieren"
	_update_button.pressed.connect(func() -> void: UpdateService.download_and_install())
	row.add_child(_update_button)
	_page_button = Button.new()
	_page_button.text = "Release-Seite öffnen"
	_page_button.visible = false
	_page_button.pressed.connect(func() -> void: UpdateService.open_release_page())
	row.add_child(_page_button)
	_later_button = Button.new()
	_later_button.text = "Später"
	_later_button.pressed.connect(func() -> void: visible = false)
	row.add_child(_later_button)
