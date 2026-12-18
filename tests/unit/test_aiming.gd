extends GutTest
## Tests für Fadenkreuz, Zielzoom und die Zielfläche der Artillerie.

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")
const ArtilleryScene := preload("res://src/units/artillery/artillery.tscn")
const Howitzer := preload("res://src/data/weapons/howitzer.tres")
const Rifle := preload("res://src/data/weapons/rifle.tres")


func test_spread_gap_grows_with_spread_and_shrinks_with_zoom() -> void:
	var normal := Crosshair.spread_gap(2.0, 75.0, 1080.0)
	assert_gt(Crosshair.spread_gap(4.0, 75.0, 1080.0), normal, "mehr Streuung = weiter auseinander")
	assert_gt(Crosshair.spread_gap(2.0, 30.0, 1080.0), normal, "Zoom vergrößert die Streuung auf dem Bild")
	assert_eq(Crosshair.spread_gap(0.0, 75.0, 1080.0), Crosshair.MIN_GAP, "nie enger als die Mindestlücke")
	assert_eq(Crosshair.spread_gap(2.0, 0.0, 1080.0), Crosshair.MIN_GAP)
	# 1° Streuung bei 90° Sichtfeld: tan(1°) / tan(45°) * halbe Höhe.
	assert_almost_eq(Crosshair.spread_gap(1.0, 90.0, 1000.0), tan(deg_to_rad(1.0)) * 500.0, 0.01)


func test_hit_marker_shows_briefly() -> void:
	var crosshair := Crosshair.new()
	add_child_autofree(crosshair)
	assert_false(crosshair.is_showing_hit())
	crosshair.register_hit(false)
	assert_true(crosshair.is_showing_hit())
	crosshair._process(Crosshair.HIT_MARKER_TIME + 0.01)
	assert_false(crosshair.is_showing_hit())


func test_aiming_reduces_spread() -> void:
	var soldier: Unit = SoldierScene.instantiate()
	soldier.position = Vector3(700, 0.1, 700)
	add_child_autofree(soldier)
	assert_eq(soldier.spread_factor(), 1.0)
	assert_almost_eq(soldier.current_spread_degrees(), Rifle.spread_degrees, 0.0001)
	soldier.wants_aim = true
	assert_almost_eq(soldier.spread_factor(), Rifle.aim_spread_factor, 0.0001)
	assert_lt(soldier.current_spread_degrees(), Rifle.spread_degrees, "Zielen macht genauer")


func test_zoom_ratio_follows_camera() -> void:
	var soldier: Unit = SoldierScene.instantiate()
	soldier.position = Vector3(-700, 0.1, 700)
	add_child_autofree(soldier)
	await wait_physics_frames(2)
	assert_almost_eq(soldier.get_zoom_ratio(), 1.0, 0.001)
	soldier.wants_aim = true
	await wait_seconds(0.5)
	assert_lt(soldier.get_zoom_ratio(), 1.0, "beim Zielen ist die Kamera gezoomt")


func test_artillery_zone_matches_splash_radius() -> void:
	var radii := Artillery.damage_zone_radii(Howitzer)
	assert_eq(radii.x, Howitzer.splash_radius)
	assert_almost_eq(radii.y, Howitzer.splash_radius * 0.5, 0.0001)
	# Am inneren Ring wirkt genau der halbe Flächenschaden.
	assert_almost_eq(WeaponComponent.splash_falloff(radii.y, radii.x), 0.5, 0.0001)


func test_artillery_range_check() -> void:
	var origin := Vector3.ZERO
	assert_false(Artillery.is_in_range(origin, Vector3(0, 0, -(Howitzer.min_range - 1.0)), Howitzer), "zu nah")
	assert_true(Artillery.is_in_range(origin, Vector3(0, 5, -(Howitzer.min_range + 10.0)), Howitzer))
	assert_false(Artillery.is_in_range(origin, Vector3(Howitzer.max_range + 1.0, 0, 0), Howitzer), "zu weit")


func test_artillery_builds_damage_zone() -> void:
	var artillery: Unit = ArtilleryScene.instantiate()
	artillery.position = Vector3(700, 0.2, -700)
	add_child_autofree(artillery)
	var zone := artillery.get_node_or_null("ImpactZone") as Node3D
	assert_not_null(zone)
	assert_eq(zone.get_child_count(), 3, "Fläche, äußerer und innerer Ring")
	var disc := (zone.get_child(0) as MeshInstance3D).mesh as CylinderMesh
	assert_eq(disc.top_radius, Howitzer.splash_radius)
	assert_false(zone.visible, "ohne Übernahme unsichtbar")
