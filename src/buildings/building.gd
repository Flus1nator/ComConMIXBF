class_name Building
extends StaticBody3D
## Basis aller Gebäude: Team, Leben, Platzhalter-Darstellung aus BuildingData.
## Enthält wie Einheiten keinen Eingabe- und keinen KI-Code.

## Das Gebäude wurde zerstört (vor dem Entfernen).
signal destroyed(building: Building)
## Der Bau ist abgeschlossen.
signal construction_finished(building: Building)

@export var data: BuildingData
@export var team: Teams.Team = Teams.Team.BLUE

const CONSTRUCTION_START_HEALTH := 0.1
## Höchstens so viele Soldaten bauen gleichzeitig ab (BuildingData.dismantle_time).
const MAX_DISMANTLERS := 3
## Abstand (m) um die Grundfläche, in dem feindliche Soldaten abbauen.
const DISMANTLE_REACH := 2.0

var health: HealthComponent
## Lebensbalken und roter Zielkreis (nur Darstellung, in _ready angelegt).
var status_markers: StatusMarkers
var is_selected: bool = false
## Verbleibende Bauzeit in Sekunden (0 = fertig).
var construction_left: float = 0.0


func _ready() -> void:
	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	health.setup(data.max_health if data != null else 1000.0)
	health.died.connect(_on_died)
	add_to_group("buildings")
	add_to_group("team_%d" % team)
	_build_placeholder()
	_create_status_markers()
	_create_damage_stages()


func _physics_process(delta: float) -> void:
	if construction_left > 0.0:
		advance_construction(delta)
	elif data != null and data.dismantle_time > 0.0:
		dismantle(delta, count_dismantlers())


## Abbauschaden in `delta` Sekunden: `workers` Soldaten (höchstens MAX_DISMANTLERS) brauchen zusammen
## `dismantle_time` / workers Sekunden für das volle Leben.
static func dismantle_damage(max_health: float, dismantle_time: float, workers: int, delta: float) -> float:
	if dismantle_time <= 0.0 or workers <= 0 or delta <= 0.0:
		return 0.0
	return max_health / dismantle_time * mini(workers, MAX_DISMANTLERS) * delta


## Baut `delta` Sekunden mit `workers` Soldaten ab (Schaden ohne Waffe, wirkt auch auf explosive_only).
func dismantle(delta: float, workers: int) -> void:
	if data == null or not is_alive():
		return
	var amount := dismantle_damage(health.max_health, data.dismantle_time, workers, delta)
	if amount > 0.0:
		take_damage(amount)


## Lebende feindliche Soldaten (keine Fahrzeuge, keine Bauwerke) direkt an der Grundfläche.
func count_dismantlers() -> int:
	if data == null or not is_inside_tree():
		return 0
	var half := data.size * 0.5
	var count := 0
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit == null or not unit.is_alive() or unit.data == null or unit.data.is_vehicle or unit.is_structure():
			continue
		if not Teams.are_enemies(team, unit.team):
			continue
		var local := to_local(unit.global_position)
		if absf(local.x) <= half.x + DISMANTLE_REACH and absf(local.z) <= half.z + DISMANTLE_REACH \
				and absf(local.y) < 4.0:
			count += 1
	return count


## Startet den Bau: Gebäude beginnt mit 10 % Leben und wächst in `data.build_time` Sekunden.
## Muss nach dem Einfügen in den Baum aufgerufen werden.
func start_construction() -> void:
	var build_time := data.build_time if data != null else 0.0
	if build_time <= 0.0:
		return
	construction_left = build_time
	health.current_health = health.max_health * CONSTRUCTION_START_HEALTH
	health.health_changed.emit(health.current_health, health.max_health)
	_update_construction_visual()


## Baut `delta` Sekunden weiter (Leben wächst mit).
func advance_construction(delta: float) -> void:
	if construction_left <= 0.0 or not is_alive():
		return
	var step := minf(delta, construction_left)
	construction_left -= step
	health.heal(health.max_health * (1.0 - CONSTRUCTION_START_HEALTH) * step / data.build_time)
	_update_construction_visual()
	if construction_left <= 0.0:
		construction_left = 0.0
		print("[Building] %s (%s) fertig gebaut" % [get_display_name(), Teams.name_of(team)])
		construction_finished.emit(self)


func is_complete() -> bool:
	return construction_left <= 0.0


## Baufortschritt 0..1 (1 = fertig).
func construction_ratio() -> float:
	if data == null or data.build_time <= 0.0:
		return 1.0
	return clampf(1.0 - construction_left / data.build_time, 0.0, 1.0)


## Wendet Schaden an; gibt den tatsächlich abgezogenen Wert zurück.
func take_damage(amount: float, source: Node = null) -> float:
	return health.take_damage(amount, source)


