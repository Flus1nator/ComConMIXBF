class_name AIController
extends UnitController
## KI-Steuerung einer Einheit. Führt Befehle aus der Kommandoansicht aus und kämpft.
##
## Befehle sind Dictionaries, z. B. {"type": "move", "target": Vector3(...)} oder
## {"type": "attack_building", "target": Building} (hinfahren, bis in Reichweite, dann beschießen) oder
## {"type": "fire_at", "target": Vector3, "shots": int} (indirektes Feuer auf einen Punkt, 0 = ohne Ende) oder
## {"type": "attack", "target": Unit/Building} (gezielter Angriff des Spielers: verfolgen und beschießen, andere
## Feinde haben keinen Vorrang; ist das Ziel zerstört, sucht die Einheit selbst das nächste in Sichtweite).
## "move" läuft über den NavigationAgent3D der Einheit (falls vorhanden, sonst
## direkt).
## Zustände: IDLE (kein Befehl), MOVE (Befehl läuft), ATTACK (Feind in Sicht und
## Reichweite). Beim Angriff bleibt die Einheit stehen; danach setzt sie den Befehl fort.
## Ohne Befehl hält sie die Stellung (rote Verteidiger), sie verfolgt keine Feinde.
## Die KI steuert die Einheit ausschließlich über Intents (Architekturregel 4).
## Gruppenbewegung (v0.7): Bodeneinheiten halten Abstand zu Nachbarn (`GroupSteering.separation`), Gruppen aus einem
## Befehl laufen im gemeinsamen Tempo (`MoveGroup`), und wer kurz vor dem Ziel im Gedränge steckt, gilt als angekommen.

enum State { IDLE, MOVE, ATTACK }

## So lange (s) folgt eine Einheit nach dem Festsitzen ohne Ausweichen genau ihrem Pfad.
const SEPARATION_PAUSE := 2.5
## Innerhalb dieses Abstands (m) zur nächsten Pfadecke wird das Ausweichen ausgeblendet.
const CORNER_CLEARANCE := 2.0
## Mindestradius (m) von Bodenfahrzeugen für Abstand und Formation (Panzerwanne ca. 3,4 × 6,2 m).
const VEHICLE_FOOTPRINT := 3.0
## So viel Platz (m) machen wartende Soldaten fahrenden Fahrzeugen zusätzlich.
const YIELD_TO_VEHICLES := 1.5
## Bis zu diesem Restweg (m) stellt sich eine Einheit hinter angekommene Gruppenmitglieder, wenn sie feststeckt.
const GROUP_SETTLE_DISTANCE := 30.0
## Ausweichen nur, wenn der Punkt so weit (m) voraus noch auf dem Navmesh liegt …
const NAVMESH_PROBE := 1.2
## … also höchstens so weit (m) neben dem Navmesh.
const NAVMESH_TOLERANCE := 0.35

## Ein Befehl wurde begonnen.
signal order_started(order: Dictionary)
## Ein Befehl ist erledigt.
signal order_completed(order: Dictionary)

## Der Zustand hat gewechselt.
signal state_changed(new_state: State)
## Die Einheit kam beim Bewegen nicht voran und weicht aus.
signal stuck_detected

## Ab dieser Restentfernung (m, waagerecht) gilt ein Bewegungsziel als erreicht.
@export var arrive_distance: float = 0.8
## Wie oft (Sekunden) nach Zielen gesucht wird.
@export var scan_interval: float = 0.25
## Geschossen wird erst, wenn die Blickrichtung so genau (Grad) zum Ziel zeigt.
@export var facing_tolerance_degrees: float = 8.0
## Ziel in dieser Höhe über den Füßen anvisieren (Körpermitte).
@export var aim_height: float = 1.1
## Kommt die Einheit beim Bewegen so lange (s) kaum voran, gilt sie als festgefahren.
@export var stuck_time: float = 1.5
## Radius der Warteschleife für Flugzeuge (m).
@export var loiter_radius: float = 80.0
## Wie stark Bodeneinheiten Nachbarn ausweichen (0 = gar nicht).
@export var separation_strength: float = 1.3
## Wie oft (s) die Nachbarliste erneuert wird.
@export var neighbor_interval: float = 0.3
## Bis zu dieser Entfernung (m) zählen Einheiten als Nachbarn.
@export var neighbor_range: float = 8.0

