class_name GameMap
extends Node3D
## Basis aller Karten (AP 4.15). Eine Karte ist eine eigene Szene mit `MapInfo` (Name, Größe, Tageszeit).
##
## Alle begehbaren und blockierenden Objekte liegen als StaticBody3D unter dem
## NavigationRegion3D "Navigation". Das Navmesh wird beim Start aus diesen
## Kollisionsformen gebacken, damit Kartenänderungen nie ein veraltetes Navmesh
## hinterlassen. Startzonen und Spawnpunkte liegen außerhalb der Navigation.

## Das Navmesh ist gebacken und die Navigationskarte nutzbar.
signal navigation_ready

## Abstand der Fahrzeug-Wegfindung zu Hindernissen (m), etwa halbe Panzerbreite plus Luft.
const VEHICLE_AGENT_RADIUS := 2.0
## Höchste Stufe, die die Wegfindung verbindet (m). Bewusst eine Zelle (0,25 m): durch die Rundung auf Zellen
## entspricht das echten Kanten bis etwa 0,5 m, die Einheiten mit `UnitData.step_height` noch übersteigen.
const NAV_MAX_CLIMB := 0.25
## Radius der Fußtruppen beim Backen des Navmeshs (m). Etwas größer als die Kapsel (0,5 m), damit Pfade
## Kanten, Geländer und Hausecken mit Abstand umrunden und Soldaten nicht an Ecken hängen bleiben.
const NAV_AGENT_RADIUS := 0.75
## Steilster Hang, den die Fahrzeug-Wegfindung nutzt (Grad). Flacher als für Soldaten, weil Fahrzeuge an
## steilen Hängen hängen bleiben oder abrutschen.
const VEHICLE_MAX_SLOPE := 30.0

## Beschreibung der Karte (Name, Grenzen, Licht). Ohne Info gelten 200 × 200 m.
@export var info: MapInfo

@onready var navigation_region: NavigationRegion3D = $Navigation

## Eigene Navigationskarte für Fahrzeuge: gleiche Geometrie, größerer Abstand zu Hindernissen,
## damit Panzer nicht an Ecken hängen bleiben, die für Soldaten passierbar sind.
var vehicle_navigation_map: RID
var vehicle_navigation_mesh: NavigationMesh
var _vehicle_region: RID
var _vehicle_baking := false
var _rebake_pending := false


