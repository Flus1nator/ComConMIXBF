extends GutTest
## Tests für die gemischte Truppenplanung des KI-Kommandanten (AP 3.8).

const BarracksData := preload("res://src/data/buildings/barracks.tres")
const FactoryData := preload("res://src/data/buildings/factory.tres")
const AirfieldData := preload("res://src/data/buildings/airfield.tres")
const SoldierData := preload("res://src/data/units/soldier.tres")
const SniperData := preload("res://src/data/units/sniper.tres")
const TankData := preload("res://src/data/units/tank.tres")
const ArtilleryData := preload("res://src/data/units/artillery.tres")
const FlakData := preload("res://src/data/units/flak.tres")
const HeliData := preload("res://src/data/units/helicopter.tres")
const JetData := preload("res://src/data/units/jet.tres")

var _catalog := {"barracks": BarracksData, "factory": FactoryData, "airfield": AirfieldData}
var _factory_options: Array = [TankData, ArtilleryData, FlakData]


func test_units_have_roles() -> void:
	assert_eq(SoldierData.role, &"infantry")
	assert_eq(SniperData.role, &"sniper")
	assert_eq(TankData.role, &"tank")
	assert_eq(ArtilleryData.role, &"artillery")
	assert_eq(FlakData.role, &"air_defense")
	assert_eq(HeliData.role, &"helicopter")
	assert_eq(JetData.role, &"jet")


func test_air_defense_against_aircraft() -> void:
	var unit := CommanderPlan.choose_unit(_factory_options, {&"tank": 1}, {&"helicopter": 2})
	assert_eq(unit, FlakData)
	# Genug Flugabwehr: wieder normale Mischung.
	unit = CommanderPlan.choose_unit(_factory_options, {&"tank": 1, &"air_defense": 2}, {&"helicopter": 2})
	assert_ne(unit, FlakData)


func test_no_air_defense_without_enemy_aircraft() -> void:
	for own in [{}, {&"tank": 5}, {&"tank": 1, &"artillery": 3}]:
		assert_ne(CommanderPlan.choose_unit(_factory_options, own, {&"infantry": 10}), FlakData)


func test_mix_follows_ratios() -> void:
	# Panzer 3 : Artillerie 1 – nach einem Panzer ohne Artillerie kommt Artillerie, bei 0:1 ein Panzer.
	assert_eq(CommanderPlan.choose_unit(_factory_options, {&"tank": 1}, {}), ArtilleryData)
	assert_eq(CommanderPlan.choose_unit(_factory_options, {&"artillery": 1}, {}), TankData)
	assert_eq(CommanderPlan.choose_unit(_factory_options, {&"tank": 2, &"artillery": 1}, {}), TankData)
	assert_eq(CommanderPlan.choose_unit([SoldierData, SniperData], {&"infantry": 4}, {}), SniperData)
	assert_eq(CommanderPlan.choose_unit([SoldierData, SniperData], {}, {}), SoldierData)


func test_round_updates_mix_between_producers() -> void:
	var producers := [
		{"options": [SoldierData, SniperData], "queue": 0, "ready": true},
		{"options": [SoldierData, SniperData], "queue": 0, "ready": true},
	]
	var state := {"money": 5000.0, "metal": 1000.0, "army": 10, "barracks": 2, "barracks_complete": 2, "factories": 1,
		"factories_complete": 1, "airfields": 1, "producers": producers, "own_roles": {&"infantry": 4}}
	var units := CommanderPlan.decide(state, _catalog).map(func(a: Dictionary) -> UnitData: return a["unit"])
	# Erst fehlt ein Scharfschütze, danach ist das Verhältnis 4:1 erfüllt und es folgen Soldaten.
	assert_eq(units, [SniperData, SoldierData])


func test_builds_airfield_after_factory() -> void:
	var state := {"money": AirfieldData.cost + CommanderPlan.AIRFIELD_RESERVE, "army": 8, "barracks": 2,
		"barracks_complete": 2, "factories": 1, "factories_complete": 1, "airfields": 0, "producers": []}
	var actions := CommanderPlan.decide(state, _catalog)
	assert_eq(actions.size(), 1)
	assert_eq(actions[0]["building"], AirfieldData)
	# Fabrik noch Baustelle oder Flugfeld schon da: kein Flugfeld.
	state["factories_complete"] = 0
	assert_eq(CommanderPlan.decide(state, _catalog).size(), 0)
	state["factories_complete"] = 1
	state["airfields"] = 1
	assert_eq(CommanderPlan.decide(state, _catalog).size(), 0)


func test_factory_picks_only_payable_vehicles() -> void:
	# Flugabwehr wäre der Konter, aber das Metall reicht nur für die billigste Einheit ohne Metall – also nichts.
	var producers := [{"options": _factory_options, "queue": 0, "ready": true}]
	var state := {"money": 5000.0, "metal": 50.0, "army": 10, "barracks": 2, "barracks_complete": 2,
		"factories": 1, "factories_complete": 1, "airfields": 1, "producers": producers,
		"enemy_roles": {&"helicopter": 3}}
	assert_eq(CommanderPlan.decide(state, _catalog).size(), 0, "Fabrik ruht ohne Metall")
	state["metal"] = float(FlakData.metal_cost)
	var units := CommanderPlan.decide(state, _catalog).map(func(a: Dictionary) -> UnitData: return a["unit"])
	assert_eq(units, [FlakData])


func test_count_roles() -> void:
	var soldier := Unit.new()
	soldier.data = SoldierData
	var flak := Unit.new()
	flak.data = FlakData
	var counts := CommanderAI.count_roles([soldier, soldier, flak, null])
	assert_eq(counts, {&"infantry": 2, &"air_defense": 1})
	soldier.free()
	flak.free()