var state: State = State.IDLE
## Aktuelles Ziel (oder null).
var target: Unit = null

var _orders: Array[Dictionary] = []
var _scan_left: float = 0.0
var _reaction_left: float = 0.0
var _aim_offset: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _stuck_check_left: float = 0.0
var _stuck_check_position: Vector3 = Vector3.ZERO
var _stuck_tracking: bool = false
var _sidestep_left: float = 0.0
var _sidestep_direction: Vector3 = Vector3.ZERO
## Flugzeuge kreisen ohne Befehl um diesen Punkt (gesetzt beim Wechsel nach IDLE).
var _loiter_point: Vector3 = Vector3.ZERO
## Nahe Einheiten (alle Teams, ohne Flugzeuge), regelmäßig erneuert.
var _neighbors: Array[Unit] = []
var _neighbor_left: float = 0.0
## Nach dem Festsitzen eine Weile ohne Ausweichen genau dem Pfad folgen (s).
var _separation_pause_left: float = 0.0


func _ready() -> void:
	super()
	_rng.randomize()
	# Zielsuche der vielen Einheiten über die Frames verteilen statt alle im selben Frame (AP 4.20).
	_scan_left = _rng.randf() * scan_interval
	_neighbor_left = _rng.randf() * neighbor_interval


func _physics_process(delta: float) -> void:
	if unit == null:
		return
	var u_air := unit as Unit
	if u_air.data != null and u_air.data.is_aircraft:
		u_air.vertical_input = HeliMath.hold_altitude_input(u_air.get_altitude(), u_air.data.cruise_altitude)
		# Außerhalb des Angriffs waagerecht fliegen (der Angriff setzt Neigung und Höhe selbst).
		u_air.aim_pitch = 0.0
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = scan_interval
		_update_target()
	_separation_pause_left = maxf(_separation_pause_left - delta, 0.0)
	_neighbor_left -= delta
	if _neighbor_left <= 0.0:
		_neighbor_left = neighbor_interval
		_refresh_neighbors()
	# Feuerbefehl auf eine Position geht vor: die Artillerie bleibt bei ihrem Ziel.
	if get_current_order().get("type", "") == "fire_at":
		target = null
		_set_state(State.ATTACK)
		_process_fire_at(get_current_order())
		return
	if get_current_order().get("type", "") == "attack":
		_process_attack_order(delta, get_current_order())
		return
	if _is_target_valid():
		_set_state(State.ATTACK)
		_process_attack(delta)
		if u_air.data != null and u_air.data.is_aircraft:
			u_air.vertical_input = 0.0
		return
	target = null
	(unit as Unit).wants_fire = false
	var order := get_current_order()
	if order.is_empty():
		_set_state(State.IDLE)
		_idle()
		return
	_set_state(State.MOVE)
	if _update_stuck(delta):
		return
	match order.get("type", ""):
		"move":
			_process_move(order)
		"attack_building":
			_process_attack_building(order)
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
## group: gemeinsamer Gruppenbefehl (gleiches Tempo wie die übrigen Mitglieder) oder null.
func move_to(target: Vector3, queue: bool = false, group: MoveGroup = null) -> void:
	var order := {"type": "move", "target": target}
	if group != null:
		order["group"] = group
	if queue:
		queue_order(order)
	else:
		set_order(order)


## Kurzform: indirektes Feuer auf `point` (shots = 0: bis zum nächsten Befehl).
func fire_at(point: Vector3, shots: int = 0, queue: bool = false) -> void:
	var order := {"type": "fire_at", "target": point, "shots": shots}
	if queue:
		queue_order(order)
	else:
		set_order(order)


## Kann die Einheit indirekt feuern (Artillerie)?
func has_indirect_weapon() -> bool:
	var u := unit as Unit
	return u != null and u.weapon != null and u.weapon.data.indirect


## Kurzform: Gebäude angreifen. Feindliche Einheiten in Sicht haben Vorrang.
func attack_building(building: Building, queue: bool = false) -> void:
	var order := {"type": "attack_building", "target": building}
	if queue:
		queue_order(order)
	else:
		set_order(order)


## Kurzform: gezielter Angriff auf eine Einheit oder ein Gebäude. Ersetzt immer alle bisherigen Befehle
## (jedes neue Ziel per Rechtsklick überschreibt das alte).
func attack(target_node: Node3D) -> void:
	set_order({"type": "attack", "target": target_node})


