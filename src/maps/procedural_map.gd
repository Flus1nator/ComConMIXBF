class_name ProceduralMap
extends GameMap
## Karte, deren Inhalt per Code entsteht (AP 4.16–4.18). Unterklassen bauen in `_build_layout()` mit den
## Helfern unten Gelände, Basen, Nachschubpunkte, Häuser, Brücken, Wasser und Vegetation auf. Alles, was
## blockiert, liegt unter „Navigation“ und landet so im gebackenen Navmesh.
##
## Aufbau einer Basis wie auf der Testkarte: HQ, Kaserne, Startzone mit Spawnpunkten, Fahrzeugspawn und
## zwei Start-Türmen an den vorderen Ecken. Blau steht im Süden (+Z), Rot im Norden (-Z).

const HQScene := preload("res://src/buildings/hq/hq.tscn")
const BarracksScene := preload("res://src/buildings/barracks/barracks.tscn")
const SupplyPointScript := preload("res://src/economy/supply_point.gd")

## Breite des Geländes außerhalb des Spielfelds (Randhügel bis zum Horizont).
const OUTER_MARGIN := 160.0

var terrain: Terrain


## Bodenhöhe aus dem Gelände.
func ground_height(x: float, z: float) -> float:
	return terrain.height_at(x, z) if terrain != null else 0.0


## Setzt die Navmesh-Grenzen auf das Spielfeld (das Gelände ist viel größer).
func setup_navigation() -> void:
	var bounds := get_bounds()
	var mesh := navigation_region.navigation_mesh
	mesh.filter_baking_aabb = AABB(Vector3(bounds.position.x - 2.0, -30.0, bounds.position.y - 2.0),
		Vector3(bounds.size.x + 4.0, 120.0, bounds.size.y + 4.0))


## Legt das Gelände an. `features` siehe TerrainMath.apply_features.
func add_terrain(amplitude: float, playfield_amplitude: float, features: Array, seed_value: int,
		snow_height: float = 9999.0) -> Terrain:
	var bounds := get_bounds()
	var longest := maxf(bounds.size.x, bounds.size.y)
	terrain = Terrain.new()
	terrain.name = "Terrain"
	terrain.size = longest + 2.0 * OUTER_MARGIN
	terrain.resolution = int(terrain.size / 4.0) + 1
	terrain.amplitude = amplitude
	terrain.playfield_amplitude = playfield_amplitude
	terrain.inner_half_extent = longest * 0.5 + 6.0
	terrain.ramp = 60.0
	terrain.noise_seed = seed_value
	terrain.snow_height = snow_height
	terrain.features = features
	navigation_region.add_child(terrain)
	return terrain


## Unsichtbare Wände am Kartenrand.
func add_bounds() -> void:
	var bounds := get_bounds()
	var holder := _holder(navigation_region, "Bounds")
	var height := 8.0
	var center := bounds.get_center()
	var walls := {
		"North": [Vector3(center.x, 0, bounds.position.y - 0.5), Vector3(bounds.size.x + 2.0, height, 1.0)],
		"South": [Vector3(center.x, 0, bounds.end.y + 0.5), Vector3(bounds.size.x + 2.0, height, 1.0)],
		"West": [Vector3(bounds.position.x - 0.5, 0, center.y), Vector3(1.0, height, bounds.size.y + 2.0)],
		"East": [Vector3(bounds.end.x + 0.5, 0, center.y), Vector3(1.0, height, bounds.size.y + 2.0)],
	}
	for wall_name: String in walls:
		var body := StaticBody3D.new()
		body.name = wall_name
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = walls[wall_name][1]
		shape.shape = box
		body.add_child(shape)
		holder.add_child(body)
		var at: Vector3 = walls[wall_name][0]
		body.position = Vector3(at.x, ground_height(at.x, at.z) + height * 0.5 - 2.0, at.z)