func _ready() -> void:
	# Eigene Kopie je Partie: Szenen teilen Unterressourcen, und ein Hintergrund-Backen der vorigen Partie
	# darf nicht mit dem Start der nächsten kollidieren.
	navigation_region.navigation_mesh = navigation_region.navigation_mesh.duplicate()
	navigation_region.navigation_mesh.agent_max_climb = NAV_MAX_CLIMB
	navigation_region.navigation_mesh.agent_radius = NAV_AGENT_RADIUS
	_build_layout()
	_style_start_zones()
	_create_vehicle_navigation()
	navigation_region.bake_finished.connect(_on_bake_finished, CONNECT_ONE_SHOT)
	# Beim Start synchron backen: Einheiten brauchen das Navmesh sofort.
	rebake_navigation(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _vehicle_region.is_valid():
			NavigationServer3D.free_rid(_vehicle_region)
		if vehicle_navigation_map.is_valid():
			NavigationServer3D.free_rid(vehicle_navigation_map)


## Baut den Karteninhalt per Code auf, bevor das Navmesh gebacken wird (für prozedurale Karten).
func _build_layout() -> void:
	pass


## Startzonen dezent markieren: kaum sichtbare Fläche mit Rand in Teamfarbe statt einer bunten Platte.
func _style_start_zones() -> void:
	for zone_name in ["BlueStartZone", "RedStartZone"]:
		var marker := get_node_or_null("%s/Marker" % zone_name) as MeshInstance3D
		if marker == null or not (marker.mesh is PlaneMesh):
			continue
		var plane := marker.mesh as PlaneMesh
		var color := Teams.color_of(Teams.Team.BLUE if zone_name.begins_with("Blue") else Teams.Team.RED)
		var fill := StandardMaterial3D.new()
		fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fill.albedo_color = Color(color.r, color.g, color.b, 0.06)
		marker.material_override = fill
		var edge := fill.duplicate() as StandardMaterial3D
		edge.albedo_color = Color(color.r, color.g, color.b, 0.55)
		var half := plane.size * 0.5
		var strips := [
			[Vector3(plane.size.x, 0.04, 0.3), Vector3(0, 0.02, -half.y)],
			[Vector3(plane.size.x, 0.04, 0.3), Vector3(0, 0.02, half.y)],
			[Vector3(0.3, 0.04, plane.size.y), Vector3(-half.x, 0.02, 0)],
			[Vector3(0.3, 0.04, plane.size.y), Vector3(half.x, 0.02, 0)],
		]
		for strip: Array in strips:
			var box := BoxMesh.new()
			box.size = strip[0]
			var instance := MeshInstance3D.new()
			instance.mesh = box
			instance.material_override = edge
			instance.position = strip[1]
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			marker.add_child(instance)


## Spielbare Fläche (x/z) für Kamera, Nebel und Minikarte.
func get_bounds() -> Rect2:
	return info.bounds if info != null else Rect2(-100, -100, 200, 200)


## Bodenhöhe an (x, z) für Darstellungen wie den Nebel des Krieges. Standard: flacher Boden.
func ground_height(_x: float, _z: float) -> float:
	return 0.0


## Backt beide Navmeshes (Soldaten und Fahrzeuge) neu, z. B. nach dem Platzieren eines Gebäudes.
## Im laufenden Spiel im Hintergrund (`threaded`), weil das auf großen Karten fast eine Sekunde je Navmesh
## dauert (AP 4.20). Bis dahin gilt das alte Navmesh. Kommt ein Auftrag während eines laufenden Backens,
## wird danach einmal nachgebacken.
func rebake_navigation(threaded: bool = true) -> void:
	if not threaded:
		navigation_region.bake_navigation_mesh(false)
		_bake_vehicle_navigation(false)
		return
	if navigation_region.is_baking() or _vehicle_baking:
		_rebake_pending = true
		return
	navigation_region.bake_navigation_mesh(true)
	_bake_vehicle_navigation(true)


## Läuft gerade ein Backen im Hintergrund?
func is_rebaking() -> bool:
	return navigation_region.is_baking() or _vehicle_baking or _rebake_pending


## Erzeugt das Fahrzeug-Navmesh als Kopie der Soldaten-Einstellungen mit größerem Radius.
static func make_vehicle_mesh(base: NavigationMesh) -> NavigationMesh:
	var mesh := base.duplicate() as NavigationMesh
	mesh.clear_polygons()
	mesh.agent_radius = VEHICLE_AGENT_RADIUS
	mesh.agent_height = 2.5
	mesh.agent_max_climb = NAV_MAX_CLIMB
	mesh.agent_max_slope = minf(mesh.agent_max_slope, VEHICLE_MAX_SLOPE)
	return mesh


func _create_vehicle_navigation() -> void:
	vehicle_navigation_mesh = make_vehicle_mesh(navigation_region.navigation_mesh)
	vehicle_navigation_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(vehicle_navigation_map, vehicle_navigation_mesh.cell_size)
	NavigationServer3D.map_set_cell_height(vehicle_navigation_map, vehicle_navigation_mesh.cell_height)
	NavigationServer3D.map_set_active(vehicle_navigation_map, true)
	_vehicle_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_vehicle_region, vehicle_navigation_map)
	NavigationServer3D.region_set_transform(_vehicle_region, navigation_region.global_transform)


func _bake_vehicle_navigation(threaded: bool) -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(vehicle_navigation_mesh, source, navigation_region)
	add_vehicle_obstructions(source)
	if not threaded:
		NavigationServer3D.bake_from_source_geometry_data(vehicle_navigation_mesh, source)
		_on_vehicle_bake_finished()
		return
	_vehicle_baking = true
	NavigationServer3D.bake_from_source_geometry_data_async(vehicle_navigation_mesh, source, _on_vehicle_bake_finished)


