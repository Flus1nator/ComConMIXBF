class_name Unit
extends CharacterBody3D
## Basisklasse aller Bodeneinheiten.
##
## Architekturregeln 1 und 4: Die Einheit enthält KEINEN Eingabe- und KEINEN
## KI-Code. Controller setzen nur Absichten (Intents); die Einheit führt sie im
## Physik-Schritt aus. KI und Spieler haben dadurch dieselben Möglichkeiten.

## Die Einheit ist gestorben (nach dem Signal wird sie entfernt).
signal unit_died(unit: Unit)

## Gradzahl pro Sekunde, mit der die Kamera beim Zielen zoomt.
const AIM_ZOOM_SPEED := 240.0

@export var data: UnitData
@export var team: Teams.Team = Teams.Team.BLUE

## --- Intents (werden von Controllern gesetzt) ---
## Gewünschte Bewegungsrichtung in Weltkoordinaten (y wird ignoriert, Länge ≤ 1).
var move_direction: Vector3 = Vector3.ZERO
## Gewünschte Blickrichtung in Weltkoordinaten (ZERO = keine Änderung).
var look_direction: Vector3 = Vector3.ZERO
var wants_sprint: bool = false
var wants_jump: bool = false
## true = Blickrichtung sofort übernehmen (Maus), false = mit turn_speed drehen (KI).
var snap_look: bool = false
## Neigung des Kopfes in Bogenmaß (Zielen nach oben/unten).
var aim_pitch: float = 0.0
## Abzug gedrückt halten (Dauerfeuer bei automatischen Waffen).
var wants_fire: bool = false
## Einmalig nachladen (wird nach Ausführung zurückgesetzt).
var wants_reload: bool = false
## Zielen (Zoom der Ego-/Turmkamera).
var wants_aim: bool = false
## Steigen (+1) oder Sinken (-1), nur für Luftfahrzeuge.
var vertical_input: float = 0.0

## Von der Auswahl in der Kommandoansicht gesetzt (nur Darstellung).
var is_selected: bool = false
## Box des eingesetzten Modells im Raum der Einheit (leer ohne Modell).
var model_aabb: AABB
## Transformation des Modells unter dem Knoten „Model“ (für Zusatzteile wie Rotoren).
var model_transform: Transform3D
## Tempofaktor durch Untergrund (z. B. 0.5 beim Waten durch Wasser), gesetzt von `WaterBody`.
var terrain_speed_factor: float = 1.0

@onready var health: HealthComponent = $HealthComponent
@onready var head: Marker3D = $Head
## KI-Steuerung (optional). Ist beim Start aktiv; der ModeManager tauscht sie beim
## Übernehmen gegen die Spielersteuerung (AP 1.10).
@onready var ai_controller: UnitController = get_node_or_null("AIController")
## Waffe (optional).
@onready var weapon: WeaponComponent = get_node_or_null("Head/Weapon")

## Lebensbalken und roter Zielkreis (nur Darstellung, in _ready angelegt).
var status_markers: StatusMarkers

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _default_fov: float = 0.0


func _ready() -> void:
	if data == null:
		data = UnitData.new()
	health.setup(data.max_health)
	health.died.connect(_on_died)
	add_to_group("units")
	add_to_group("team_%d" % team)
	if data.is_vehicle and not data.is_aircraft:
		# Bodenfahrzeuge prallen an Wassersperren ab, Soldaten waten hindurch.
		set_collision_mask_value(WaterBody.VEHICLE_BLOCKER_LAYER, true)
	_apply_model()
	_apply_team_color()
	_create_status_markers()
	_create_sound_components()
	_create_visual_components()
	if ai_controller != null:
		ai_controller.activate(self)


func _physics_process(delta: float) -> void:
	velocity = compute_velocity(velocity, delta, is_on_floor())
	_apply_look(delta)
	_apply_aim(delta)
	wants_jump = false
	move_with_step()
	_apply_weapon_intents()


## Bewegt den Körper wie `move_and_slide()`, steigt aber über niedrige Kanten (bis `UnitData.step_height`).
## Die Wegfindung verbindet Stufen bis `agent_max_climb`; ohne diesen Schritt bliebe die Physik dort hängen.
## Nur Hindernisse mit fast senkrechter Fläche zählen als Kante, Hänge laufen normal über move_and_slide.
func move_with_step() -> void:
	var stepped := false
	var step := data.step_height if data != null else 0.0
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if step > 0.0 and is_on_floor() and horizontal.length_squared() > 0.04:
		var motion := horizontal * get_physics_process_delta_time()
		var probe := motion.normalized() * maxf(motion.length(), 0.3)
		var hit := KinematicCollision3D.new()
		if test_move(global_transform, probe, hit) and StepMath.is_ledge(hit.get_normal()):
			var up := Vector3.UP * step
			if not test_move(global_transform, up) and not test_move(global_transform.translated(up), probe):
				# Hochsetzen und die Prüfstrecke vorrücken, sonst landet der Körper bei geringem Tempo wieder unten.
				global_position += up + probe
				stepped = true
	move_and_slide()
	if stepped:
		move_and_collide(Vector3.DOWN * (step + 0.1))


