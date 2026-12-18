class_name CommanderPlan
extends RefCounted
## Entscheidungen des KI-Kommandanten zur Wirtschaft (reine Logik, testbar).
##
## Eingabe ist ein Lagebild (Dictionary), Ausgabe eine Liste von Aktionen:
##   {"type": "build", "building": BuildingData}
##   {"type": "train", "producer": int (Index in state.producers), "unit": UnitData}
##
## Bauliste: Kaserne → Fabrik → zweite Kaserne. Solange für die Fabrik gespart wird, baut er nur
## Soldaten, wenn die Armee klein ist. Jede Produktion hält höchstens QUEUE_TARGET Aufträge.

const QUEUE_TARGET := 2
## Unter dieser Armeegröße wird auch beim Sparen produziert.
const MIN_ARMY := 4
## Zusätzlicher Nachschub, der vor der zweiten Kaserne übrig bleiben soll.
const SECOND_BARRACKS_RESERVE := 400


## state: supply (float), army (int), barracks (int, inkl. Baustellen), barracks_complete (int),
##        factories (int, inkl. Baustellen), producers (Array von {"unit": UnitData, "queue": int, "ready": bool}).
## catalog: barracks (BuildingData), factory (BuildingData).
static func decide(state: Dictionary, catalog: Dictionary) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	var budget := float(state.get("supply", 0.0))
	var barracks: BuildingData = catalog["barracks"]
	var factory: BuildingData = catalog["factory"]
	var reserve := 0.0

	if int(state.get("barracks", 0)) == 0:
		if budget >= barracks.cost:
			actions.append({"type": "build", "building": barracks})
			budget -= barracks.cost
		else:
			reserve = barracks.cost
	elif int(state.get("barracks_complete", 0)) > 0 and int(state.get("factories", 0)) == 0:
		if budget >= factory.cost:
			actions.append({"type": "build", "building": factory})
			budget -= factory.cost
		else:
			reserve = factory.cost
	elif int(state.get("barracks", 0)) < 2 and int(state.get("factories", 0)) > 0 \
			and budget >= barracks.cost + SECOND_BARRACKS_RESERVE:
		actions.append({"type": "build", "building": barracks})
		budget -= barracks.cost

	var army := int(state.get("army", 0))
	var producers: Array = state.get("producers", [])
	for i in producers.size():
		var producer: Dictionary = producers[i]
		if not bool(producer.get("ready", false)) or int(producer.get("queue", 0)) >= QUEUE_TARGET:
			continue
		var unit: UnitData = producer["unit"]
		var saving := reserve > 0.0 and army >= MIN_ARMY
		var available := budget - (reserve if saving else 0.0)
		if available >= unit.cost:
			actions.append({"type": "train", "producer": i, "unit": unit})
			budget -= unit.cost
			army += 1
	return actions


## Mögliche Bauplätze vor und neben dem HQ (Front = `forward`), nach Abstand sortiert.
static func candidate_sites(hq_position: Vector3, forward: Vector3) -> Array[Vector3]:
	var sites: Array[Vector3] = []
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	var side := f.cross(Vector3.UP).normalized()
	for depth: float in [6.0, 16.0, 26.0, 36.0]:
		for lateral: float in [0.0, 16.0, -16.0, 30.0, -30.0]:
			var site := hq_position + f * depth + side * lateral
			sites.append(PlacementRules.snap(Vector3(site.x, 0.0, site.z)))
	sites.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(hq_position) < b.distance_squared_to(hq_position))
	return sites
