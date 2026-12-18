extends GutTest
## Tests für die HUD-Texte (AP 1.14).

const UnitScene := preload("res://src/units/unit.tscn")
const DirectHudScript := preload("res://src/ui/direct_hud.gd")


func _make_unit(max_health: float = 100.0) -> Unit:
	var unit: Unit = UnitScene.instantiate()
	var data := UnitData.new()
	data.max_health = max_health
	unit.data = data
	add_child_autofree(unit)
	return unit


func test_summary_without_selection() -> void:
	assert_eq(CommandHud.summary_text([]), "Keine Einheit ausgewählt")


func test_summary_single_unit() -> void:
	var unit := _make_unit()
	unit.take_damage(25.0)
	assert_eq(CommandHud.summary_text([unit]), "1 Einheit ausgewählt · Leben 75 / 100")


func test_summary_sums_health() -> void:
	var a := _make_unit()
	var b := _make_unit(80.0)
	a.take_damage(40.0)
	assert_eq(CommandHud.summary_text([a, b]), "2 Einheiten ausgewählt · Leben 140 / 180")


func test_summary_skips_freed_units() -> void:
	var a := _make_unit()
	var b := _make_unit()
	var list := [a, b]
	b.free()
	assert_eq(CommandHud.summary_text(list), "1 Einheit ausgewählt · Leben 100 / 100")


func test_health_text_rounds_up() -> void:
	var unit := _make_unit()
	unit.take_damage(0.5)
	assert_eq(DirectHudScript.health_text(unit), "Leben 100 / 100", "noch nicht tot heißt nicht 99")
	unit.take_damage(30.0)
	assert_eq(DirectHudScript.health_text(unit), "Leben 70 / 100")
	assert_eq(DirectHudScript.health_text(null), "")