## Kann ein Controller (Spieler oder KI) die Einheit steuern? Leere Fahrzeuge nicht.
func has_operator() -> bool:
	return true


## Darf der Spieler die Einheit übernehmen?
func can_be_possessed() -> bool:
	return is_alive() and not is_queued_for_deletion() and has_operator()


## Berechnet die neue Geschwindigkeit aus den Intents (ohne Seiteneffekte, testbar).
func compute_velocity(current: Vector3, delta: float, on_floor: bool) -> Vector3:
	var result := current
	if not on_floor:
		result.y -= _gravity * delta
	elif wants_jump and data.jump_velocity > 0.0:
		result.y = data.jump_velocity

	var flat := Vector3(move_direction.x, 0.0, move_direction.z).limit_length(1.0)
	var speed := data.move_speed * terrain_speed_factor * (data.sprint_multiplier if wants_sprint else 1.0)
	var target := flat * speed
	var horizontal := Vector3(result.x, 0.0, result.z).move_toward(target, data.acceleration * delta)
	result.x = horizontal.x
	result.z = horizontal.z
	return result


## Setzt alle Intents zurück (z. B. beim Controllerwechsel).
func clear_intents() -> void:
	move_direction = Vector3.ZERO
	look_direction = Vector3.ZERO
	wants_sprint = false
	wants_jump = false
	snap_look = false
	aim_pitch = 0.0
	wants_fire = false
	wants_reload = false
	wants_aim = false
	vertical_input = 0.0


## Schaden über die HealthComponent (Kurzform für Waffen).
func take_damage(amount: float, source: Node = null) -> float:
	return health.take_damage(amount, source)


## Setzt die Navigationskarte der Wegfindung (Fahrzeuge nutzen eine eigene, siehe GameMap).
func set_navigation_map(map: RID) -> void:
	var agent := get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	if agent != null and map.is_valid():
		agent.set_navigation_map(map)


## Höhe über Grund in Metern (Bodeneinheiten: 0).
func get_altitude() -> float:
	return 0.0


## Stationäre Verteidigung (bewegt sich nie, nimmt keine Marschbefehle an)?
func is_structure() -> bool:
	return data != null and data.is_structure


func is_alive() -> bool:
	return not health.is_dead()


func is_enemy_of(other: Unit) -> bool:
	return other != null and Teams.are_enemies(team, other.team)


func is_enemy_of_team(other_team: Teams.Team) -> bool:
	return Teams.are_enemies(team, other_team)


## Zeigt oder versteckt den Auswahlring und den Lebensbalken.
func set_selected(value: bool) -> void:
	is_selected = value
	var ring := get_node_or_null("SelectionRing") as Node3D
	if ring != null:
		ring.visible = value
	if status_markers != null:
		status_markers.show_health(value)


## Roter Kreis am Boden: die Einheit wird gerade angegriffen (gesetzt von der Kommando-UI).
func set_targeted(value: bool) -> void:
	if status_markers != null:
		status_markers.set_targeted(value)


func _create_status_markers() -> void:
	var radius := 0.9
	var ring := get_node_or_null("SelectionRing") as MeshInstance3D
	if ring != null and ring.mesh is TorusMesh:
		radius = (ring.mesh as TorusMesh).outer_radius
	status_markers = StatusMarkers.new()
	status_markers.name = "StatusMarkers"
	add_child(status_markers)
	status_markers.setup(health, clampf(radius * 1.6, 1.2, 4.0), head.position.y + 1.0, radius)


## Kamera für die Ego-Perspektive (oder null).
func get_first_person_camera() -> Camera3D:
	return get_node_or_null("Head/FirstPersonCamera") as Camera3D


## Weltposition der Augen (Kamera im Direktmodus, Sichtprüfung der KI).
func get_eye_position() -> Vector3:
	return head.global_position


## Zielrichtung (Blickrichtung des Kopfes) in Weltkoordinaten.
func get_aim_direction() -> Vector3:
	return -head.global_basis.z


func _apply_weapon_intents() -> void:
	if weapon == null:
		wants_reload = false
		return
	if wants_reload:
		weapon.reload()
		wants_reload = false
	if wants_fire:
		weapon.try_fire(get_eye_position(), get_aim_direction(), self, spread_factor())
		if not weapon.data.automatic:
			wants_fire = false


## Faktor auf die Waffenstreuung: Zielen mit Zoom (wants_aim) macht die Waffe genauer.
func spread_factor() -> float:
	if weapon == null or weapon.data == null or not wants_aim or data.aim_fov <= 0.0:
		return 1.0
	return weapon.data.aim_spread_factor


## Aktuelle Streuung der Waffe in Grad (für das Fadenkreuz).
func current_spread_degrees() -> float:
	if weapon == null or weapon.data == null:
		return 0.0
	return weapon.data.spread_degrees * spread_factor()