## Basis eines Teams: HQ, Kaserne und Startzone. `center` ist die Mitte der Startzone.
func add_base(team: Teams.Team, center: Vector3) -> void:
	var blue := team == Teams.Team.BLUE
	var toward_enemy := -1.0 if blue else 1.0
	var facing := Basis.IDENTITY if blue else Basis(Vector3.UP, PI)
	var prefix := "Blue" if blue else "Red"
	var hq := HQScene.instantiate() as Building
	hq.name = "%sHQ" % prefix
	hq.team = team
	navigation_region.add_child(hq)
	hq.transform = Transform3D(facing, _on_ground(center + Vector3(0, 0, -toward_enemy * 13.0)))
	var barracks := BarracksScene.instantiate() as Building
	barracks.name = "%sBarracks" % prefix
	barracks.team = team
	navigation_region.add_child(barracks)
	barracks.transform = Transform3D(facing, _on_ground(center + Vector3(20.0 * toward_enemy, 0, -toward_enemy * 10.0)))

	var zone := Node3D.new()
	zone.name = "%sStartZone" % prefix
	add_child(zone)
	zone.position = _on_ground(center)
	var marker := MeshInstance3D.new()
	marker.name = "Marker"
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 16)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var color := Teams.color_of(team)
	material.albedo_color = Color(color.r, color.g, color.b, 0.25)
	plane.material = material
	marker.mesh = plane
	marker.position.y = 0.05
	zone.add_child(marker)
	var vehicle_spawn := Marker3D.new()
	vehicle_spawn.name = "VehicleSpawn"
	vehicle_spawn.position = Vector3(0, 0, 10.0 * toward_enemy)
	zone.add_child(vehicle_spawn)
	var spawns := Node3D.new()
	spawns.name = "SpawnPoints"
	zone.add_child(spawns)
	for i in 6:
		var spawn := Marker3D.new()
		spawn.name = "Spawn%d" % (i + 1)
		spawn.position = Vector3(-10.0 + i * 4.0, 0, 0)
		spawns.add_child(spawn)
	var defenses := Node3D.new()
	defenses.name = "StartDefenses"
	zone.add_child(defenses)
	for side in [["Left", -28.0], ["Right", 28.0]]:
		var post := Marker3D.new()
		post.name = side[0]
		post.position = Vector3(side[1], 0, 20.0 * toward_enemy)
		defenses.add_child(post)


## Nachschubpunkt mit Anzeigename.
func add_supply_point(node_name: String, display_name: String, at: Vector3) -> Node3D:
	var point := Node3D.new()
	point.name = node_name
	point.set_script(SupplyPointScript)
	point.set("display_name", display_name)
	_holder(self, "SupplyPoints").add_child(point)
	point.position = _on_ground(at) if at.y == 0.0 else at
	return point


## Fester Block (Haus, Mauer, Container, Fels) mit Kollision. `at` ist die Mitte der Grundfläche am Boden.
func add_block(node_name: String, at: Vector3, size: Vector3, kind: StringName, yaw_degrees: float = 0.0,
		group: String = "Structures") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = MapMaterials.get_material(kind)
	body.add_child(mesh_instance)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	_holder(navigation_region, group).add_child(body, true)
	var base := at if at.y != 0.0 else _on_ground(at, size)
	body.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), base + Vector3.UP * size.y * 0.5)
	return body


## Haus mit Satteldach (Dach nur Darstellung).
func add_house(node_name: String, at: Vector3, size: Vector3, yaw_degrees: float = 0.0,
		wall: StringName = &"plaster") -> StaticBody3D:
	var body := add_block(node_name, at, size, wall, yaw_degrees, "Houses")
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var prism := PrismMesh.new()
	prism.size = Vector3(size.x + 0.6, minf(size.x, size.z) * 0.45, size.z + 0.6)
	roof.mesh = prism
	roof.material_override = MapMaterials.get_material(&"roof")
	roof.position.y = size.y * 0.5 + prism.size.y * 0.5
	body.add_child(roof)
	return body


