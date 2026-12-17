class_name AIController
extends UnitController
## KI-Steuerung einer Einheit. Führt Befehle aus der Kommandoansicht aus.
##
## Befehle sind Dictionaries, z. B. {"type": "move", "target": Vector3(...)}.
## "move" läuft über den NavigationAgent3D der Einheit (falls vorhanden, sonst
## direkt). Kampfverhalten folgt in AP 1.12.
## Die KI steuert die Einheit ausschließlich über Intents (Architekturregel 4).

## Ein Befehl wurde begonnen.
signal order_started(order: Dictionary)
## Ein Befehl ist erledigt.
signal order_completed(order: Dictionary)

## Ab dieser Restentfernung (m, waagerecht) gilt ein Bewegungsziel als erreicht.
@export var arrive_distance: float = 0.8

var _orders: Array[Dictionary] = []


func _physics_process(_delta: float) -> void:
	if unit == null:
		return
	var order := get_current_order()
	if order.is_empty():
		_idle()
		return
	match order.get("type", ""):
		"move":
			_process_move(order)
		_:
			push_warning("AIController: unbekannter Befehl %s" % order)
			_complete_current_order()


## Ersetzt alle Befehle durch einen neuen.
func set_order(order: Dictionary) -> void:
	_orders.clear()
	queue_order(order)


## Hängt einen Befehl an die Liste an.
func queue_order(order: Dictionary) -> void:
	_orders.append(order)
	if _orders.size() == 1:
		_begin_order(order)


## Kurzform: Bewegungsbefehl. queue = an bestehende Befehle anhängen.
func move_to(target: Vector3, queue: bool = false) -> void:
	var order := {"type": "move", "target": target}
	if queue:
		queue_order(order)
	else:
		set_order(order)


func clear_orders() -> void:
	_orders.clear()


func get_current_order() -> Dictionary:
	return {} if _orders.is_empty() else _orders[0]


func is_idle() -> bool:
	return _orders.is_empty()


func activate(target_unit: Node3D) -> void:
	super(target_unit)
	# Nach dem Zurückgeben durch den Spieler den laufenden Befehl neu aufnehmen.
	if not _orders.is_empty():
		_begin_order(_orders[0])


func deactivate() -> void:
	if unit != null:
		(unit as Unit).clear_intents()
	super()


func _begin_order(order: Dictionary) -> void:
	if order.get("type", "") == "move":
		var agent := _get_agent()
		if agent != null:
			agent.target_position = order["target"]
	order_started.emit(order)


func _complete_current_order() -> void:
	var finished: Dictionary = _orders.pop_front()
	order_completed.emit(finished)
	if _orders.is_empty():
		_idle()
	else:
		_begin_order(_orders[0])


func _process_move(order: Dictionary) -> void:
	var u := unit as Unit
	var target: Vector3 = order["target"]
	var to_target := target - u.global_position
	to_target.y = 0.0
	if to_target.length() <= arrive_distance:
		_complete_current_order()
		return

	var next_point := target
	var agent := _get_agent()
	if agent != null:
		if agent.is_navigation_finished():
			_complete_current_order()
			return
		next_point = agent.get_next_path_position()

	var direction := next_point - u.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		# Pfad noch nicht berechnet (z. B. Navigation nicht synchron): kurz warten.
		u.move_direction = Vector3.ZERO
		return
	direction = direction.normalized()
	u.move_direction = direction
	u.look_direction = direction
	u.wants_sprint = false


func _idle() -> void:
	var u := unit as Unit
	u.move_direction = Vector3.ZERO
	u.wants_sprint = false


func _get_agent() -> NavigationAgent3D:
	if unit == null:
		return null
	return unit.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