## Ziel des laufenden gezielten Angriffs (oder null).
func get_attack_target() -> Node3D:
	var order := get_current_order()
	var kind: String = order.get("type", "")
	if kind != "attack" and kind != "attack_building":
		return null
	var node: Variant = order.get("target")
	return node as Node3D if is_instance_valid(node) else null


## Kann diese Einheit `target_node` überhaupt Schaden zufügen (Waffe passt zum Ziel)?
func can_damage(target_node: Node3D) -> bool:
	var u := unit as Unit
	if u == null or u.weapon == null or target_node == null:
		return false
	if target_node is Unit:
		return WeaponComponent.damage_factor(u.weapon.data, target_node as Unit) > 0.0
	if target_node is Building:
		return WeaponComponent.building_factor(u.weapon.data, (target_node as Building).data) > 0.0
	return false


func clear_orders() -> void:
	_orders.clear()


func get_current_order() -> Dictionary:
	return {} if _orders.is_empty() else _orders[0]


func is_idle() -> bool:
	return _orders.is_empty()


func activate(target_unit: Node3D) -> void:
	super(target_unit)
	_loiter_point = target_unit.global_position if target_unit.is_inside_tree() else target_unit.position
	_scan_left = 0.0
	target = null
	# Nach dem Zurückgeben durch den Spieler den laufenden Befehl neu aufnehmen.
	if not _orders.is_empty():
		_begin_order(_orders[0])


func deactivate() -> void:
	if unit != null:
		(unit as Unit).clear_intents()
	target = null
	_set_state(State.IDLE)
	super()


## Reichweite, in der die KI angreift (Sichtweite, höchstens Waffenreichweite).
func get_engage_range() -> float:
	var u := unit as Unit
	if u == null or u.weapon == null:
		return 0.0
	return minf(u.data.sight_range, u.weapon.data.max_range)


## Freie Sicht von dieser Einheit auf eine andere (Raycast Augen → Körpermitte)?
func has_line_of_sight(other: Unit) -> bool:
	var u := unit as Unit
	if u == null or other == null or not u.is_inside_tree():
		return false
	var query := PhysicsRayQueryParameters3D.create(u.get_eye_position(), other.global_position + Vector3.UP * aim_height)
	query.exclude = [u.get_rid()]
	var result := u.get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result["collider"] == other


func _update_target() -> void:
	var u := unit as Unit
	var engage_range := get_engage_range()
	if engage_range <= 0.0:
		target = null
		return
	# Aktuelles Ziel behalten, solange es sichtbar und in Reichweite ist.
	if _is_target_valid() and u.global_position.distance_to(target.global_position) <= engage_range \
			and _can_engage(target):
		_roll_aim_offset()
		return
	var enemies: Array[Unit] = []
	var positions: Array[Vector3] = []
	for node in u.get_tree().get_nodes_in_group("units"):
		var other := node as Unit
		if other != null and other != u and other.is_alive() and u.is_enemy_of(other):
			enemies.append(other)
			positions.append(other.global_position)
	var index := -1
	# Flugabwehr: Luftziele zuerst, auch wenn Bodenziele näher sind.
	if u.weapon.data.air_damage_factor > u.weapon.data.ground_damage_factor:
		index = TargetSelection.pick_nearest(u.global_position, positions, engage_range,
			func(i: int) -> bool: return enemies[i].data != null and enemies[i].data.is_aircraft \
				and _can_engage(enemies[i]))
	if index < 0:
		index = TargetSelection.pick_nearest(u.global_position, positions, engage_range,
			func(i: int) -> bool: return _can_engage(enemies[i]))
	var new_target: Unit = null if index < 0 else enemies[index]
	if new_target != target:
		target = new_target
		_reaction_left = u.data.reaction_time
	_roll_aim_offset()


## Darf auf `other` geschossen werden? Direktfeuer braucht Sichtlinie, indirektes Feuer nur Mindestabstand.
func _can_engage(other: Unit) -> bool:
	var u := unit as Unit
	# Waffen ohne Wirkung gegen Luft- oder Bodenziele ignorieren sie (Panzer gegen Hubschrauber).
	if u.weapon != null and WeaponComponent.damage_factor(u.weapon.data, other) <= 0.0:
		return false
	var offset := other.global_position - u.global_position
	if u.weapon != null and Vector2(offset.x, offset.z).length() < u.weapon.data.min_range:
		return false
	return has_indirect_weapon() or has_line_of_sight(other)


