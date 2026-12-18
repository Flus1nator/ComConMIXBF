class_name TestMap
extends Node3D
## Testkarte für Phase 1 (ca. 200 × 200 m).
##
## Alle begehbaren und blockierenden Objekte liegen als StaticBody3D unter dem
## NavigationRegion3D "Navigation". Das Navmesh wird beim Start aus diesen
## Kollisionsformen gebacken, damit Kartenänderungen nie ein veraltetes Navmesh
## hinterlassen. Startzonen und Spawnpunkte liegen außerhalb der Navigation.

## Das Navmesh ist gebacken und die Navigationskarte nutzbar.
signal navigation_ready

@onready var navigation_region: NavigationRegion3D = $Navigation


func _ready() -> void:
	navigation_region.bake_finished.connect(_on_bake_finished, CONNECT_ONE_SHOT)
	# Synchron backen: die Karte ist klein, und Einheiten brauchen das Navmesh sofort.
	navigation_region.bake_navigation_mesh(false)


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


func _on_bake_finished() -> void:
	print("[TestMap] Navmesh gebacken: %d Polygone" % navigation_region.navigation_mesh.get_polygon_count())
	navigation_ready.emit()
