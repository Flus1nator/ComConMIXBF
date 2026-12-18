extends GutTest
## Tests für Waffeneffekte, Audio-Grundlage, Fahrzeug- und Umgebungsgeräusche (Phase 4, Block R).

const UnitScene := preload("res://src/units/unit.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")
const MainScene := preload("res://src/main/main.tscn")
const TEST_SETTINGS := "user://test_audio_settings.cfg"


func after_each() -> void:
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


# --- AP 4.11 Waffeneffekte ---

func test_surface_of_hit_objects() -> void:
	var tank: Unit = TankScene.instantiate()
	add_child_autofree(tank)
	assert_eq(WeaponEffects.surface_of(tank), WeaponEffects.Surface.METAL)
	var soldier: Unit = UnitScene.instantiate()
	soldier.data = UnitData.new()
	add_child_autofree(soldier)
	assert_eq(WeaponEffects.surface_of(soldier), WeaponEffects.Surface.GROUND)
	assert_eq(WeaponEffects.surface_of(null), WeaponEffects.Surface.GROUND)
	assert_eq(WeaponEffects.surface_of(Building.new()), WeaponEffects.Surface.CONCRETE)


func test_shake_strength_falls_off_with_distance() -> void:
	assert_eq(WeaponEffects.shake_strength(100.0, 2.0), 0.0)
	var near := WeaponEffects.shake_strength(2.0, 4.0)
	var far := WeaponEffects.shake_strength(30.0, 4.0)
	assert_gt(near, far)
	assert_gt(far, 0.0)
	assert_lte(near, 1.0)
	assert_gt(WeaponEffects.shake_strength(5.0, 5.0), WeaponEffects.shake_strength(5.0, 1.0), "größere Explosion wackelt mehr")


func test_impact_and_explosion_spawn_self_cleaning_effects() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	for surface in [WeaponEffects.Surface.GROUND, WeaponEffects.Surface.METAL, WeaponEffects.Surface.CONCRETE]:
		var particles := WeaponEffects.spawn_impact(holder, Vector3(1, 0, 1), Vector3.UP, surface)
		assert_not_null(particles)
		assert_true(particles.emitting)
		assert_true(particles.one_shot)
	WeaponEffects.spawn_explosion_extras(holder, Vector3.ZERO, 3.0)
	var decals := holder.get_children().filter(func(c: Node) -> bool: return c is Decal)
	assert_eq(decals.size(), 1)
	assert_eq(WeaponEffects.spawn_impact(null, Vector3.ZERO, Vector3.UP, WeaponEffects.Surface.GROUND), null)


func test_explosion_sound_depends_on_radius() -> void:
	assert_eq(WeaponComponent.explosion_sound(1.0), &"explosion_small")
	assert_eq(WeaponComponent.explosion_sound(4.0), &"explosion_large")


func test_explosion_emits_game_event() -> void:
	watch_signals(GameEvents)
	var weapon := WeaponComponent.new()
	var data := WeaponData.new()
	data.splash_radius = 6.0
	data.splash_damage = 50.0
	weapon.data = data
	add_child_autofree(weapon)
	weapon._spawn_explosion(Vector3(3, 0, 3))
	assert_signal_emitted(GameEvents, "explosion_happened")


func test_camera_shake_offsets_camera_and_settles() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var shake := CameraShake.new()
	add_child_autofree(shake)
	shake.add_trauma(1.0)
	shake._process(0.05)
	assert_true(camera.h_offset != 0.0 or camera.v_offset != 0.0)
	for i in 40:
		shake._process(0.05)
	assert_eq(shake.trauma, 0.0)
	assert_eq(camera.h_offset, 0.0)
	assert_eq(camera.v_offset, 0.0)


func test_all_weapons_have_a_fire_sound_in_the_library() -> void:
	var library := load(AudioService_LIBRARY()) as SoundLibrary
	for file in DirAccess.get_files_at("res://src/data/weapons/"):
		if not file.ends_with(".tres"):
			continue
		var weapon := load("res://src/data/weapons/" + file) as WeaponData
		assert_ne(weapon.fire_sound, &"", file)
		assert_not_null(library.find(weapon.fire_sound), "%s: %s fehlt in der SoundLibrary" % [file, weapon.fire_sound])


# --- AP 4.12 Audio-Grundlage ---

func AudioService_LIBRARY() -> String:
	return "res://src/data/audio/sound_library.tres"


func test_bus_layout_has_all_buses() -> void:
	for bus in AudioSettings.BUSES:
		assert_gte(AudioServer.get_bus_index(bus), 0, "Bus %s fehlt" % bus)


