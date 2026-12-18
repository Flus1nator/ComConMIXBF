class_name Unit
extends CharacterBody3D
## Basisklasse aller Bodeneinheiten.
##
## Architekturregeln 1 und 4: Die Einheit enthält KEINEN Eingabe- und KEINEN
## KI-Code. Controller setzen nur Absichten (Intents); die Einheit führt sie im
## Physik-Schritt aus. KI und Spieler haben dadurch dieselben Möglichkeiten.

## Die Einheit ist gestorben (nach dem Signal wird sie entfernt).
signal unit_died(unit: Unit)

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

## Von der Auswahl in der Kommandoansicht gesetzt (nur Darstellung).
var is_selected: bool = false

@onready var health: HealthComponent = $HealthComponent
@onready var head: Marker3D = $Head
## KI-Steuerung (optional). Ist beim Start aktiv; der ModeManager tauscht sie beim
## Übernehmen gegen die Spielersteuerung (AP 1.10).
@onready var ai_controller: UnitController = get_node_or_null("AIController")
## Waffe (optional).
@onready var weapon: WeaponComponent = get_node_or_null("Head/Weapon")

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	if data == null:
		data = UnitData.new()
	health.setup(data.max_health)
	health.died.connect(_on_died)
	add_to_group("units")
	add_to_group("team_%d" % team)
	_apply_team_color()
	if ai_controller != null:
		ai_controller.activate(self)


func _physics_process(delta: float) -> void:
	velocity = compute_velocity(velocity, delta, is_on_floor())
	_apply_look(delta)
	wants_jump = false
	move_and_slide()
	_apply_weapon_intents()


## Berechnet die neue Geschwindigkeit aus den Intents (ohne Seiteneffekte, testbar).
func compute_velocity(current: Vector3, delta: float, on_floor: bool) -> Vector3:
	var result := current
	if not on_floor:
		result.y -= _gravity * delta
	elif wants_jump and data.jump_velocity > 0.0:
		result.y = data.jump_velocity

	var flat := Vector3(move_direction.x, 0.0, move_direction.z).limit_length(1.0)
	var speed := data.move_speed * (data.sprint_multiplier if wants_sprint else 1.0)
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


## Schaden über die HealthComponent (Kurzform für Waffen).
func take_damage(amount: float, source: Node = null) -> float:
	return health.take_damage(amount, source)


func is_alive() -> bool:
	return not health.is_dead()


func is_enemy_of(other: Unit) -> bool:
	return other != null and Teams.are_enemies(team, other.team)


## Zeigt oder versteckt den Auswahlring.
func set_selected(value: bool) -> void:
	is_selected = value
	var ring := get_node_or_null("SelectionRing") as Node3D
	if ring != null:
		ring.visible = value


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
		weapon.try_fire(get_eye_position(), get_aim_direction(), self)
		if not weapon.data.automatic:
			wants_fire = false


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
	material.albedo_color = Teams.color_of(team)
	body.material_override = material


func _on_died() -> void:
	if ai_controller != null and ai_controller.is_active():
		ai_controller.deactivate()
	clear_intents()
	unit_died.emit(self)
	if has_node("/root/GameEvents"):
		GameEvents.unit_died.emit(self)
	queue_free()
