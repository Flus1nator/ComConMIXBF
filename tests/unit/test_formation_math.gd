extends GutTest
## Tests für die Formationsrechnung.


func test_single_unit_goes_to_target() -> void:
	var offsets := FormationMath.grid_offsets(1, 2.0, Vector3.FORWARD)
	assert_eq(offsets.size(), 1)
	assert_almost_eq(offsets[0], Vector3.ZERO, Vector3.ONE * 0.001)


func test_offsets_are_centered_and_spaced() -> void:
	var offsets := FormationMath.grid_offsets(4, 2.0, Vector3.FORWARD)
	assert_eq(offsets.size(), 4)
	assert_almost_eq(FormationMath.centroid(offsets), Vector3.ZERO, Vector3.ONE * 0.001)
	for i in offsets.size():
		for j in range(i + 1, offsets.size()):
			assert_gte(offsets[i].distance_to(offsets[j]), 2.0 - 0.001, "Einheiten zu dicht")


func test_odd_count_has_unique_positions() -> void:
	var offsets := FormationMath.grid_offsets(5, 2.0, Vector3.RIGHT)
	var unique := {}
	for o in offsets:
		unique[o.snapped(Vector3.ONE * 0.01)] = true
	assert_eq(unique.size(), 5)


func test_first_row_is_in_front() -> void:
	var offsets := FormationMath.grid_offsets(4, 2.0, Vector3.FORWARD)
	# Blick nach -Z: erste Reihe (Index 0) liegt weiter vorne (kleineres z) als die letzte.
	assert_lt(offsets[0].z, offsets[3].z)


func test_formation_targets_surround_target() -> void:
	var targets := FormationMath.formation_targets(
		[Vector3(0, 0, 10), Vector3(2, 0, 10), Vector3(4, 0, 10)], Vector3(2, 0, -20), 2.0)
	assert_eq(targets.size(), 3)
	assert_almost_eq(FormationMath.centroid(targets).x, 2.0, 1.0)
	for t in targets:
		assert_lt(t.distance_to(Vector3(2, 0, -20)), 4.0)


func test_zero_units() -> void:
	assert_eq(FormationMath.grid_offsets(0, 2.0, Vector3.FORWARD).size(), 0)


func test_units_keep_their_side_of_the_group() -> void:
	# Gruppe marschiert nach -Z; wer links (kleines x) steht, bekommt den linken Platz.
	var positions := [Vector3(4, 0, 10), Vector3(-4, 0, 10), Vector3(0, 0, 10)]
	var targets := FormationMath.formation_targets(positions, Vector3(0, 0, -30), 2.0)
	assert_lt(targets[1].x, targets[2].x, "links bleibt links")
	assert_lt(targets[2].x, targets[0].x, "rechts bleibt rechts")


func test_front_units_get_front_row() -> void:
	# Vier Einheiten hintereinander, Ziel weit vorne (-Z): die vorderste bekommt einen Platz in der ersten Reihe.
	var positions := [Vector3(0, 0, 16), Vector3(0, 0, 10), Vector3(0, 0, 13), Vector3(0, 0, 19)]
	var targets := FormationMath.formation_targets(positions, Vector3(0, 0, -30), 2.0)
	assert_lt(targets[1].z, targets[3].z, "vorne bleibt vorne")


func test_paths_do_not_cross() -> void:
	# Eine Reihe von links nach rechts läuft nach vorne: die Ziel-Reihenfolge entspricht der Start-Reihenfolge.
	var positions: Array = []
	for i in 9:
		positions.append(Vector3(float(i) * 2.0 - 8.0, 0, 20))
	var targets := FormationMath.formation_targets(positions, Vector3(0, 0, -20), 2.5)
	for i in 9:
		for j in range(i + 1, 9):
			var a := Vector2(positions[i].x, positions[i].z)
			var b := Vector2(targets[i].x, targets[i].z)
			var c := Vector2(positions[j].x, positions[j].z)
			var d := Vector2(targets[j].x, targets[j].z)
			assert_null(Geometry2D.segment_intersects_segment(a, b, c, d), "Wege %d und %d kreuzen sich" % [i, j])


func test_spacing_fits_widest_unit() -> void:
	assert_almost_eq(FormationMath.spacing_for([0.5, 0.5], 2.2), 2.2, 0.001)
	assert_almost_eq(FormationMath.spacing_for([0.5, 2.0], 2.2), 5.2, 0.001)


func test_mixed_group_puts_vehicles_behind_infantry() -> void:
	var positions := [Vector3(0, 0, 10), Vector3(2, 0, 10), Vector3(-6, 0, 10), Vector3(6, 0, 10)]
	var radii := [0.5, 0.5, 2.0, 2.0]
	var targets := FormationMath.mixed_formation_targets(positions, radii, Vector3(0, 0, -30), 2.2)
	assert_eq(targets.size(), 4)
	for tank in [2, 3]:
		for soldier in [0, 1]:
			assert_gt(targets[tank].z, targets[soldier].z + 2.0, "Panzer hinter den Soldaten")
	assert_gte(targets[2].distance_to(targets[3]), 5.2 - 0.001, "Panzer mit großem Abstand")
	assert_lt(targets[0].distance_to(Vector3(0, 0, -30)), 3.0, "Soldaten am Ziel")
