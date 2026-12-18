extends GutTest
## Tests für Bau-Warteschlange, Produktionskomponente und Anzeige.

const EconomyRes := preload("res://src/data/economy/default_economy.tres")
const SoldierData := preload("res://src/data/units/soldier.tres")
const TankData := preload("res://src/data/units/tank.tres")

var _account: TeamEconomy
var _queue: ProductionQueue


func before_each() -> void:
	_account = TeamEconomy.new(EconomyRes)
	_queue = ProductionQueue.new()


func test_enqueue_pays_cost() -> void:
	assert_true(_queue.enqueue(SoldierData, _account))
	assert_almost_eq(_account.money, EconomyRes.start_money - float(SoldierData.cost), 0.001)


func test_queue_is_limited() -> void:
	_account.money = 100000.0
	for _i in ProductionQueue.MAX_SIZE:
		assert_true(_queue.enqueue(SoldierData, _account))
	assert_true(_queue.is_full())
	assert_false(_queue.enqueue(SoldierData, _account))
	assert_eq(_queue.items.size(), ProductionQueue.MAX_SIZE)


func test_too_expensive_is_refused() -> void:
	_account.money = float(SoldierData.cost) - 1.0
	assert_false(_queue.enqueue(SoldierData, _account))
	assert_true(_queue.items.is_empty())


func test_tick_finishes_in_order_with_carry_over() -> void:
	_queue.enqueue(SoldierData, _account)
	_queue.enqueue(SoldierData, _account)
	assert_eq(_queue.tick(SoldierData.build_time * 0.5).size(), 0)
	assert_almost_eq(_queue.current_ratio(), 0.5, 0.001)
	# 0,5 + 1,0 Bauzeiten: der erste wird fertig, der zweite ist zur Hälfte gebaut.
	var finished := _queue.tick(SoldierData.build_time)
	assert_eq(finished.size(), 1)
	assert_almost_eq(_queue.current_ratio(), 0.5, 0.001)
	assert_eq(_queue.tick(SoldierData.build_time * 10.0).size(), 1)
	assert_true(_queue.items.is_empty())


func test_cancel_refunds() -> void:
	_queue.enqueue(SoldierData, _account)
	_queue.tick(1.0)
	assert_eq(_queue.cancel_last(_account), SoldierData)
	assert_almost_eq(_account.money, float(EconomyRes.start_money), 0.001)
	assert_eq(_queue.current_ratio(), 0.0)
	assert_null(_queue.cancel_last(_account))


func test_vehicle_needs_metal_and_cancel_refunds_it() -> void:
	_account.money = 5000.0
	_account.metal = float(TankData.metal_cost) - 1.0
	assert_false(_queue.enqueue(TankData, _account), "zu wenig Metall")
	_account.metal = float(TankData.metal_cost)
	assert_true(_queue.enqueue(TankData, _account))
	assert_almost_eq(_account.metal, 0.0, 0.001)
	_queue.cancel_last(_account)
	assert_almost_eq(_account.metal, float(TankData.metal_cost), 0.001)
	assert_almost_eq(_account.money, 5000.0, 0.001)


func test_cost_text() -> void:
	assert_eq(ProductionPanel.cost_text(100), "100 G")
	assert_eq(ProductionPanel.cost_text(300, 150), "300 G · 150 M")


func test_component_only_builds_its_options() -> void:
	var production := ProductionComponent.new()
	add_child_autofree(production)
	production.account = _account
	assert_false(production.order_unit(SoldierData), "Ohne Option darf nichts gebaut werden")
	production.options = [SoldierData]
	assert_true(production.order_unit(SoldierData))


func test_component_reports_finished_unit() -> void:
	var production := ProductionComponent.new()
	production.options = [SoldierData]
	add_child_autofree(production)
	production.set_physics_process(false)
	production.account = _account
	production.set_rally_point(Vector3(5, 0, 5))
	watch_signals(production)
	production.order_unit(SoldierData)
	production._physics_process(SoldierData.build_time + 0.1)
	assert_signal_emitted(production, "unit_ready")
	var params: Array = get_signal_parameters(production, "unit_ready")
	assert_eq(params[0], SoldierData)
	assert_eq(params[2], Vector3(5, 0, 5))


func test_queue_text() -> void:
	assert_eq(ProductionPanel.queue_text(_queue), "Warteschlange leer")
	_account.money = 1000.0
	_queue.enqueue(SoldierData, _account)
	_queue.enqueue(SoldierData, _account)
	_queue.enqueue(SoldierData, _account)
	_queue.tick(SoldierData.build_time * 0.4)
	assert_eq(ProductionPanel.queue_text(_queue), "Im Bau: Soldat 40 % · danach 2 weitere")
