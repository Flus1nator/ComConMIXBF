class_name VisionGrid
extends RefCounted
## Sichtraster eines Teams (reine Logik, testbar).
##
## Die Karte wird in quadratische Felder geteilt. „Sichtbar“ gilt nur für den aktuellen Durchlauf
## (clear_visible + reveal_circle), „erkundet“ bleibt für immer.

var cell_size: float
var half_extent: float
var cells_per_side: int

var _visible: PackedByteArray
var _explored: PackedByteArray


func _init(map_half_extent: float = 100.0, size_of_cell: float = 4.0) -> void:
	half_extent = map_half_extent
	cell_size = size_of_cell
	cells_per_side = ceili(2.0 * half_extent / cell_size)
	_visible.resize(cells_per_side * cells_per_side)
	_explored.resize(cells_per_side * cells_per_side)


## Feld (x, y) einer Weltposition; liegt sie außerhalb, wird an den Rand geklemmt.
func cell_of(world: Vector3) -> Vector2i:
	var x := clampi(floori((world.x + half_extent) / cell_size), 0, cells_per_side - 1)
	var y := clampi(floori((world.z + half_extent) / cell_size), 0, cells_per_side - 1)
	return Vector2i(x, y)


## Mittelpunkt eines Feldes in Weltkoordinaten (Höhe 0).
func center_of(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * cell_size - half_extent, 0.0, (cell.y + 0.5) * cell_size - half_extent)


## Setzt die aktuelle Sicht zurück (Erkundung bleibt).
func clear_visible() -> void:
	_visible.fill(0)


## Macht alle Felder im Kreis sichtbar und erkundet.
func reveal_circle(center: Vector3, radius: float) -> void:
	var middle := cell_of(center)
	var reach := ceili(radius / cell_size)
	var radius_squared := radius * radius
	for y in range(maxi(middle.y - reach, 0), mini(middle.y + reach, cells_per_side - 1) + 1):
		for x in range(maxi(middle.x - reach, 0), mini(middle.x + reach, cells_per_side - 1) + 1):
			var c := center_of(Vector2i(x, y))
			var dx := c.x - center.x
			var dz := c.z - center.z
			if dx * dx + dz * dz <= radius_squared:
				var index := y * cells_per_side + x
				_visible[index] = 1
				_explored[index] = 1


func is_visible(world: Vector3) -> bool:
	var cell := cell_of(world)
	return _visible[cell.y * cells_per_side + cell.x] == 1


func is_explored(world: Vector3) -> bool:
	var cell := cell_of(world)
	return _explored[cell.y * cells_per_side + cell.x] == 1


## Zustand eines Feldes: 2 = sichtbar, 1 = erkundet, 0 = unbekannt.
func state_at(cell: Vector2i) -> int:
	var index := cell.y * cells_per_side + cell.x
	if _visible[index] == 1:
		return 2
	return 1 if _explored[index] == 1 else 0