func test_volume_conversion() -> void:
	assert_eq(AudioSettings.linear_to_bus_db(0.0), -80.0)
	assert_almost_eq(AudioSettings.linear_to_bus_db(1.0), 0.0, 0.001)
	assert_almost_eq(AudioSettings.linear_to_bus_db(0.5), -6.02, 0.05)
	assert_almost_eq(AudioSettings.linear_to_bus_db(3.0), 0.0, 0.001)


func test_audio_settings_round_trip_and_clamp() -> void:
	var settings := AudioSettings.new()
	settings.set_volume(&"Music", 0.25)
	settings.set_volume(&"SFX", 7.0)
	settings.set_volume(&"Unknown", 0.1)
	assert_eq(settings.get_volume(&"SFX"), 1.0)
	assert_false(settings.volumes.has(&"Unknown"))
	assert_eq(settings.save(TEST_SETTINGS), OK)
	var loaded := AudioSettings.new()
	loaded.load_from(TEST_SETTINGS)
	assert_almost_eq(loaded.get_volume(&"Music"), 0.25, 0.001)
	assert_almost_eq(loaded.get_volume(&"Ambience"), AudioSettings.DEFAULTS[&"Ambience"], 0.001)


func test_audio_and_graphics_share_settings_file() -> void:
	var graphics := GraphicsSettings.new()
	graphics.preset = GraphicsSettings.Preset.LOW
	graphics.save(TEST_SETTINGS)
	var audio := AudioSettings.new()
	audio.set_volume(&"Voice", 0.3)
	audio.save(TEST_SETTINGS)
	var reloaded := GraphicsSettings.new()
	reloaded.load_from(TEST_SETTINGS)
	assert_eq(reloaded.preset, GraphicsSettings.Preset.LOW, "Audio-Speichern behält die Grafikwerte")


func test_audio_apply_sets_bus_volume() -> void:
	var settings := AudioSettings.new()
	var index := AudioServer.get_bus_index(&"Ambience")
	var before := AudioServer.get_bus_volume_db(index)
	settings.set_volume(&"Ambience", 0.5)
	settings.apply()
	assert_almost_eq(AudioServer.get_bus_volume_db(index), linear_to_db(0.5), 0.05)
	AudioServer.set_bus_volume_db(index, before)


func test_options_menu_has_volume_sliders() -> void:
	var menu := OptionsMenu.new()
	add_child_autofree(menu)
	for bus in AudioSettings.BUSES:
		assert_not_null(menu.get_volume_slider(bus), String(bus))


func test_library_entries_are_unique_and_complete() -> void:
	var library := load(AudioService_LIBRARY()) as SoundLibrary
	assert_not_null(library)
	var ids: Array[StringName] = []
	for entry in library.entries:
		assert_false(entry.id in ids, "doppelte ID %s" % entry.id)
		ids.append(entry.id)
		assert_gt(entry.paths.size(), 0, String(entry.id))
		assert_true(entry.bus in AudioSettings.BUSES, String(entry.id))
	for required in [&"explosion_small", &"explosion_large", &"bullet_impact", &"bullet_impact_metal", &"footstep",
			&"engine_tank", &"rotor_heli", &"engine_jet", &"ui_click", &"radio_squelch", &"ambience_field",
			&"music_menu", &"music_match", &"music_victory", &"music_defeat"]:
		assert_true(required in ids, "%s fehlt" % required)


func test_library_files_exist_and_are_credited() -> void:
	var library := load(AudioService_LIBRARY()) as SoundLibrary
	var credits := FileAccess.get_file_as_string("res://assets/CREDITS.md")
	for entry in library.entries:
		for path in entry.paths:
			assert_true(ResourceLoader.exists(path), "%s: %s fehlt" % [entry.id, path])
			assert_true(credits.contains(path.trim_prefix("res://assets/")), "%s ohne Lizenzzeile" % path)


func test_audio_service_plays_and_limits_voices() -> void:
	var audio := get_tree().root.get_node_or_null("Audio")
	assert_not_null(audio, "Autoload Audio")
	assert_true(audio.has_sound(&"rifle_shot"))
	var entry: SoundEntry = audio.library.find(&"rifle_shot")
	var already: int = audio.active_voices(&"rifle_shot")
	var players: Array = []
	for i in entry.max_voices + 3:
		var player: Variant = audio.play_3d(&"rifle_shot", Vector3.ZERO)
		if player != null:
			players.append(player)
	assert_eq(players.size(), entry.max_voices - already, "frühere Tests können noch Schüsse abspielen")
	assert_eq(audio.active_voices(&"rifle_shot"), entry.max_voices)
	assert_eq(audio.play_3d(&"does_not_exist", Vector3.ZERO), null)
	for player in players:
		(player as Node).queue_free()


