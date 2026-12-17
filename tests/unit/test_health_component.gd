extends GutTest
## Tests für HealthComponent.

var _health: HealthComponent


func before_each() -> void:
	_health = HealthComponent.new()
	add_child_autofree(_health)
	_health.setup(100.0)


func test_starts_full() -> void:
	assert_eq(_health.current_health, 100.0)
	assert_false(_health.is_dead())
	assert_eq(_health.get_ratio(), 1.0)


func test_damage_reduces_health_and_emits() -> void:
	watch_signals(_health)
	var applied := _health.take_damage(30.0)
	assert_eq(applied, 30.0)
	assert_eq(_health.current_health, 70.0)
	assert_signal_emitted_with_parameters(_health, "health_changed", [70.0, 100.0])
	assert_signal_emitted(_health, "damaged")
	assert_signal_not_emitted(_health, "died")


func test_health_never_below_zero_and_dies_once() -> void:
	watch_signals(_health)
	var applied := _health.take_damage(250.0)
	assert_eq(applied, 100.0)
	assert_eq(_health.current_health, 0.0)
	assert_true(_health.is_dead())
	_health.take_damage(10.0)
	assert_signal_emit_count(_health, "died", 1)


func test_negative_damage_is_ignored() -> void:
	assert_eq(_health.take_damage(-20.0), 0.0)
	assert_eq(_health.current_health, 100.0)


func test_heal_is_capped_at_maximum() -> void:
	_health.take_damage(10.0)
	assert_eq(_health.heal(50.0), 10.0)
	assert_eq(_health.current_health, 100.0)


func test_dead_cannot_be_healed() -> void:
	_health.take_damage(100.0)
	assert_eq(_health.heal(50.0), 0.0)
	assert_true(_health.is_dead())
