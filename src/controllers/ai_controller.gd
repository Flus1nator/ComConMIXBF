class_name AIController
extends UnitController
## KI-Steuerung einer Einheit. Führt Befehle aus der Kommandoansicht aus.
##
## Grundgerüst (AP 1.6): verwaltet eine Befehlsliste, setzt aber noch keine
## Bewegung um. Bewegen folgt in AP 1.8, Kampfverhalten in AP 1.12.
## Die KI steuert die Einheit ausschließlich über Intents (Architekturregel 4).

## Ein neuer Befehl wurde übernommen.
signal order_started(order: Dictionary)

var _orders: Array[Dictionary] = []


func _physics_process(_delta: float) -> void:
	if unit == null:
		return
	if _orders.is_empty():
		_idle()


## Ersetzt alle Befehle durch einen neuen. order = {"type": "move", "target": Vector3(...)}
func set_order(order: Dictionary) -> void:
	_orders.clear()
	queue_order(order)


## Hängt einen Befehl an die Liste an.
func queue_order(order: Dictionary) -> void:
	_orders.append(order)
	if _orders.size() == 1:
		order_started.emit(order)


func clear_orders() -> void:
	_orders.clear()


func get_current_order() -> Dictionary:
	return {} if _orders.is_empty() else _orders[0]


func is_idle() -> bool:
	return _orders.is_empty()


func deactivate() -> void:
	if unit != null:
		(unit as Unit).clear_intents()
	super()


func _idle() -> void:
	var u := unit as Unit
	u.move_direction = Vector3.ZERO
	u.wants_sprint = false