func test_pitch_variance_stays_in_range() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 50:
		assert_between(AudioService_pitch(rng), 0.9, 1.1)


func AudioService_pitch(rng: RandomNumberGenerator) -> float:
	return get_tree().root.get_node("Audio").pick_pitch(rng, 0.1)


# --- AP 4.13 Fahrzeug- und Schrittgeräusche ---

func test_engine_pitch_and_volume_rise_with_speed() -> void:
	assert_almost_eq(EngineSound.pitch_for(0.0, 10.0), EngineSound.IDLE_PITCH, 0.001)
	assert_almost_eq(EngineSound.pitch_for(10.0, 10.0), EngineSound.MAX_PITCH, 0.001)
	assert_almost_eq(EngineSound.pitch_for(50.0, 10.0), EngineSound.MAX_PITCH, 0.001)
	assert_lt(EngineSound.volume_for(0.0, 10.0), EngineSound.volume_for(8.0, 10.0))


func test_vehicles_get_engine_sound_soldiers_get_footsteps() -> void:
	var tank: Unit = TankScene.instantiate()
	add_child_autofree(tank)
	assert_not_null(tank.get_node_or_null("EngineSound"))
	assert_null(tank.get_node_or_null("Footsteps"))
	var soldier: Unit = UnitScene.instantiate()
	soldier.data = UnitData.new()
	add_child_autofree(soldier)
	assert_not_null(soldier.get_node_or_null("Footsteps"))
	assert_null(soldier.get_node_or_null("EngineSound"))


func test_footstep_rhythm() -> void:
	assert_eq(Footsteps.steps_for(1.0), 0)
	assert_eq(Footsteps.steps_for(1.7), 1)
	assert_eq(Footsteps.steps_for(4.9), 3)


# --- AP 4.14 Funk, Umgebung, Musik ---

func test_radio_texts() -> void:
	assert_eq(RadioCallouts.text_for(&"unit_lost", true, "Panzer"), "Wir haben Panzer verloren!")
	assert_eq(RadioCallouts.text_for(&"point_taken", false, "Ost"), "Feind hat Nachschubpunkt Ost erobert!")
	assert_eq(RadioCallouts.text_for(&"victory", true), "Sieg! Der Gegner ist geschlagen.")
	assert_eq(RadioCallouts.text_for(&"unknown", true), "")
	assert_eq(RadioCallouts.text_for(&"order_ack", true), "Verstanden, rücken vor.")
	assert_eq(RadioCallouts.text_for(&"base_attacked", true), "Basis wird angegriffen!")


func test_radio_cooldown_prevents_spam() -> void:
	var radio := RadioCallouts.new()
	add_child_autofree(radio)
	assert_true(radio.say("a", "Erste Meldung"))
	assert_false(radio.say("a", "Gleiche Meldung gleich danach"))
	assert_true(radio.say("b", "Andere Meldung"))
	assert_eq(radio.get_subtitle(), "Funk: Andere Meldung")
	radio._process(RadioCallouts.COOLDOWN + 0.1)
	assert_true(radio.say("a", "Wieder erlaubt"))
	assert_false(radio.say("c", ""))


func test_radio_reports_lost_own_vehicle_but_not_every_enemy_soldier() -> void:
	var radio := RadioCallouts.new()
	add_child_autofree(radio)
	var enemy: Unit = UnitScene.instantiate()
	enemy.data = UnitData.new()
	enemy.team = Teams.Team.RED
	add_child_autofree(enemy)
	radio._on_unit_died(enemy)
	assert_eq(radio.get_subtitle(), "")
	var own_tank: Unit = TankScene.instantiate()
	add_child_autofree(own_tank)
	radio._on_unit_died(own_tank)
	assert_string_contains(radio.get_subtitle(), "verloren")


func test_end_music_follows_result() -> void:
	var player := AmbiencePlayer.new()
	assert_eq(player.end_music_for(Teams.PLAYER_TEAM), &"music_victory")
	assert_eq(player.end_music_for(Teams.Team.RED), &"music_defeat")
	player.free()


func test_main_scene_has_shake_radio_and_ambience() -> void:
	var main: Node = MainScene.instantiate()
	add_child_autofree(main)
	assert_not_null(main.get_node_or_null("CameraShake"))
	assert_not_null(main.get_node_or_null("RadioCallouts"))
	assert_not_null(main.get_node_or_null("AmbiencePlayer"))