## Rohrneigung zu `point`: direkt, oder bei indirektem Feuer der Abschusswinkel der Flugbahn.
func _pitch_to_point(eye: Vector3, point: Vector3) -> float:
	if has_indirect_weapon():
		var u := unit as Unit
		var tank := u as Tank
		var max_pitch := deg_to_rad(tank.max_pitch_degrees if tank != null else 85.0)
		var pitch := Ballistics.firing_pitch(Vector2(point.x - eye.x, point.z - eye.z).length(), point.y - eye.y,
			u.weapon.data.projectile_speed, u.weapon.projectile_gravity(), max_pitch)
		if not is_nan(pitch):
			return pitch
	return TargetSelection.pitch_to(eye, point)


func _is_target_valid() -> bool:
	return target != null and is_instance_valid(target) and target.is_alive()


func _process_attack(delta: float) -> void:
	var u := unit as Unit
	u.move_direction = Vector3.ZERO
	u.wants_sprint = false
	var eye := u.get_eye_position()
	var to_target := _aim_point(target) - eye
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	u.look_direction = flat.rotated(Vector3.UP, _aim_offset.x)
	u.snap_look = false
	u.aim_pitch = _pitch_to_point(eye, _aim_point(target)) + _aim_offset.y
	if _reaction_left > 0.0:
		_reaction_left -= delta
		u.wants_fire = false
		return
	# Blickrichtung der Waffe (beim Panzer der Turm, nicht die Wanne).
	var facing := u.get_aim_direction()
	u.wants_fire = TargetSelection.yaw_error_degrees(facing, flat) <= facing_tolerance_degrees
	if u.weapon != null and u.weapon.state.ammo <= 0:
		u.wants_fire = false


func _roll_aim_offset() -> void:
	var u := unit as Unit
	var error := deg_to_rad(u.data.aim_error_degrees)
	_aim_offset = Vector2(_rng.randf_range(-error, error), _rng.randf_range(-error, error))


func _aim_point(other: Unit) -> Vector3:
	var point := other.global_position + Vector3.UP * aim_height
	var u := unit as Unit
	# Projektilwaffen: Geschossabfall und Vorhalt ausgleichen, wie ein Spieler es auch muss.
	if u != null and u.weapon != null and u.weapon.data.projectile_speed > 0.0 and not u.weapon.data.indirect:
		point = Ballistics.aim_point(u.get_eye_position(), point, other.velocity,
			u.weapon.data.projectile_speed, u.weapon.projectile_gravity())
	return point


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	_reset_stuck_check()
	if new_state == State.IDLE and unit != null:
		_loiter_point = unit.global_position
	if new_state != State.ATTACK and unit != null:
		(unit as Unit).wants_fire = false
	state_changed.emit(new_state)


func _begin_order(order: Dictionary) -> void:
	_reset_stuck_check()
	var agent := _get_agent()
	if order.get("type", "") == "move":
		if agent != null:
			agent.target_position = order["target"]
	elif order.get("type", "") == "fire_at":
		if agent != null:
			agent.target_position = order["target"]
	elif order.get("type", "") in ["attack_building", "attack"]:
		var node: Variant = order.get("target")
		if agent != null and is_instance_valid(node):
			agent.target_position = (node as Node3D).global_position
			order["goal"] = (node as Node3D).global_position
	order_started.emit(order)


