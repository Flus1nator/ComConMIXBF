class_name MapCatalog
extends RefCounted
## Liste aller spielbaren Karten (AP 4.15) und die Auswahl für die nächste Partie.

const MAP_INFOS: Array[String] = [
	"res://src/data/maps/test_map.tres",
	"res://src/data/maps/river_valley.tres",
	"res://src/data/maps/harbor_town.tres",
	"res://src/data/maps/mountain_pass.tres",
]
const DEFAULT_ID := &"test_map"

## Karte der nächsten Partie (bleibt über Szenenwechsel erhalten).
static var selected_id: StringName = DEFAULT_ID


## Alle vorhandenen Karten in Menüreihenfolge.
static func all() -> Array[MapInfo]:
	var result: Array[MapInfo] = []
	for path in MAP_INFOS:
		if ResourceLoader.exists(path):
			var info := load(path) as MapInfo
			if info != null:
				result.append(info)
	return result


## Karte mit `id` oder null.
static func find(id: StringName) -> MapInfo:
	for info in all():
		if info.id == id:
			return info
	return null


## Die aktuell gewählte Karte (fällt auf die Testkarte zurück).
static func selected() -> MapInfo:
	var info := find(selected_id)
	return info if info != null else find(DEFAULT_ID)