func is_alive() -> bool:
	return health != null and not health.is_dead()


## Gehört `other` (Einheit oder Gebäude) zu einem feindlichen Team?
func is_enemy_of(other: Node) -> bool:
	var other_team: Variant = other.get("team")
	return other_team != null and Teams.are_enemies(team, other_team as Teams.Team)


## Anzeigename aus den Daten.
func get_display_name() -> String:
	return data.display_name if data != null else "Gebäude"


## Produktion des Gebäudes (oder null).
func get_production() -> ProductionComponent:
	return get_node_or_null("Production") as ProductionComponent


## Markiert das Gebäude als ausgewählt (Rahmen am Boden).
func set_selected(value: bool) -> void:
	is_selected = value
	var frame := get_node_or_null("SelectionFrame") as Node3D
	if frame != null:
		frame.visible = value
	if status_markers != null:
		status_markers.show_health(value)


## Roter Kreis am Boden: das Gebäude wird gerade angegriffen (gesetzt von der Kommando-UI).
func set_targeted(value: bool) -> void:
	if status_markers != null:
		status_markers.set_targeted(value)


func _create_status_markers() -> void:
	var size := data.size if data != null else Vector3(8, 4, 8)
	status_markers = StatusMarkers.new()
	status_markers.name = "StatusMarkers"
	add_child(status_markers)
	status_markers.setup(health, clampf(size.x * 0.6, 2.0, 7.0), size.y + 1.5,
		Vector2(size.x, size.z).length() * 0.5 + 0.4)


## Fertiges Gebäude, das Einheiten herstellen kann.
func is_producer() -> bool:
	return data != null and data.is_producer and is_complete()


func _build_placeholder() -> void:
	var size := data.size if data != null else Vector3(8, 4, 8)
	if not has_node("Collision"):
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.name = "Collision"
		collision.shape = shape
		collision.position.y = size.y * 0.5
		add_child(collision)
	if not has_node("Body"):
		var mesh := BoxMesh.new()
		mesh.size = size
		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = mesh
		body.position.y = size.y * 0.5
		var material := StandardMaterial3D.new()
		material.albedo_color = Teams.color_of(team).lerp(Color(0.22, 0.22, 0.24), 0.3)
		body.material_override = material
		add_child(body)
		# Dachstreifen in Teamfarbe, damit man das Team aus der Kommandoansicht erkennt.
		var roof_mesh := BoxMesh.new()
		roof_mesh.size = Vector3(size.x * 0.9, 0.2, size.z * 0.9)
		var roof := MeshInstance3D.new()
		roof.name = "Roof"
		roof.mesh = roof_mesh
		roof.position.y = size.y + 0.1
		var roof_material := StandardMaterial3D.new()
		roof_material.albedo_color = Teams.color_of(team)
		roof.material_override = roof_material
		add_child(roof)
	if not has_node("SelectionFrame"):
		var frame_mesh := BoxMesh.new()
		frame_mesh.size = Vector3(size.x + 1.2, 0.08, size.z + 1.2)
		var frame := MeshInstance3D.new()
		frame.name = "SelectionFrame"
		frame.mesh = frame_mesh
		frame.position.y = 0.05
		var frame_material := StandardMaterial3D.new()
		frame_material.albedo_color = Color(0.4, 1.0, 0.4, 0.6)
		frame_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		frame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		frame.material_override = frame_material
		frame.visible = false
		add_child(frame)


func _update_construction_visual() -> void:
	var body := get_node_or_null("Body") as Node3D
	if body == null:
		return
	# Im Bau wächst der Körper von unten nach oben.
	var ratio := maxf(construction_ratio(), 0.1)
	var height := (data.size.y if data != null else 4.0)
	body.scale = Vector3(1, ratio, 1)
	body.position.y = height * ratio * 0.5
	var roof := get_node_or_null("Roof") as Node3D
	if roof != null:
		roof.visible = is_complete()


func _on_died() -> void:
	print("[Building] %s (%s) zerstört" % [get_display_name(), Teams.name_of(team)])
	destroyed.emit(self)
	if has_node("/root/GameEvents"):
		GameEvents.building_destroyed.emit(self)
	if is_inside_tree() and get_parent() != null:
		Wreck.rubble(get_parent(), global_transform, data.size if data != null else Vector3(6, 4, 6), get_instance_id())
	queue_free()


## Rauch und Feuer bei starkem Schaden (reine Darstellung, AP 4.10).
func _create_damage_stages() -> void:
	var stages := DamageStages.new()
	stages.name = "DamageStages"
	var footprint := data.size if data != null else Vector3(6, 4, 6)
	stages.object_size = clampf(maxf(footprint.x, footprint.z) * 0.6, 1.5, 8.0)
	stages.position.y = footprint.y * 0.8
	add_child(stages)
	stages.watch(health)
