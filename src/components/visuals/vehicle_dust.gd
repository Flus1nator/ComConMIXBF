class_name VehicleDust
extends Node3D
## Staub hinter fahrenden Bodenfahrzeugen (AP 4.8). Reine Darstellung.

const MIN_SPEED := 2.0

var _particles: CPUParticles3D
var _unit: Unit


## Staub nur ab Mindesttempo und am Boden.
static func should_emit(speed: float, on_floor: bool) -> bool:
	return on_floor and speed >= MIN_SPEED


func _ready() -> void:
	_unit = get_parent() as Unit
	_particles = CPUParticles3D.new()
	_particles.amount = 24
	_particles.lifetime = 1.8
	_particles.local_coords = false
	_particles.emitting = false
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particles.emission_box_extents = Vector3(1.4, 0.1, 0.3)
	_particles.direction = Vector3(0, 1, 1)
	_particles.spread = 30.0
	_particles.initial_velocity_min = 0.5
	_particles.initial_velocity_max = 1.5
	_particles.gravity = Vector3(0, 0.3, 0)
	_particles.scale_amount_min = 0.8
	_particles.scale_amount_max = 1.8
	_particles.color = Color(0.5, 0.43, 0.33, 0.35)
	_particles.mesh = DamageStages._quad(false)
	add_child(_particles)


func _physics_process(_delta: float) -> void:
	if _unit == null:
		return
	var speed := Vector3(_unit.velocity.x, 0.0, _unit.velocity.z).length()
	_particles.emitting = should_emit(speed, _unit.is_on_floor())