## Brücke: Fahrbahn, Geländer und Auffahrten. `center` liegt auf Fahrbahnhöhe, `length` entlang der Drehung
## (Z-Achse). An beiden Enden führt eine flache Rampe (`ramp_length`) bis auf das Gelände, damit keine Stufe
## entsteht, an der Fahrzeuge hängen bleiben (die Wegfindung würde die Stufe sonst überbrücken, die Physik nicht).
func add_bridge(node_name: String, center: Vector3, length: float, width: float, yaw_degrees: float = 0.0,
		ramp_length: float = 7.0) -> void:
	add_block(node_name, center + Vector3.DOWN * 0.5, Vector3(width, 0.6, length), &"concrete", yaw_degrees, "Bridges")
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	var deck_top := center.y + 0.1
	for end in [-1.0, 1.0]:
		var top := center + basis * Vector3(0, 0, end * length * 0.5)
		top.y = deck_top
		var foot := center + basis * Vector3(0, 0, end * (length * 0.5 + ramp_length))
		foot.y = ground_height(foot.x, foot.z) - 0.05
		add_ramp("%sRamp%s" % [node_name, "N" if end < 0 else "S"], top, foot, width, &"concrete", "Bridges", true)
	for side in [-1.0, 1.0]:
		var offset := basis * Vector3(side * (width * 0.5 - 0.25), 0.1, 0)
		add_block("%sRail%s" % [node_name, "L" if side < 0 else "R"], center + offset, Vector3(0.5, 0.9, length),
			&"concrete", yaw_degrees, "Bridges")


## Schräge Platte von `top` (Oberkante, oben) nach `foot` (Oberkante, unten). Das untere Ende ragt einen Meter
## in den Boden, damit die Oberfläche ohne Kante ins Gelände übergeht.
## Mit `rails` bekommt die Rampe seitliche Geländer, damit niemand von der Seite auf die Rampe steigt.
func add_ramp(node_name: String, top: Vector3, foot: Vector3, width: float, kind: StringName,
		group: String = "Structures", rails: bool = false) -> StaticBody3D:
	var run := foot - top
	var flat := Vector3(run.x, 0.0, run.z)
	var extended := foot + run.normalized() * 1.0
	var slope_length := (extended - top).length()
	var thickness := 0.6
	var body := StaticBody3D.new()
	body.name = node_name
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, thickness, slope_length)
	mesh_instance.mesh = box
	mesh_instance.material_override = MapMaterials.get_material(kind)
	body.add_child(mesh_instance)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = box.size
	shape.shape = box_shape
	body.add_child(shape)
	_holder(navigation_region, group).add_child(body, true)
	# Lokale +Z zeigt den Hang hinunter; die Oberkante liegt eine halbe Dicke über der Mitte.
	var forward := (extended - top).normalized()
	var right := Vector3.UP.cross(flat.normalized()).normalized()
	var up := forward.cross(right).normalized()
	if up.y < 0.0:
		right = -right
		up = -up
	var basis := Basis(right, up, forward)
	var middle := (top + extended) * 0.5 - up * thickness * 0.5
	body.transform = Transform3D(basis, middle)
	if rails:
		for side in [-1.0, 1.0]:
			var rail := MeshInstance3D.new()
			rail.name = "Rail%s" % ("L" if side < 0 else "R")
			var rail_box := BoxMesh.new()
			rail_box.size = Vector3(0.5, 0.9, slope_length)
			rail.mesh = rail_box
			rail.material_override = MapMaterials.get_material(kind)
			rail.position = Vector3(side * (width * 0.5 - 0.25), thickness * 0.5 + 0.45, 0)
			body.add_child(rail)
			var rail_shape := CollisionShape3D.new()
			var rail_box_shape := BoxShape3D.new()
			rail_box_shape.size = rail_box.size
			rail_shape.shape = rail_box_shape
			rail_shape.position = rail.position
			body.add_child(rail_shape)
	return body