## Erkennt Festfahren beim Bewegen und weicht kurz seitlich aus (danach neuer Pfad).
## true = in diesem Schritt wird ausgewichen.
func _update_stuck(delta: float) -> bool:
	var u := unit as Unit
	if _sidestep_left > 0.0:
		_sidestep_left -= delta
		u.move_direction = _sidestep_direction
		if _sidestep_left <= 0.0 and not _orders.is_empty():
			_begin_order(_orders[0])  # neuen Pfad anfordern
		return true
	_stuck_check_left -= delta
	if _stuck_check_left > 0.0:
		return false
	var moved := Vector2(u.global_position.x - _stuck_check_position.x,
		u.global_position.z - _stuck_check_position.z).length()
	var was_tracking := _stuck_tracking
	_stuck_tracking = true
	_stuck_check_left = stuck_time
	_stuck_check_position = u.global_position
	if not was_tracking or moved > 0.4 or u.move_direction.length_squared() < 0.01:
		return false
	# Kurz vor dem Ziel im Gedränge: der Platz ist belegt, die Einheit bleibt einfach hier.
	var order := get_current_order()
	if order.get("type", "") == "move":
		var remaining := MoveGroup.remaining_of(u, order["target"])
		# Im Gedränge kurz vor dem Ziel, oder hinter schon angekommenen Kameraden derselben Gruppe (enge Mole,
		# Gasse): Die Einheit stellt sich hinten an, statt endlos zu drängeln.
		if remaining <= crowd_arrive_distance() \
				or (remaining <= GROUP_SETTLE_DISTANCE and _blocked_by_settled_member(order.get("group") as MoveGroup)):
			_complete_current_order()
			return true
	var side := Vector3(-u.move_direction.z, 0.0, u.move_direction.x).normalized()
	var push := _separation_push()
	if push.length_squared() > 0.0001 and absf(push.normalized().dot(side)) > 0.2:
		side *= signf(push.dot(side))
	elif _rng.randf() < 0.5:
		side = -side
	var back := -u.move_direction.normalized()
	_sidestep_direction = _keep_on_navmesh((side + back * 0.8).normalized(), back)
	_separation_pause_left = SEPARATION_PAUSE
	_sidestep_left = 0.6
	stuck_detected.emit()
	return true


func _reset_stuck_check() -> void:
	_stuck_tracking = false
	_stuck_check_left = 0.0
	_sidestep_left = 0.0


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
	direction = _steer(direction.normalized())
	var group := order.get("group") as MoveGroup
	u.move_direction = direction * (group.speed_factor_for(u, target) if group != null else 1.0)
	u.look_direction = direction
	u.wants_sprint = false


func _process_attack_building(order: Dictionary) -> void:
	var u := unit as Unit
	var target_node: Variant = order.get("target")
	if not is_instance_valid(target_node) or not (target_node as Building).is_alive():
		_complete_current_order()
		return
	var building := target_node as Building
	var size := building.data.size if building.data != null else Vector3(8, 4, 8)
	var aim_point := building.global_position + Vector3.UP * minf(size.y * 0.5, 2.0)
	var offset := building.global_position - u.global_position
	var distance := Vector2(offset.x, offset.z).length() - maxf(size.x, size.z) * 0.5
	var in_range := distance <= get_engage_range() * 0.7 and _has_line_of_sight_to(building, aim_point)
	if has_indirect_weapon():
		in_range = distance <= u.weapon.data.max_range * 0.85 and distance >= u.weapon.data.min_range
	if in_range:
		u.move_direction = Vector3.ZERO
		u.wants_sprint = false
		var eye := u.get_eye_position()
		var flat := Vector3(aim_point.x - eye.x, 0.0, aim_point.z - eye.z)
		u.look_direction = flat
		u.snap_look = false
		u.aim_pitch = _pitch_to_point(eye, aim_point)
		var aligned := TargetSelection.yaw_error_degrees(u.get_aim_direction(), flat) <= facing_tolerance_degrees
		u.wants_fire = aligned and (u.weapon == null or u.weapon.state.ammo > 0)
		_reset_stuck_check()
		return
	u.wants_fire = false
	var next_point := building.global_position
	var agent := _get_agent()
	if agent != null and not agent.is_navigation_finished():
		next_point = agent.get_next_path_position()
	var direction := next_point - u.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		u.move_direction = Vector3.ZERO
		return
	direction = direction.normalized()
	u.move_direction = direction
	u.look_direction = direction


## Gezielter Angriff: das befohlene Ziel verfolgen und beschießen, bis es zerstört ist.
func _process_attack_order(delta: float, order: Dictionary) -> void:
	var u := unit as Unit
	var node: Variant = order.get("target")
	if not _is_attackable(node):
		_continue_with_next_target()
		return
	if node is Building:
		target = null
		_process_attack_building(order)
		_set_state(State.ATTACK if u.wants_fire or u.move_direction.length_squared() < 0.01 else State.MOVE)
		return
	var enemy := node as Unit
	var distance := u.global_position.distance_to(enemy.global_position)
	if distance <= get_engage_range() and _can_engage(enemy):
		if target != enemy:
			target = enemy
			_reaction_left = u.data.reaction_time
			_roll_aim_offset()
		_set_state(State.ATTACK)
		_reset_stuck_check()
		_process_attack(delta)
		if u.data != null and u.data.is_aircraft:
			u.vertical_input = 0.0
		return
	# Außer Reichweite oder ohne Sicht: hinterher.
	target = null
	u.wants_fire = false
	_set_state(State.MOVE)
	if _update_stuck(delta):
		return
	var agent := _get_agent()
	var goal: Vector3 = order.get("goal", enemy.global_position)
	if agent != null and goal.distance_to(enemy.global_position) > 3.0:
		agent.target_position = enemy.global_position
		order["goal"] = enemy.global_position
	_drive_towards(enemy.global_position)


