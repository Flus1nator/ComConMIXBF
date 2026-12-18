class_name CommanderPlan
extends RefCounted
## Entscheidungen des KI-Kommandanten zur Wirtschaft (reine Logik, testbar).
##
## Eingabe ist ein Lagebild (Dictionary), Ausgabe eine Liste von Aktionen:
##   {"type": "build", "building": BuildingData}
##   {"type": "train", "producer": int (Index in state.producers), "unit": UnitData}
##
## Bauliste: Kaserne → Fabrik → zweite Kaserne → Flugfeld → bis zu MAX_DEFENSES Verteidigungsbauwerke. Solange für die Fabrik gespart wird, baut er nur
## Soldaten, wenn die Armee klein ist. Jede Produktion hält höchstens QUEUE_TARGET Aufträge.
## Welche Einheit ein Gebäude baut, entscheidet choose_unit: Konter gegen Luftfahrzeuge zuerst, sonst eine
## gemischte Truppe nach ROLE_RATIOS. Fahrzeuge kosten zusätzlich Metall: Ohne genug Metall wählt er nur
## Einheiten, die er bezahlen kann (Fabrik und Flugfeld ruhen dann, die Kasernen bauen weiter).

const QUEUE_TARGET := 2
## Unter dieser Armeegröße wird auch beim Sparen produziert.
const MIN_ARMY := 4
## Zusätzlicher Nachschub, der vor der zweiten Kaserne übrig bleiben soll.
const SECOND_BARRACKS_RESERVE := 400
## Zusätzlicher Nachschub, der vor dem Flugfeld übrig bleiben soll.
const AIRFIELD_RESERVE := 300
## Höchstens so viele Verteidigungsbauwerke baut die KI.
const MAX_DEFENSES := 2
## Zusätzliches Geld, das vor einem Verteidigungsbauwerk übrig bleiben soll.
const DEFENSE_RESERVE := 500
## Gewünschtes Mischungsverhältnis je Rolle (0 = nur als Konter).
const ROLE_RATIOS := {&"infantry": 4.0, &"sniper": 1.0, &"tank": 3.0, &"artillery": 1.0, &"air_defense": 0.0,
	&"helicopter": 2.0, &"jet": 1.0}
## Flugabwehr je feindlichem Luftfahrzeug.
const AIR_DEFENSE_PER_AIRCRAFT := 1.0


## state: money (float), metal (float, optional), army (int), barracks (int, inkl. Baustellen), barracks_complete (int),
##        factories (int, inkl. Baustellen), factories_complete (int), airfields (int), defenses (int),
##        producers (Array von {"options": Array[UnitData] oder "unit": UnitData, "queue": int, "ready": bool}),
##        own_roles / enemy_roles (Dictionary Rolle → Anzahl, optional).
## catalog: barracks, factory, optional airfield und defense (BuildingData).
static func decide(state: Dictionary, catalog: Dictionary) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	var budget := float(state.get("money", 0.0))
	var metal_budget := float(state.get("metal", 0.0))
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
	elif catalog.has("airfield") and int(state.get("airfields", 0)) == 0 \
			and int(state.get("factories_complete", 0)) > 0 \
			and budget >= (catalog["airfield"] as BuildingData).cost + AIRFIELD_RESERVE:
		actions.append({"type": "build", "building": catalog["airfield"]})
		budget -= (catalog["airfield"] as BuildingData).cost
	elif catalog.has("defense") and int(state.get("defenses", 0)) < MAX_DEFENSES \
			and int(state.get("factories_complete", 0)) > 0 \
			and budget >= (catalog["defense"] as BuildingData).cost + DEFENSE_RESERVE:
		actions.append({"type": "build", "building": catalog["defense"]})
		budget -= (catalog["defense"] as BuildingData).cost

	var army := int(state.get("army", 0))
	var producers: Array = state.get("producers", [])
	# Eigene Rollen mitzählen, damit mehrere Aufträge in einer Runde die Mischung fortschreiben.
	var own_roles: Dictionary = (state.get("own_roles", {}) as Dictionary).duplicate()
	for i in producers.size():
		var producer: Dictionary = producers[i]
		if not bool(producer.get("ready", false)) or int(producer.get("queue", 0)) >= QUEUE_TARGET:
			continue
		var unit: UnitData = producer.get("unit")
		if producer.has("options"):
			var payable := (producer["options"] as Array).filter(func(option: UnitData) -> bool:
				return float(option.metal_cost) <= metal_budget)
			unit = choose_unit(payable, own_roles, state.get("enemy_roles", {}))
		if unit == null or float(unit.metal_cost) > metal_budget:
			continue
		var saving := reserve > 0.0 and army >= MIN_ARMY
		var available := budget - (reserve if saving else 0.0)
		if available >= unit.cost:
			actions.append({"type": "train", "producer": i, "unit": unit})
			budget -= unit.cost
			metal_budget -= unit.metal_cost
			army += 1
			own_roles[unit.role] = int(own_roles.get(unit.role, 0)) + 1
	return actions


## Wählt aus `options` die nächste Einheit: Flugabwehr, solange der Gegner mehr Luftfahrzeuge hat, als
## eigene Flugabwehr dagegensteht; sonst die Rolle, die im Verhältnis zu ROLE_RATIOS am meisten fehlt.
static func choose_unit(options: Array, own_roles: Dictionary, enemy_roles: Dictionary) -> UnitData:
	if options.is_empty():
		return null
	var enemy_air := int(enemy_roles.get(&"helicopter", 0)) + int(enemy_roles.get(&"jet", 0))
	for option: UnitData in options:
		if option.role == &"air_defense" \
				and int(own_roles.get(&"air_defense", 0)) < ceili(enemy_air * AIR_DEFENSE_PER_AIRCRAFT):
			return option
	var best: UnitData = null
	var best_score := INF
	for option: UnitData in options:
		var ratio: float = ROLE_RATIOS.get(option.role, 1.0)
		if ratio <= 0.0:
			continue
		var score := float(own_roles.get(option.role, 0)) / ratio
		if score < best_score:
			best_score = score
			best = option
	return best if best != null else options[0]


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
