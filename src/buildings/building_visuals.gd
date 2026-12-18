class_name BuildingVisuals
extends RefCounted
## Aussehen der Gebäude (reine Darstellung): aus einfachen Formen mit echten Oberflächen (MapMaterials) und
## Requisiten aus assets/models/props zusammengesetzt. Die Teamfarbe steckt nur in Akzenten (Fahne, Streifen,
## Tore), damit die Gebäude nicht wie bunte Platzhalterkisten wirken. Kollision und Größe kommen weiter aus
## `BuildingData.size`; der Stil aus `BuildingData.visual_style`.
##
## `build()` liefert zwei Knoten: „Body“ (wächst während des Baus) und „Roof“ (Teamakzente, erst fertig sichtbar).

const PROPS := {
	&"sandbags": "res://assets/models/props/sandbags.glb",
	&"crate": "res://assets/models/props/crate_military.glb",
	&"barrel": "res://assets/models/props/barrel.glb",
	&"jerrycan": "res://assets/models/props/jerrycan.glb",
	&"ammo_box": "res://assets/models/props/ammo_box.glb",
	&"barrier": "res://assets/models/props/concrete_barrier.glb",
}
## Farbe für Fenster, Tore und Öffnungen.
const DARK := Color(0.07, 0.08, 0.09)

static var _material_cache: Dictionary = {}


## Erzeugt Body und Roof für `style` (&"hq", &"barracks", &"factory", &"airfield"). Unbekannter Stil = schlichter
## Block mit Teamdach. Gibt [body, roof] zurück; beide sind noch nicht im Baum.
static func build(style: StringName, size: Vector3, team_color: Color) -> Array[Node3D]:
	var body := Node3D.new()
	body.name = "Body"
	var roof := Node3D.new()
	roof.name = "Roof"
	match style:
		&"hq":
			_build_hq(body, roof, size, team_color)
		&"barracks":
			_build_barracks(body, roof, size, team_color)
		&"factory":
			_build_factory(body, roof, size, team_color)
		&"airfield":
			_build_airfield(body, roof, size, team_color)
		_:
			_box(body, size, Vector3(0, size.y * 0.5, 0), MapMaterials.get_material(&"concrete"))
			_box(roof, Vector3(size.x * 0.9, 0.2, size.z * 0.9), Vector3(0, size.y + 0.1, 0), team_material(team_color))
	return [body, roof]


