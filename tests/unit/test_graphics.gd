extends GutTest
## Licht, Atmosphäre und Grafikoptionen (AP 4.2, 4.3).

const TEST_PATH := "user://test_settings.cfg"


func after_each() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_presets_grow_in_quality() -> void:
	var low := GraphicsSettings.preset_values(GraphicsSettings.Preset.LOW)
	var ultra := GraphicsSettings.preset_values(GraphicsSettings.Preset.ULTRA)
	assert_lt(int(low["shadow_size"]), int(ultra["shadow_size"]))
	assert_false(low["sdfgi"], "Niedrig ohne globale Beleuchtung")
	assert_true(ultra["sdfgi"])
	for preset in GraphicsSettings.Preset.values():
		var values := GraphicsSettings.preset_values(preset)
		for key in ["shadow_size", "shadow_cascades", "shadow_distance", "sdfgi", "ssao", "ssil", "ssr",
				"volumetric_fog", "glow", "taa", "msaa", "fxaa"]:
			assert_true(values.has(key), "%s fehlt in Voreinstellung %d" % [key, preset])
	assert_eq(GraphicsSettings.PRESET_NAMES.size(), GraphicsSettings.Preset.size())


func test_settings_round_trip_and_clamp() -> void:
	var settings := GraphicsSettings.new()
	settings.preset = GraphicsSettings.Preset.LOW
	settings.render_scale = 0.75
	assert_eq(settings.save(TEST_PATH), OK)
	var loaded := GraphicsSettings.new()
	loaded.load_from(TEST_PATH)
	assert_eq(loaded.preset, GraphicsSettings.Preset.LOW)
	assert_almost_eq(loaded.render_scale, 0.75, 0.001)
	assert_eq(GraphicsSettings.clamp_render_scale(0.1), GraphicsSettings.MIN_RENDER_SCALE)
	assert_eq(GraphicsSettings.clamp_render_scale(3.0), GraphicsSettings.MAX_RENDER_SCALE)


func test_missing_file_keeps_defaults() -> void:
	var settings := GraphicsSettings.new()
	settings.load_from("user://does_not_exist.cfg")
	assert_eq(settings.preset, GraphicsSettings.Preset.HIGH)
	assert_eq(settings.render_scale, 1.0)


func test_sun_follows_time_of_day() -> void:
	assert_almost_eq(WorldLighting.sun_elevation(12.0, 60.0), 60.0, 0.01, "Mittag am höchsten")
	assert_almost_eq(WorldLighting.sun_elevation(6.0, 60.0), 0.0, 0.01, "Aufgang am Horizont")
	assert_lt(WorldLighting.sun_elevation(22.0, 60.0), 0.0, "nachts unter dem Horizont")
	assert_lt(WorldLighting.sun_elevation(8.0, 60.0), WorldLighting.sun_elevation(11.0, 60.0))
	# Licht zeigt nach unten.
	var basis := WorldLighting.sun_basis(45.0, 0.0)
	assert_lt((-basis.z).y, -0.5, "Sonnenlicht fällt von oben")


func test_world_lighting_builds_sky_sun_and_applies_quality() -> void:
	var lighting := WorldLighting.new()
	add_child_autofree(lighting)
	assert_not_null(lighting.world_environment)
	assert_not_null(lighting.sun)
	assert_true(lighting.sun.shadow_enabled)
	assert_eq(lighting.environment.background_mode, Environment.BG_SKY)
	assert_eq(lighting.environment.tonemap_mode, Environment.TONE_MAPPER_AGX)
	var low := GraphicsSettings.new()
	low.preset = GraphicsSettings.Preset.LOW
	lighting.apply_quality(low)
	assert_false(lighting.environment.sdfgi_enabled)
	assert_false(lighting.environment.ssao_enabled)
	assert_eq(lighting.sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)


func test_main_scene_uses_world_lighting() -> void:
	var main: Node = load("res://src/main/main.tscn").instantiate()
	assert_not_null(main.get_node_or_null("WorldLighting"))
	main.free()


func test_options_menu_text() -> void:
	assert_eq(OptionsMenu.scale_text(0.75), "Auflösung 75 %")
	assert_eq(OptionsMenu.scale_text(2.0), "Auflösung 100 %")
	var menu := OptionsMenu.new()
	add_child_autofree(menu)
	menu.open()
	assert_true(menu.visible)
	menu.close()
	assert_false(menu.visible)


func test_haze_moves_back_with_camera_height() -> void:
	var ground := WorldLighting.haze_range(0.0, 70.0, 380.0)
	assert_almost_eq(ground.x, 70.0, 0.001, "am Boden gelten die Kartenwerte")
	assert_almost_eq(ground.y, 380.0, 0.001)
	var high := WorldLighting.haze_range(100.0, 70.0, 380.0)
	assert_gt(high.x, 100.0 * 1.4, "aus der Kommandoansicht bleibt das Schlachtfeld klar")
	assert_gt(high.y, high.x)


func test_grade_is_warm_in_highlights_and_neutral_without_warmth() -> void:
	var warm := WorldLighting.grade_gradient(1.0)
	var white := warm.sample(1.0)
	assert_gt(white.r, white.b, "Lichter warm")
	var neutral := WorldLighting.grade_gradient(0.0)
	assert_almost_eq(neutral.sample(1.0).b, 1.0, 0.01)
	assert_almost_eq(neutral.sample(0.5).r, neutral.sample(0.5).b, 0.01)


func test_team_model_tint_is_muted() -> void:
	for team in [Teams.Team.BLUE, Teams.Team.RED]:
		var tint := Teams.model_tint(team)
		assert_lt(tint.s, Teams.color_of(team).s, "Tarnfarbe gedeckter als die Markierungsfarbe")
	assert_gt(Teams.model_tint(Teams.Team.BLUE).b - Teams.model_tint(Teams.Team.BLUE).r,
		Teams.model_tint(Teams.Team.RED).b - Teams.model_tint(Teams.Team.RED).r, "Teams unterscheidbar")