## Lebt das Ziel noch und ist es ein Feind?
func _is_attackable(node: Variant) -> bool:
	if not is_instance_valid(node):
		return false
	var u := unit as Unit
	if node is Unit:
		return (node as Unit).is_alive() and u.is_enemy_of(node as Unit)
	if node is Building:
		return (node as Building).is_alive() and u.is_enemy_of_team((node as Building).team)
	return false


## Ziel zerstört: selbstständig das nächste Ziel in Sichtweite angreifen, sonst Befehl beenden.
func _continue_with_next_target() -> void:
	target = null
	var next := pick_next_target()
	if next == null:
		_complete_current_order()
		return
	_orders[0] = {"type": "attack", "target": next}
	_begin_order(_orders[0])


## Nächstes Ziel nach einem zerstörten: die nächste feindliche Einheit in Sichtweite, gegen die die Waffe
## wirkt; gibt es keine, das nächste feindliche Gebäude in Sichtweite. null = nichts in Sicht.
func pick_next_target() -> Node3D:
	var u := unit as Unit
	if u == null or u.weapon == null or not u.is_inside_tree():
		return null
	var sight := u.data.sight_range
	var best: Node3D = null
	var best_distance := INF
	for node in u.get_tree().get_nodes_in_group("units"):
		var other := node as Unit
		if other == null or other == u or not other.is_alive() or not u.is_enemy_of(other) or not can_damage(other):
			continue
		var distance := u.global_position.distance_to(other.global_position)
		if distance <= sight and distance < best_distance:
			best = other
			best_distance = distance
	if best != null:
		return best
	for node in u.get_tree().get_nodes_in_group("buildings"):
		var building := node as Building
		if building == null or not building.is_alive() or not u.is_enemy_of_team(building.team) \
				or not can_damage(building):
			continue
		var size := building.data.size if building.data != null else Vector3(8, 4, 8)
		var distance := u.global_position.distance_to(building.global_position) - maxf(size.x, size.z) * 0.5
		if distance <= sight and distance < best_distance:
			best = building
			best_distance = distance
	return best


func _process_fire_at(order: Dictionary) -> void:
	var u := unit as Unit
	if u.weapon == null:
		_complete_current_order()
		return
	var point: Vector3 = order["target"]
	var weapon_data := u.weapon.data
	var offset := point - u.global_position
	var distance := Vector2(offset.x, offset.z).length()
	var flat := Vector3(offset.x, 0.0, offset.z)
	u.wants_sprint = false
	if distance > weapon_data.max_range * 0.95:
		u.wants_fire = false
		_drive_towards(point)
		return
	if distance < weapon_data.min_range and flat.length_squared() > 0.0001:
		# Zu nah: zurücksetzen, Turm bleibt zum Ziel gerichtet.
		u.wants_fire = false
		u.move_direction = -flat.normalized()
		u.look_direction = flat
		return
	u.move_direction = Vector3.ZERO
	_reset_stuck_check()
	var eye := u.get_eye_position()
	var aim_flat := Vector3(point.x - eye.x, 0.0, point.z - eye.z)
	u.look_direction = aim_flat
	u.snap_look = false
	u.aim_pitch = _pitch_to_point(eye, point)
	# Abgegebene Schüsse zählen (Munition sinkt; Nachladen zählt nicht).
	var ammo := u.weapon.state.ammo
	var last_ammo: int = order.get("last_ammo", ammo)
	if ammo < last_ammo:
		order["shots_fired"] = int(order.get("shots_fired", 0)) + last_ammo - ammo
	order["last_ammo"] = ammo
	var shots: int = order.get("shots", 0)
	if shots > 0 and int(order.get("shots_fired", 0)) >= shots:
		u.wants_fire = false
		_complete_current_order()
		return
	var aligned := TargetSelection.yaw_error_degrees(u.get_aim_direction(), aim_flat) <= facing_tolerance_degrees
	u.wants_fire = aligned and ammo > 0