## Wasserfläche. Tiefes Wasser (blocks_infantry) liegt unter der Navigation und sperrt alle Bodentruppen.
## `soft_edges = false` für Abschnitte, die an weitere Wasserflächen stoßen (keine Nähte im Fluss).
func add_water(node_name: String, rect: Rect2, surface_y: float, blocks_vehicles: bool, blocks_infantry: bool,
		water_depth: float = 3.0, infantry_blocker_height: float = 2.4, soft_edges: bool = true) -> WaterBody:
	var water := WaterBody.new()
	water.soft_edges = soft_edges
	water.name = node_name
	water.size = rect.size
	water.blocks_vehicles = blocks_vehicles
	water.blocks_infantry = blocks_infantry
	water.depth = water_depth
	water.infantry_blocker_height = infantry_blocker_height
	water.surface_height = 0.0
	var parent := _holder(navigation_region, "DeepWater") if blocks_infantry else _holder(self, "Water")
	parent.add_child(water)
	var center := rect.get_center()
	water.global_position = Vector3(center.x, surface_y, center.y)
	return water


## Straße als dünner Streifen, der dem Gelände folgt (nur Darstellung).
func add_road(node_name: String, from: Vector3, to: Vector3, width: float, kind: StringName = &"asphalt") -> MeshInstance3D:
	var road := MeshInstance3D.new()
	road.name = node_name
	road.mesh = strip_mesh(from, to, width, func(x: float, z: float) -> float: return ground_height(x, z) + 0.06)
	road.material_override = MapMaterials.get_material(kind)
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holder(self, "Roads").add_child(road)
	return road


## Vegetation auf dem Gelände (keine Kollision).
func add_vegetation(node_name: String, kind: VegetationScatter.Kind, area: Rect2, count: int, seed_value: int,
		exclusions: Array[Rect2], visibility_end: float = 0.0) -> VegetationScatter:
	var scatter := VegetationScatter.new()
	scatter.name = node_name
	scatter.kind = kind
	scatter.area = area
	scatter.count = count
	scatter.scatter_seed = seed_value
	scatter.exclusions = exclusions
	scatter.visibility_end = visibility_end
	_holder(self, "Vegetation").add_child(scatter)
	scatter.terrain_path = scatter.get_path_to(terrain) if terrain != null else NodePath()
	scatter.build()
	return scatter


## Mesh eines geraden Streifens von `from` nach `to`, dessen Höhe `height_at(x, z)` folgt.
static func strip_mesh(from: Vector3, to: Vector3, width: float, height_at: Callable, step: float = 3.0) -> ArrayMesh:
	var direction := Vector3(to.x - from.x, 0, to.z - from.z)
	var length := direction.length()
	var forward := direction / maxf(length, 0.001)
	var side := Vector3(-forward.z, 0, forward.x) * width * 0.5
	var segments := maxi(1, ceili(length / step))
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for i in segments + 1:
		var center := from + forward * (length * i / segments)
		for edge in [-1.0, 1.0]:
			var p: Vector3 = center + side * edge
			vertices.append(Vector3(p.x, float(height_at.call(p.x, p.z)), p.z))
			uvs.append(Vector2(0.5 + edge * 0.5, length * i / segments / width))
			normals.append(Vector3.UP)
	var indices := PackedInt32Array()
	for i in segments:
		var a := i * 2
		indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Punkt auf dem Gelände; bei Grundfläche `size` die tiefste Ecke, damit nichts schwebt.
func _on_ground(at: Vector3, size: Vector3 = Vector3.ZERO) -> Vector3:
	var h := ground_height(at.x, at.z)
	if size != Vector3.ZERO:
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			h = minf(h, ground_height(at.x + corner.x * size.x * 0.5, at.z + corner.y * size.z * 0.5))
	return Vector3(at.x, h, at.z)


func _holder(parent: Node, holder_name: String) -> Node3D:
	var existing := parent.get_node_or_null(holder_name) as Node3D
	if existing != null:
		return existing
	var holder := Node3D.new()
	holder.name = holder_name
	parent.add_child(holder)
	return holder
