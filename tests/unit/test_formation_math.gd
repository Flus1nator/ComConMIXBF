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