## Fährt über das Navmesh (falls vorhanden) in Richtung `point`.
func _drive_towards(point: Vector3) -> void:
	var u := unit as Unit
	var next_point := point
	var agent := _get_agent()
	if agent != null and not agent.is_navigation_finished():
		var candidate := agent.get_next_path_position()
		if Vector2(candidate.x - u.global_position.x, candidate.z - u.global_position.z).length() > 0.01:
			next_point = candidate
	var direction := next_point - u.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		u.move_direction = Vector3.ZERO
		return
	direction = _steer(direction.normalized())
	u.move_direction = direction
	u.look_direction = direction


## Bis zu diesem Restweg (m) gilt ein Bewegungsziel als erreicht, wenn die Einheit im Gedränge feststeckt.
func crowd_arrive_distance() -> float:
	return footprint_radius() * 2.0 + 2.5


## Radius der Einheit am Boden (m), aus ihrem NavigationAgent3D. Fahrzeuge sind länger als breit; für Abstand
## und Formation zählt bei ihnen mindestens `VEHICLE_FOOTPRINT`.
func footprint_radius() -> float:
	var agent := _get_agent()
	var radius := agent.radius if agent != null else 0.5
	var u := unit as Unit
	if u != null and u.data != null and u.data.is_vehicle and not u.data.is_aircraft:
		radius = maxf(radius, VEHICLE_FOOTPRINT)
	return radius


## Nächster erreichbarer Punkt auf dem Navmesh dieser Einheit (z. B. für Formationsplätze im Wasser, auf
## Hindernissen oder an zu steilen Hängen). Ohne Navmesh unverändert.
func reachable_point(point: Vector3) -> Vector3:
	var agent := _get_agent()
	if agent == null or not agent.is_inside_tree():
		return point
	var map := agent.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	var closest := NavigationServer3D.map_get_closest_point(map, point)
	return point if closest.is_zero_approx() and not point.is_zero_approx() else closest


## Fährt diese Einheit gerade (Bewegungsbefehl ohne Kampf)?
func is_moving() -> bool:
	return state == State.MOVE


## Steht direkt vor dieser Einheit ein schon angekommenes Mitglied derselben Gruppe?
func _blocked_by_settled_member(group: MoveGroup) -> bool:
	if group == null:
		return false
	var u := unit as Unit
	for other in _neighbors:
		if not is_instance_valid(other) or not group.members.has(other):
			continue
		var ai := other.ai_controller as AIController
		if ai == null or not ai.is_idle():
			continue
		var gap := Vector2(other.global_position.x - u.global_position.x,
			other.global_position.z - u.global_position.z).length()
		if gap <= footprint_radius() + ai.footprint_radius() + 1.5:
			return true
	return false


## Erneuert die Liste naher Bodeneinheiten (für das Ausweichen).
func _refresh_neighbors() -> void:
	_neighbors.clear()
	var u := unit as Unit
	if u == null or not u.is_inside_tree() or not _uses_separation():
		return
	var range_sq := neighbor_range * neighbor_range
	for node in u.get_tree().get_nodes_in_group("units"):
		var other := node as Unit
		if other == null or other == u or not other.is_alive() or (other.data != null and other.data.is_aircraft):
			continue
		if other.global_position.distance_squared_to(u.global_position) <= range_sq:
			_neighbors.append(other)


## Weicht diese Einheit Nachbarn aus? (Bodeneinheiten, keine Bauwerke, keine Flugzeuge.)
func _uses_separation() -> bool:
	var u := unit as Unit
	return u != null and u.data != null and not u.data.is_aircraft and not u.is_structure()