func _on_vehicle_bake_finished() -> void:
	_vehicle_baking = false
	if not is_inside_tree() or not _vehicle_region.is_valid():
		return
	NavigationServer3D.region_set_navigation_mesh(_vehicle_region, vehicle_navigation_mesh)
	print("[Map] Fahrzeug-Navmesh gebacken: %d Polygone" % vehicle_navigation_mesh.get_polygon_count())
	_rebake_if_pending()


func _rebake_if_pending() -> void:
	if _rebake_pending and not navigation_region.is_baking() and not _vehicle_baking:
		_rebake_pending = false
		rebake_navigation(true)


## Spart Wasser und andere Fahrzeugsperren dieser Karte im Fahrzeug-Navmesh aus (AP 4.6),
## mit dem Fahrzeugradius als Abstand zum Ufer (carve = false).
func add_vehicle_obstructions(source: NavigationMeshSourceGeometryData3D) -> void:
	for node in get_tree().get_nodes_in_group(WaterBody.NAV_BLOCKER_GROUP):
		if node is WaterBody and is_ancestor_of(node):
			source.add_projected_obstruction((node as WaterBody).get_obstruction_outline(), -1.0, 6.0, false)


## Spawnpunkte (globale Positionen) eines Teams.
func get_spawn_points(team: Teams.Team) -> Array[Vector3]:
	var zone := $BlueStartZone if team == Teams.Team.BLUE else $RedStartZone
	var points: Array[Vector3] = []
	for marker in zone.get_node("SpawnPoints").get_children():
		points.append((marker as Node3D).global_position)
	return points


## Startpunkt für Fahrzeuge eines Teams (vor den Soldaten).
func get_vehicle_spawn(team: Teams.Team) -> Vector3:
	var zone: Node3D = $BlueStartZone if team == Teams.Team.BLUE else $RedStartZone
	return (zone.get_node("VehicleSpawn") as Node3D).global_position


## Plätze der Start-Geschütztürme eines Teams (vordere Ecken der Basis).
func get_start_defense_positions(team: Teams.Team) -> Array[Vector3]:
	var zone: Node3D = $BlueStartZone if team == Teams.Team.BLUE else $RedStartZone
	var result: Array[Vector3] = []
	var holder := zone.get_node_or_null("StartDefenses")
	if holder == null:
		return result
	for marker in holder.get_children():
		result.append((marker as Node3D).global_position)
	return result


## Mittelpunkt der Startzone eines Teams.
func get_start_zone_center(team: Teams.Team) -> Vector3:
	var zone: Node3D = $BlueStartZone if team == Teams.Team.BLUE else $RedStartZone
	return zone.global_position


## Hauptquartier eines Teams (null, wenn zerstört).
func get_headquarters(team: Teams.Team) -> Building:
	var node := get_node_or_null("Navigation/BlueHQ" if team == Teams.Team.BLUE else "Navigation/RedHQ")
	var building := node as Building
	if building == null or building.is_queued_for_deletion() or not building.is_alive():
		return null
	return building


## Alle Nachschubpunkte der Karte.
func get_supply_points() -> Array[SupplyPoint]:
	var points: Array[SupplyPoint] = []
	for child in $SupplyPoints.get_children():
		if child is SupplyPoint:
			points.append(child)
	return points


func is_navigation_ready() -> bool:
	return navigation_region.navigation_mesh.get_polygon_count() > 0


## Navigationskarte für eine Einheit: Fahrzeuge bekommen die eigene Fahrzeugkarte.
func get_navigation_map_for(unit: Unit) -> RID:
	if unit != null and unit.data != null and unit.data.is_vehicle:
		return vehicle_navigation_map
	return navigation_region.get_navigation_map()


func _on_bake_finished() -> void:
	print("[Map] Navmesh gebacken: %d Polygone" % navigation_region.navigation_mesh.get_polygon_count())
	navigation_ready.emit()
	navigation_region.bake_finished.connect(_rebake_if_pending)