## Requisiten (Sandsäcke, Kisten, Fässer) rund um ein Gebäude. Braucht `parent` im Baum (Modelle werden vermessen).
static func add_props(parent: Node3D, style: StringName, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	match style:
		&"hq":
			add_sandbag_wall(parent, Vector3(-hx + 1.6, 0, -hz - 2.0), 4, 0.0)
			add_sandbag_wall(parent, Vector3(hx - 1.6, 0, -hz - 2.0), 4, 0.0)
			add_prop(parent, &"crate", 1.2, Vector3(hx + 1.2, 0, hz - 1.0), 20.0)
			add_prop(parent, &"crate", 1.2, Vector3(hx + 1.3, 0, hz - 2.5), -10.0)
			add_prop(parent, &"jerrycan", 0.5, Vector3(hx + 0.8, 0, hz - 3.6), 40.0)
		&"barracks":
			add_prop(parent, &"crate", 1.1, Vector3(-hx - 1.0, 0, -hz + 1.0), 15.0)
			add_prop(parent, &"ammo_box", 0.8, Vector3(-hx - 1.1, 0, -hz + 2.4), -20.0)
			add_sandbag_wall(parent, Vector3(hx + 0.4, 0, -hz - 1.6), 3, 90.0)
		&"factory":
			add_prop(parent, &"barrel", 0.9, Vector3(hx + 1.0, 0, -hz + 1.2), 0.0)
			add_prop(parent, &"barrel", 0.9, Vector3(hx + 1.0, 0, -hz + 2.3), 0.0)
			add_prop(parent, &"barrel", 0.9, Vector3(hx + 2.0, 0, -hz + 1.7), 0.0)
			add_prop(parent, &"crate", 1.3, Vector3(-hx - 1.3, 0, hz - 1.5), 5.0)
			add_prop(parent, &"crate", 1.3, Vector3(-hx - 1.3, 0, hz - 3.2), -8.0)
		&"airfield":
			add_prop(parent, &"barrier", 2.0, Vector3(-hx - 1.0, 0, -hz + 1.0), 90.0)
			add_prop(parent, &"barrier", 2.0, Vector3(hx + 1.0, 0, -hz + 1.0), 90.0)
			add_prop(parent, &"jerrycan", 0.5, Vector3(hx + 1.0, 0, hz - 1.0), 0.0)


## Niedrige Sandsackmauer aus `count` Säcken (zwei Lagen, versetzt), Mitte bei `at`, entlang der lokalen X-Achse.
static func add_sandbag_wall(parent: Node3D, at: Vector3, count: int, yaw_degrees: float) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	var bag := 0.8
	for layer in 2:
		var in_layer := count - layer
		for i in in_layer:
			var offset := basis * Vector3((i - (in_layer - 1) * 0.5) * bag * 0.95, layer * 0.22, 0.0)
			add_prop(parent, &"sandbags", bag, at + offset, yaw_degrees + (i % 2) * 6.0 - 3.0)


## Stellt ein Requisit (Schlüssel aus PROPS) mit längster Seite `length` an `at` (Boden, Raum von `parent`).
static func add_prop(parent: Node3D, kind: StringName, length: float, at: Vector3, yaw_degrees: float) -> Node3D:
	var path: String = PROPS.get(kind, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var model := (load(path) as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.name = "Prop_%s" % kind
	parent.add_child(holder)
	holder.position = at
	holder.add_child(model)
	var box := ModelFitter.combined_aabb(model, holder)
	model.transform = ModelFitter.fit_transform(box, length, yaw_degrees)
	for mesh in ModelFitter.meshes_under(model):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return holder


## Matte Teamfarbe für Akzente (etwas gedeckt, damit sie nicht wie Spielzeug wirkt).
static func team_material(color: Color) -> StandardMaterial3D:
	var key := "team_%s" % color.to_html()
	if _material_cache.has(key):
		return _material_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color.lerp(Color(0.2, 0.2, 0.2), 0.25)
	material.roughness = 0.7
	_material_cache[key] = material
	return material


## Einfarbiges Material (Fenster, Markierungen), zwischengespeichert.
static func flat_material(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var key := "flat_%s_%.2f" % [color.to_html(), emission]
	if _material_cache.has(key):
		return _material_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	_material_cache[key] = material
	return material


static func _build_hq(body: Node3D, roof: Node3D, size: Vector3, team_color: Color) -> void:
	var concrete := MapMaterials.get_material(&"concrete")
	var main_height := size.y * 0.7
	_box(body, Vector3(size.x, main_height, size.z), Vector3(0, main_height * 0.5, 0), concrete)
	# Aufbau mit Brüstung.
	var top := Vector3(size.x * 0.55, size.y - main_height, size.z * 0.6)
	_box(body, top, Vector3(-size.x * 0.12, main_height + top.y * 0.5, size.z * 0.08), concrete)
	_box(body, Vector3(size.x, 0.35, 0.3), Vector3(0, main_height + 0.17, -size.z * 0.5 + 0.15), concrete)
	_box(body, Vector3(size.x, 0.35, 0.3), Vector3(0, main_height + 0.17, size.z * 0.5 - 0.15), concrete)
	# Eingang und Sehschlitze an der Front (-Z).
	_box(body, Vector3(2.2, 2.4, 0.1), Vector3(0, 1.2, -size.z * 0.5 - 0.03), flat_material(DARK))
	for x in [-3.2, -1.9, 1.9, 3.2]:
		_box(body, Vector3(0.9, 0.35, 0.1), Vector3(x * size.x / 10.0, main_height * 0.7, -size.z * 0.5 - 0.03),
			flat_material(DARK))
	# Funkmast mit Schüssel.
	_cylinder(body, 0.08, 5.0, Vector3(size.x * 0.32, size.y + 2.5, size.z * 0.25), MapMaterials.get_material(&"painted_metal"))
	_cylinder(body, 0.7, 0.15, Vector3(size.x * 0.2, main_height + 0.6, -size.z * 0.25), MapMaterials.get_material(&"painted_metal"))
	# Teamakzente: Band ums Dach und große Fahne.
	_box(roof, Vector3(size.x + 0.04, 0.4, size.z + 0.04), Vector3(0, main_height - 0.5, 0), team_material(team_color))
	_flag(roof, Vector3(-size.x * 0.5 + 0.6, size.y, -size.z * 0.5 + 0.6), 6.0, team_color)


static func _build_barracks(body: Node3D, roof: Node3D, size: Vector3, team_color: Color) -> void:
	var wall_height := size.y * 0.7
	_box(body, Vector3(size.x, wall_height, size.z), Vector3(0, wall_height * 0.5, 0), MapMaterials.get_material(&"plaster"))
	_box(body, Vector3(size.x + 0.2, 0.5, size.z + 0.2), Vector3(0, 0.25, 0), MapMaterials.get_material(&"concrete"))
	var prism := PrismMesh.new()
	prism.size = Vector3(size.z + 0.6, size.y - wall_height + 0.3, size.x + 0.4)
	var gable := MeshInstance3D.new()
	gable.mesh = prism
	gable.material_override = MapMaterials.get_material(&"roof")
	gable.rotation.y = PI * 0.5
	gable.position = Vector3(0, wall_height + prism.size.y * 0.5, 0)
	body.add_child(gable)
	# Tür und Fensterreihe an der Front.
	_box(body, Vector3(1.4, 2.1, 0.1), Vector3(0, 1.05 + 0.25, -size.z * 0.5 - 0.03), flat_material(DARK))
	for i in 4:
		var x := (-1.5 + i) * size.x * 0.22
		if absf(x) < 1.2:
			continue
		_box(body, Vector3(1.0, 0.8, 0.1), Vector3(x, wall_height * 0.62, -size.z * 0.5 - 0.03), flat_material(DARK))
	_box(roof, Vector3(size.x + 0.04, 0.3, size.z + 0.04), Vector3(0, wall_height - 0.2, 0), team_material(team_color))
	_flag(roof, Vector3(size.x * 0.5 + 0.8, 0, -size.z * 0.5 - 0.8), 5.0, team_color)


static func _build_factory(body: Node3D, roof: Node3D, size: Vector3, team_color: Color) -> void:
	var metal := MapMaterials.get_material(&"painted_metal")
	var hall_height := size.y * 0.75
	_box(body, Vector3(size.x, hall_height, size.z), Vector3(0, hall_height * 0.5, 0), metal)
	_box(body, Vector3(size.x + 0.2, 0.6, size.z + 0.2), Vector3(0, 0.3, 0), MapMaterials.get_material(&"concrete"))
	# Sheddach: drei Sägezähne quer zur Halle.
	var teeth := 3
	var tooth_depth := size.z / teeth
	for i in teeth:
		var prism := PrismMesh.new()
		prism.left_to_right = 0.0
		prism.size = Vector3(tooth_depth, size.y - hall_height, size.x)
		var tooth := MeshInstance3D.new()
		tooth.mesh = prism
		tooth.material_override = metal
		tooth.rotation.y = PI * 0.5
		tooth.position = Vector3(0, hall_height + prism.size.y * 0.5, -size.z * 0.5 + tooth_depth * (i + 0.5))
		body.add_child(tooth)
	# Großes Rolltor vorn, Schornstein hinten.
	_box(body, Vector3(size.x * 0.45, hall_height * 0.75, 0.12), Vector3(0, hall_height * 0.375 + 0.3, -size.z * 0.5 - 0.04),
		flat_material(Color(0.18, 0.19, 0.18)))
	_cylinder(body, 0.7, size.y + 5.0, Vector3(size.x * 0.35, (size.y + 5.0) * 0.5, size.z * 0.3), MapMaterials.get_material(&"brick"))
	_box(roof, Vector3(size.x * 0.45 + 0.6, 0.5, 0.2), Vector3(0, hall_height * 0.75 + 0.6, -size.z * 0.5 - 0.08),
		team_material(team_color))
	_box(roof, Vector3(size.x + 0.04, 0.35, size.z + 0.04), Vector3(0, hall_height - 0.3, 0), team_material(team_color))


static func _build_airfield(body: Node3D, roof: Node3D, size: Vector3, team_color: Color) -> void:
	var concrete := MapMaterials.get_material(&"concrete")
	_box(body, Vector3(size.x, 0.25, size.z), Vector3(0, 0.125, 0), MapMaterials.get_material(&"asphalt"))
	# Hangar mit Tonnendach in der hinteren Hälfte.
	var hangar_depth := size.z * 0.5
	var radius := minf(size.x * 0.42, size.y)
	var arch := CylinderMesh.new()
	arch.top_radius = radius
	arch.bottom_radius = radius
	arch.height = hangar_depth
	arch.radial_segments = 24
	var hangar := MeshInstance3D.new()
	hangar.mesh = arch
	hangar.material_override = MapMaterials.get_material(&"painted_metal")
	hangar.rotation.x = PI * 0.5
	hangar.position = Vector3(0, 0.0, size.z * 0.5 - hangar_depth * 0.5)
	body.add_child(hangar)
	_box(body, Vector3(radius * 1.4, radius * 0.8, 0.1), Vector3(0, radius * 0.4, size.z * 0.5 - hangar_depth - 0.03),
		flat_material(DARK))
	# Landeplatz vorn: weißer Kreis mit „H“.
	var pad_center := Vector3(0, 0.27, -size.z * 0.25)
	var ring := TorusMesh.new()
	ring.inner_radius = size.x * 0.2
	ring.outer_radius = size.x * 0.2 + 0.35
	var ring_instance := MeshInstance3D.new()
	ring_instance.mesh = ring
	ring_instance.material_override = flat_material(Color(0.85, 0.85, 0.8))
	ring_instance.scale = Vector3(1, 0.05, 1)
	ring_instance.position = pad_center
	body.add_child(ring_instance)
	var white := flat_material(Color(0.85, 0.85, 0.8))
	_box(body, Vector3(0.5, 0.02, 3.0), pad_center + Vector3(-1.0, 0, 0), white)
	_box(body, Vector3(0.5, 0.02, 3.0), pad_center + Vector3(1.0, 0, 0), white)
	_box(body, Vector3(2.0, 0.02, 0.5), pad_center, white)
	# Kleiner Tower an der Ecke.
	_box(body, Vector3(2.2, 4.5, 2.2), Vector3(-size.x * 0.5 + 1.3, 2.25, -size.z * 0.5 + 1.3), concrete)
	_box(body, Vector3(2.6, 1.2, 2.6), Vector3(-size.x * 0.5 + 1.3, 5.1, -size.z * 0.5 + 1.3),
		flat_material(Color(0.25, 0.4, 0.5), 0.3))
	_box(roof, Vector3(size.x, 0.04, 0.6), Vector3(0, 0.27, -size.z * 0.5 + 0.3), team_material(team_color))
	_box(roof, Vector3(radius * 1.6, 0.5, 0.15), Vector3(0, radius * 0.85, size.z * 0.5 - hangar_depth - 0.1),
		team_material(team_color))
	_flag(roof, Vector3(size.x * 0.5 - 0.5, 0, -size.z * 0.5 + 0.5), 5.0, team_color)


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


static func _cylinder(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


## Fahnenmast mit Fahne in Teamfarbe; `base` ist der Fuß des Masts.
static func _flag(parent: Node3D, base: Vector3, height: float, team_color: Color) -> void:
	_cylinder(parent, 0.06, height, base + Vector3(0, height * 0.5, 0), flat_material(Color(0.7, 0.7, 0.7)))
	var cloth := _box(parent, Vector3(1.8, 1.1, 0.04), base + Vector3(0.95, height - 0.65, 0), team_material(team_color))
	cloth.name = "FlagCloth"