## Abstoßung von den aktuellen Nachbarn (Positionen live, Liste gepuffert).
## vehicle_margin: zusätzlicher Abstand zu fahrenden Fahrzeugen (wartende Einheiten machen ihnen Platz).
## only_moving_vehicles: nur fahrende Fahrzeuge zählen (wartende Fahrzeuge weichen nur ihnen aus).
func _separation_push(margin: float = GroupSteering.SEPARATION_MARGIN, vehicle_margin: float = 0.0,
		only_moving_vehicles: bool = false) -> Vector3:
	var u := unit as Unit
	if _neighbors.is_empty() or not _uses_separation():
		return Vector3.ZERO
	var positions: Array = []
	var radii: Array = []
	for other in _neighbors:
		if not is_instance_valid(other) or not other.is_alive():
			continue
		var ai := other.ai_controller as AIController
		var moving_vehicle := ai != null and ai.is_moving() and other.data != null and other.data.is_vehicle
		if only_moving_vehicles and not moving_vehicle:
			continue
		var radius := ai.footprint_radius() if ai != null else 0.5
		if moving_vehicle:
			radius += vehicle_margin
		positions.append(other.global_position)
		radii.append(radius)
	return GroupSteering.separation(u.global_position, footprint_radius(), positions, radii, margin)


## Wegrichtung mit seitlichem Ausweichen vor Nachbarn. Nahe an einer Pfadecke (meist an Hindernissen, Brücken- und
## Rampenkanten) und kurz nach dem Festsitzen wird nicht ausgewichen, sonst drückt die Gruppe Einzelne gegen die Kante.
func _steer(direction: Vector3) -> Vector3:
	if separation_strength <= 0.0 or _separation_pause_left > 0.0:
		return direction
	var strength := separation_strength
	var agent := _get_agent()
	if agent != null and not agent.is_navigation_finished():
		var corner := agent.get_next_path_position()
		var to_corner := Vector2(corner.x - unit.global_position.x, corner.z - unit.global_position.z).length()
		var is_last := agent.get_current_navigation_path_index() >= agent.get_current_navigation_path().size() - 1
		if not is_last:
			strength *= clampf((to_corner - 0.5) / CORNER_CLEARANCE, 0.0, 1.0)
	if strength <= 0.0:
		return direction
	var push := _separation_push()
	if push.length_squared() < 0.0001:
		return direction
	return _keep_on_navmesh(GroupSteering.blend(direction, push, strength), direction)


## Gibt `steered` zurück, solange der Schritt in diese Richtung auf dem Navmesh bleibt, sonst `fallback`.
## Verhindert, dass Ausweichen Einheiten von Molen, Brücken oder Kanten ins Wasser oder in die Tiefe schiebt.
func _keep_on_navmesh(steered: Vector3, fallback: Vector3) -> Vector3:
	var agent := _get_agent()
	if agent == null or not agent.is_inside_tree():
		return steered
	var map := agent.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return steered
	var probe := unit.global_position + Vector3(steered.x, 0.0, steered.z).normalized() * NAVMESH_PROBE
	var closest := NavigationServer3D.map_get_closest_point(map, probe)
	var off := Vector2(closest.x - probe.x, closest.z - probe.z).length()
	return steered if off <= NAVMESH_TOLERANCE else fallback


## Freie Sicht auf ein Gebäude (Raycast trifft das Gebäude oder nichts)?
func _has_line_of_sight_to(building: Building, aim_point: Vector3) -> bool:
	var u := unit as Unit
	if not u.is_inside_tree():
		return false
	var query := PhysicsRayQueryParameters3D.create(u.get_eye_position(), aim_point)
	query.exclude = [u.get_rid()]
	var result := u.get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result["collider"] == building


func _idle() -> void:
	var u := unit as Unit
	u.move_direction = Vector3.ZERO
	u.wants_sprint = false
	# Wartende Einheiten machen Platz: Soldaten jedem, der sie bedrängt, Fahrzeuge nur fahrenden Fahrzeugen.
	if u.data != null and _uses_separation():
		var push := _separation_push(0.1, YIELD_TO_VEHICLES, u.data.is_vehicle)
		if push.length_squared() > 0.01:
			var step := push.limit_length(0.6)
			if u.data.is_vehicle:
				step = push.normalized() * 0.4
			u.move_direction = _keep_on_navmesh(step, Vector3.ZERO)
	# Flugzeuge können nicht anhalten: Warteschleife fliegen.
	if u.data != null and u.data.min_speed > 0.0:
		u.look_direction = JetMath.orbit_direction(u.global_position, _loiter_point, loiter_radius)
		u.snap_look = false
	# Kampfpause nutzen: halb leeres Magazin nachladen.
	if u.weapon != null and u.weapon.state.ammo * 2 < u.weapon.data.magazine_size:
		u.wants_reload = true


func _get_agent() -> NavigationAgent3D:
	if unit == null:
		return null
	return unit.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
