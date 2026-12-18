class_name VegetationMeshes
extends RefCounted
## Prozedurale Platzhalter-Meshes für Vegetation (AP 4.5). Werden durch CC0-Modelle ersetzt,
## sobald sie unter assets/models liegen; Form und Maßstab orientieren sich an echten Pflanzen.


## Grasbüschel: drei gekreuzte, nach oben spitz zulaufende Halmflächen (ca. 0,45 m hoch).
static func grass_tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var angle := i * PI / 3.0
		var side := Vector3(cos(angle), 0.0, sin(angle)) * 0.22
		var normal := Vector3(-sin(angle), 0.4, cos(angle)).normalized()
		var top := Vector3(0.0, 0.45, 0.0) + side * 0.15
		tool.set_normal(normal)
		tool.set_uv(Vector2(0, 1))
		tool.add_vertex(-side)
		tool.set_uv(Vector2(1, 1))
		tool.add_vertex(side)
		tool.set_uv(Vector2(0.5, 0))
		tool.add_vertex(top)
	return tool.commit()


## Busch: abgeflachte, grobe Kugel (ca. 1,2 m breit).
static func bush() -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.6
	mesh.height = 0.9
	mesh.radial_segments = 8
	mesh.rings = 4
	return _offset(mesh, 0.35)


## Stamm als Zylinder vom Boden aus.
static func trunk(height: float, radius: float) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.top_radius = radius * 0.7
	mesh.bottom_radius = radius
	mesh.radial_segments = 6
	mesh.rings = 1
	return _offset(mesh, height * 0.5)


## Nadelbaumkrone: zwei gestapelte Kegel (Baum gesamt ca. 11 m).
static func conifer_crown() -> ArrayMesh:
	var lower := CylinderMesh.new()
	lower.top_radius = 0.4
	lower.bottom_radius = 2.2
	lower.height = 5.5
	lower.radial_segments = 8
	var upper := CylinderMesh.new()
	upper.top_radius = 0.0
	upper.bottom_radius = 1.5
	upper.height = 4.5
	upper.radial_segments = 8
	return _merge([[lower, 2.0 + 2.75], [upper, 5.5 + 2.25]])


## Laubbaumkrone: drei überlappende Kugeln (Baum gesamt ca. 8 m).
static func broadleaf_crown() -> ArrayMesh:
	var parts: Array = []
	for offset in [Vector3(0, 5.6, 0), Vector3(1.0, 4.9, 0.5), Vector3(-0.9, 5.0, -0.6)]:
		var sphere := SphereMesh.new()
		sphere.radius = 1.9
		sphere.height = 3.2
		sphere.radial_segments = 8
		sphere.rings = 5
		parts.append([sphere, offset])
	return _merge(parts)


static func _offset(mesh: PrimitiveMesh, y: float) -> ArrayMesh:
	return _merge([[mesh, y]])


## Fügt Primitive zu einem Mesh zusammen. Eintrag: [Mesh, y-Versatz oder Vector3].
static func _merge(parts: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var offset: Vector3 = part[1] if part[1] is Vector3 else Vector3(0.0, float(part[1]), 0.0)
		tool.append_from(part[0], 0, Transform3D(Basis.IDENTITY, offset))
	return tool.commit()
