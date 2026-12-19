class_name DefenseStructure
extends Unit
## Stationäre Verteidigung (Schützengraben, Geschützturm): eine Einheit ohne Fahrwerk, die an ihrem
## Bauplatz bleibt. Wie jede Einheit hat sie einen AIController (verteidigt automatisch) und kann
## übernommen werden; der Kopf (Schütze bzw. Turm) dreht sich, der Körper bleibt stehen.
## Errichtet wird sie über das Baumenü des HQ (BuildingData mit Szene dieser Klasse); während des Baus
## wächst das Leben wie bei Gebäuden, sie schießt nicht und kann nicht übernommen werden.

## Der Bau ist abgeschlossen.
signal construction_finished(structure: DefenseStructure)

const CONSTRUCTION_START_HEALTH := 0.1

## Grenzen für die Neigung der Waffe (Grad).
@export_range(-60.0, 0.0) var min_pitch_degrees: float = -15.0
@export_range(0.0, 89.0) var max_pitch_degrees: float = 30.0

## Verbleibende Bauzeit in Sekunden (0 = fertig).
var construction_left: float = 0.0
var _build_time: float = 0.0


func _physics_process(delta: float) -> void:
	if construction_left > 0.0:
		advance_construction(delta)
		return
	super(delta)


## Startet den Bau: beginnt mit 10 % Leben und wächst in `build_time` Sekunden.
## Muss nach dem Einfügen in den Baum aufgerufen werden.
func start_construction(build_time: float) -> void:
	if build_time <= 0.0:
		return
	_build_time = build_time
	construction_left = build_time
	health.current_health = health.max_health * CONSTRUCTION_START_HEALTH
	health.health_changed.emit(health.current_health, health.max_health)
	clear_intents()
	_update_construction_visual()


## Baut `delta` Sekunden weiter (Leben wächst mit).
func advance_construction(delta: float) -> void:
	if construction_left <= 0.0 or not is_alive():
		return
	var step := minf(delta, construction_left)
	construction_left -= step
	health.heal(health.max_health * (1.0 - CONSTRUCTION_START_HEALTH) * step / _build_time)
	if construction_left <= 0.0:
		construction_left = 0.0
		print("[DefenseStructure] %s (%s) fertig gebaut" % [data.display_name, Teams.name_of(team)])
		construction_finished.emit(self)
	_update_construction_visual()


func is_complete() -> bool:
	return construction_left <= 0.0


## Baufortschritt 0..1 (1 = fertig).
func construction_ratio() -> float:
	if _build_time <= 0.0:
		return 1.0
	return clampf(1.0 - construction_left / _build_time, 0.0, 1.0)


## Bedient werden kann die Stellung erst, wenn sie fertig gebaut ist.
func has_operator() -> bool:
	return is_complete()


## Kopf (Schütze oder Turm) dreht zur Blickrichtung, die Waffe neigt sich in Grenzen; der Körper steht.
func _apply_look(delta: float) -> void:
	head.rotation.x = clampf(aim_pitch, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
	var flat := Vector3(look_direction.x, 0.0, look_direction.z)
	if flat.length_squared() < 0.0001:
		return
	var world_yaw := atan2(-flat.x, -flat.z)
	var speed := deg_to_rad(data.turret_turn_speed)
	if snap_look:
		speed *= 4.0
	head.rotation.y = TankMath.turret_step(head.rotation.y, rotation.y, world_yaw, speed, delta)


## Waffe in Metall mit Teamschimmer, Teamfarbe als Streifen, Sockel in Beton (keine bunten Platzhalterklötze).
func _apply_team_color() -> void:
	var team_color := Teams.color_of(team)
	var metal := MapMaterials.get_material(&"painted_metal").duplicate() as StandardMaterial3D
	metal.albedo_color = metal.albedo_color.lerp(Teams.model_tint(team), 0.3)
	for path in ["Head/Gun", "Head/Shield", "Head/Barrel"]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = metal
	var stripe := get_node_or_null("Stripe") as MeshInstance3D
	if stripe != null:
		stripe.material_override = BuildingVisuals.team_material(team_color)
	var body := get_node_or_null("Body") as MeshInstance3D
	if body != null and body.mesh is CylinderMesh:
		body.material_override = MapMaterials.get_material(&"concrete")


func _update_construction_visual() -> void:
	var body := get_node_or_null("Body") as Node3D
	if body != null:
		body.scale = Vector3(1.0, maxf(construction_ratio(), 0.1), 1.0)
	head.visible = is_complete()
