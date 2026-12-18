class_name Projectile
extends Node3D
## Geschoss mit Flugzeit und Geschossabfall. Prüft pro Physik-Frame die Strecke per Strahl
## und meldet einen Treffer per Signal nach oben (die Waffe verrechnet den Schaden).

## Das Geschoss hat etwas getroffen (collider = null: Reichweite erschöpft, kein Treffer).
signal impacted(point: Vector3, collider: Object)

var velocity: Vector3 = Vector3.ZERO
var gravity: float = Ballistics.GRAVITY
## Verbleibende Flugstrecke in Metern.
var range_left: float = 100.0
## Körper, die der Strahl ignoriert (der Schütze).
var exclude: Array[RID] = []

var _trail: MeshInstance3D


func _ready() -> void:
	top_level = true
	_trail = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.03, 0.03, 0.8)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.95, 0.6)
	mesh.material = material
	_trail.mesh = mesh
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)


## Startet das Geschoss bei `origin` in Richtung `direction` mit `speed` m/s.
func launch(origin: Vector3, direction: Vector3, speed: float, max_range: float) -> void:
	global_position = origin
	velocity = direction.normalized() * speed
	range_left = max_range
	_face_velocity()


func _physics_process(delta: float) -> void:
	var from := global_position
	var to := Ballistics.position_at(from, velocity, gravity, delta)
	velocity = Ballistics.velocity_at(velocity, gravity, delta)
	var step := from.distance_to(to)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_finish(hit["position"], hit["collider"])
		return
	range_left -= step
	global_position = to
	_face_velocity()
	if range_left <= 0.0:
		_finish(to, null)


func _face_velocity() -> void:
	if velocity.length_squared() > 0.0001 and absf(velocity.normalized().dot(Vector3.UP)) < 0.999:
		look_at(global_position + velocity, Vector3.UP)


func _finish(point: Vector3, collider: Object) -> void:
	set_physics_process(false)
	impacted.emit(point, collider)
	queue_free()
