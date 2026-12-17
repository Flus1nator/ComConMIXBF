extends GutTest
## Tests für die Auswahl-Rechenlogik.


func test_rect_from_points_normalizes() -> void:
	var rect := SelectionMath.rect_from_points(Vector2(100, 50), Vector2(20, 80))
	assert_eq(rect, Rect2(20, 50, 80, 30))


func test_click_vs_drag() -> void:
	assert_false(SelectionMath.is_drag(Vector2(10, 10), Vector2(12, 13)))
	assert_true(SelectionMath.is_drag(Vector2(10, 10), Vector2(30, 10)))


func test_units_in_rect_uses_projection_and_skips_behind() -> void:
	var a := {"screen": Vector2(50, 50)}
	var b := {"screen": Vector2(500, 500)}
	var c := {"screen": null}
	var project := func(u: Dictionary) -> Variant: return u["screen"]
	var result := SelectionMath.units_in_rect([a, b, c], Rect2(0, 0, 100, 100), project)
	assert_eq(result, [a])


func test_combine_replace() -> void:
	assert_eq(SelectionMath.combine(["a", "b"], ["c"], false, false), ["c"])


func test_combine_additive_box_adds_without_removing() -> void:
	assert_eq(SelectionMath.combine(["a", "b"], ["b", "c"], true, false), ["a", "b", "c"])


func test_combine_additive_click_toggles() -> void:
	assert_eq(SelectionMath.combine(["a", "b"], ["b"], true, true), ["a"])
	assert_eq(SelectionMath.combine(["a"], ["c"], true, true), ["a", "c"])