## Verhältnis aktuelles / normales Sichtfeld der Ego-Kamera (1 = kein Zoom). Für die Mausempfindlichkeit.
func get_zoom_ratio() -> float:
	var camera := get_first_person_camera()
	if camera == null or _default_fov <= 0.0:
		return 1.0
	return clampf(camera.fov / _default_fov, 0.05, 1.0)


## Zoomt die Kamera beim Zielen auf data.aim_fov.
func _apply_aim(delta: float) -> void:
	var camera := get_first_person_camera()
	if camera == null or data.aim_fov <= 0.0:
		return
	if _default_fov <= 0.0:
		_default_fov = camera.fov
	var target := data.aim_fov if wants_aim else _default_fov
	camera.fov = move_toward(camera.fov, target, AIM_ZOOM_SPEED * delta)


func _apply_look(delta: float) -> void:
	head.rotation.x = aim_pitch
	var flat := Vector3(look_direction.x, 0.0, look_direction.z)
	if flat.length_squared() < 0.0001:
		return
	var target_yaw := atan2(-flat.x, -flat.z)
	if snap_look:
		rotation.y = target_yaw
		return
	var max_step := deg_to_rad(data.turn_speed) * delta
	rotation.y = rotate_toward(rotation.y, target_yaw, max_step)


func _apply_team_color() -> void:
	var body := get_node_or_null("Body") as MeshInstance3D
	if body == null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Teams.model_tint(team)
	body.material_override = material


func _on_died() -> void:
	if ai_controller != null and ai_controller.is_active():
		ai_controller.deactivate()
	clear_intents()
	unit_died.emit(self)
	if has_node("/root/GameEvents"):
		GameEvents.unit_died.emit(self)
	if data.is_vehicle and is_inside_tree() and get_parent() != null:
		Wreck.from_unit(self, get_parent())
	queue_free()


## Motorgeräusch für Fahrzeuge, Schritte für Soldaten (reine Darstellung, AP 4.13).
func _create_sound_components() -> void:
	if data.engine_sound != &"":
		var engine := EngineSound.new()
		engine.name = "EngineSound"
		engine.sound_id = data.engine_sound
		engine.top_speed = data.move_speed
		add_child(engine)
	elif not data.is_vehicle and not data.is_structure:
		var steps := Footsteps.new()
		steps.name = "Footsteps"
		add_child(steps)


## Schadensstufen und Fahrstaub (reine Darstellung, AP 4.8).
func _create_visual_components() -> void:
	if data.is_vehicle or data.is_structure:
		var stages := DamageStages.new()
		stages.name = "DamageStages"
		stages.object_size = 2.5 if data.is_structure else 3.5
		stages.position.y = 1.5
		add_child(stages)
		stages.watch(health)
	if data.is_vehicle and not data.is_aircraft and not data.is_structure:
		var dust := VehicleDust.new()
		dust.name = "VehicleDust"
		dust.position = Vector3(0.0, 0.2, 2.6)
		add_child(dust)


## Hat die Einheit ein echtes Modell statt der Platzhaltergrafik?
func has_model() -> bool:
	return get_node_or_null("Model") != null


## Setzt das Modell aus UnitData ein und blendet die Platzhalter aus (reine Darstellung, AP 4.7–4.9).
func _apply_model() -> void:
	if data.model_scene == null:
		return
	var model := data.model_scene.instantiate() as Node3D
	if model == null:
		return
	for mesh in ModelFitter.meshes_under(self):
		if mesh.name != &"SelectionRing":
			mesh.visible = false
	model_aabb = ModelFitter.attach(self, model, data.model_length, data.model_yaw_degrees, data.model_fit_height)
	model_transform = model.transform
	ModelFitter.apply_team_overlay(model, Teams.model_tint(team), 0.3)
	if data.model_turret_split > 0.0:
		_split_turret(model)
	if not data.is_vehicle and not data.is_structure:
		var animator := ModelAnimator.new()
		animator.name = "ModelAnimator"
		add_child(animator)


## Hängt die oberen Modellteile (Turm, Rohr) an „Head“, damit sie mit dem Turm drehen.
func _split_turret(model: Node3D) -> void:
	var head := get_node_or_null("Head") as Node3D
	if head == null:
		return
	var split_y := model_aabb.position.y + model_aabb.size.y * data.model_turret_split
	var turret_parts: Array[MeshInstance3D] = []
	var turret_box := AABB()
	for mesh in ModelFitter.meshes_under(model):
		var box := global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		if box.get_center().y > split_y:
			turret_box = box if turret_parts.is_empty() else turret_box.merge(box)
			turret_parts.append(mesh)
	if turret_parts.is_empty():
		return
	# Drehpunkt des Turms in die Mitte der Turmteile.
	var pivot := turret_box.get_center()
	head.position = Vector3(pivot.x, head.position.y, pivot.z)
	for mesh in turret_parts:
		var keep := mesh.global_transform
		mesh.get_parent().remove_child(mesh)
		head.add_child(mesh)
		mesh.global_transform = keep
