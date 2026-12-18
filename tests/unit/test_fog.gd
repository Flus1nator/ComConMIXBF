extends GutTest
## Tests für Sichtraster und Nebel des Krieges (AP 2.8).

const MainScene := preload("res://src/main/main.tscn")


func test_grid_reveal_and_explore() -> void:
	var grid := VisionGrid.new(100.0, 4.0)
	assert_eq(grid.cells_per_side, 50)
	assert_false(grid.is_visible(Vector3.ZERO))
	grid.reveal_circle(Vector3.ZERO, 10.0)
	assert_true(grid.is_visible(Vector3(5, 0, 5)))
	assert_false(grid.is_visible(Vector3(20, 0, 0)))
	grid.clear_visible()
	assert_false(grid.is_visible(Vector3(5, 0, 5)), "Sicht wird zurückgesetzt")
	assert_true(grid.is_explored(Vector3(5, 0, 5)), "Erkundung bleibt")
	assert_eq(grid.state_at(grid.cell_of(Vector3(5, 0, 5))), 1)


func test_grid_clamps_positions_outside_map() -> void:
	var grid := VisionGrid.new(100.0, 4.0)
	assert_eq(grid.cell_of(Vector3(500, 0, -500)), Vector2i(49, 0))
	grid.reveal_circle(Vector3(99, 0, 99), 6.0)
	assert_true(grid.is_visible(Vector3(98, 0, 98)))


func test_enemies_hidden_in_command_view_but_seen_in_direct_mode() -> void:
	ModeManager.transition_duration = 0.0
	var main: Node3D = MainScene.instantiate()
	add_child(main)
	await wait_frames(2)
	var fog: FogOfWar = main.get_node("FogOfWar")
	fog.refresh()
	var red: Unit = main.get_team_units(Teams.Team.RED)[0]
	var blue: Unit = main.get_team_units(Teams.Team.BLUE)[0]
	var red_hq: Building = main.get_node("TestMap").get_headquarters(Teams.Team.RED)
	assert_true(ModeManager.is_command_mode())
	assert_false(red.visible, "Roter Soldat weit weg ist im Nebel")
	assert_false(red_hq.visible, "Rote Basis ist unerkundet")
	assert_true(blue.visible)
	# Ein blauer Soldat läuft hin: jetzt sichtbar.
	blue.global_position = red.global_position + Vector3(0, 0, 20)
	fog.refresh()
	assert_true(red.visible, "In Sichtweite sichtbar")
	assert_true(red_hq.visible, "Basis erkundet")
	# Im Direktmodus kein Nebel.
	blue.global_position = Vector3(0, 0, 80)
	fog.refresh()
	assert_false(red.visible)
	ModeManager.possess(blue)
	assert_true(red.visible, "Direktmodus zeigt alles")
	ModeManager.release()
	ModeManager.transition_duration = 0.45
	main.free()
