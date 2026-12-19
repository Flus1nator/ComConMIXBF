class_name Jet
extends Aircraft
## Kampfjet: fliegt immer vorwärts. look_direction = gewünschter Kurs (Wendigkeit data.turn_speed),
## aim_pitch + vertical_input = gewünschter Steigwinkel, move_direction entlang der Flugrichtung = Schub.
## Bodenschutz und Grenzen in JetMath. Ohne Eingabe- und KI-Code.

## Größter Steig-/Sinkwinkel (Grad).
const MAX_PITCH_DEGREES := 40.0
## Steigwinkel pro Einheit vertical_input (Grad).
const VERTICAL_PITCH_DEGREES := 20.0
## Schräglage bei voller Kurve (Grad, nur Darstellung).
const MAX_BANK_DEGREES := 50.0
## Unter dieser Höhe zieht der Jet von selbst hoch (m).
const MIN_ALTITUDE := 8.0

var speed: float = 0.0
var flight_pitch: float = 0.0

@onready var _body_mesh: Node3D = get_node_or_null("Body")


func _ready() -> void:
	super()
	speed = data.min_speed
	var burner := Afterburner.new()
	burner.name = "Afterburner"
	burner.top_speed = maxf(data.move_speed, 1.0)
	var body := get_node_or_null("Body") as Node3D
	(body if body != null else self).add_child(burner)
	burner.position = Vector3(0.0, 0.0, 5.1)
	if has_model():
		# Am Heck des Modells (Front zeigt nach -Z), etwas über der Unterkante.
		burner.reparent(self, false)
		burner.position = Vector3(model_aabb.get_center().x, model_aabb.position.y + model_aabb.size.y * 0.3,
			model_aabb.end.z)


func _physics_process(delta: float) -> void:
	var altitude := get_altitude()
	var forward := Vector3(0, 0, -1).rotated(Vector3.UP, rotation.y)
	var throttle := Vector3(move_direction.x, 0.0, move_direction.z).dot(forward)
	speed = JetMath.throttle_speed(speed, throttle, data.min_speed, data.move_speed, data.acceleration, delta)
	var yaw_before := rotation.y
	var flat := Vector3(look_direction.x, 0.0, look_direction.z)
	if flat.length_squared() > 0.0001:
		rotation.y = rotate_toward(rotation.y, atan2(-flat.x, -flat.z), deg_to_rad(data.turn_speed) * delta)
	var desired := aim_pitch + clampf(vertical_input, -1.0, 1.0) * deg_to_rad(VERTICAL_PITCH_DEGREES)
	var target_pitch := JetMath.safe_pitch(desired, altitude, MIN_ALTITUDE, data.max_altitude,
		deg_to_rad(MAX_PITCH_DEGREES))
	flight_pitch = rotate_toward(flight_pitch, target_pitch, deg_to_rad(data.turn_speed) * delta)
	head.rotation.x = flight_pitch
	velocity = JetMath.velocity(rotation.y, flight_pitch, speed)
	_apply_aim(delta)
	wants_jump = false
	move_and_slide()
	_apply_weapon_intents()
	if _body_mesh != null and delta > 0.0:
		var yaw_rate := wrapf(rotation.y - yaw_before, -PI, PI) / delta
		var bank := JetMath.bank(yaw_rate, deg_to_rad(data.turn_speed), deg_to_rad(MAX_BANK_DEGREES))
		_body_mesh.rotation = Vector3(flight_pitch, 0.0, lerpf(_body_mesh.rotation.z, bank, minf(1.0, 3.0 * delta)))


func _apply_team_color() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Teams.model_tint(team).lerp(Color(0.42, 0.44, 0.46), 0.3)
	for path in ["Body", "Body/Wings", "Body/Fin"]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = material
