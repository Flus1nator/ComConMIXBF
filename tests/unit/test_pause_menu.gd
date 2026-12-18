extends GutTest
## Tests für Pausen- und Ergebnismenü sowie das Hauptmenü.

const PauseMenuScript := preload("res://src/ui/pause_menu.gd")

var _menu: PauseMenu


func before_each() -> void:
	_menu = PauseMenuScript.new()
	add_child_autofree(_menu)


func after_each() -> void:
	# Sicherheitsnetz: ein angehaltener Baum würde alle weiteren Tests blockieren.
	get_tree().paused = false


func test_starts_closed() -> void:
	assert_false(_menu.is_open)
	assert_false(get_tree().paused)


func test_pause_and_resume() -> void:
	_menu.pause()
	var paused_now := get_tree().paused
	var open_now := _menu.is_open
	_menu.resume()
	assert_true(paused_now, "Baum nicht angehalten")
	assert_true(open_now, "Menü nicht offen")
	assert_false(get_tree().paused, "Baum läuft nach Weiter nicht wieder")
	assert_false(_menu.is_open)


func test_toggle_twice_returns_to_running() -> void:
	_menu.toggle()
	_menu.toggle()
	assert_false(get_tree().paused)
	assert_false(_menu.is_open)


func test_resume_restores_mouse_mode() -> void:
	# Headless kennt keinen echten Mausmodus; geprüft wird, dass der vorige Wert gemerkt
	# und beim Weiterspielen wiederhergestellt wird.
	var before := Input.mouse_mode
	_menu.pause()
	var remembered: Input.MouseMode = _menu._mouse_mode_before
	_menu.resume()
	assert_eq(remembered, before)
	assert_eq(Input.mouse_mode, before)


func test_no_pause_after_result() -> void:
	_menu.show_result("Sieg!")
	_menu.pause()
	assert_true(_menu.showing_result)
	assert_false(_menu.is_open)
	assert_false(get_tree().paused)


func test_result_closes_open_pause() -> void:
	_menu.pause()
	_menu.show_result("Niederlage")
	assert_false(get_tree().paused)
	assert_true(_menu.showing_result)


func test_menu_version_text() -> void:
	assert_string_contains(MainMenu.version_text(), "Version")
