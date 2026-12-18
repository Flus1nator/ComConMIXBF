class_name Building
extends StaticBody3D
## Basis aller Gebäude: Team, Leben, Platzhalter-Darstellung aus BuildingData.
## Enthält wie Einheiten keinen Eingabe- und keinen KI-Code.

## Das Gebäude wurde zerstört (vor dem Entfernen).
signal destroyed(building: Building)

@export var data: BuildingData
@export var team: Teams.Team = Teams.Team.BLUE

var health: HealthComponent


func _ready() -> void:
	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	health.setup(data.max_health if data != null else 1000.0)
	health.died.connect(_on_died)
	add_to_group("buildings")
	add_to_group("team_%d" % team)
	_build_placeholder()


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


func is_producer() -> bool:
	return data != null and data.is_producer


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
		material.albedo_color = Teams.color_of(team).lerp(Color(0.35, 0.35, 0.35), 0.45)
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


func _on_died() -> void:
	print("[Building] %s (%s) zerstört" % [get_display_name(), Teams.name_of(team)])
	destroyed.emit(self)
	if has_node("/root/GameEvents"):
		GameEvents.building_destroyed.emit(self)
	queue_free()
