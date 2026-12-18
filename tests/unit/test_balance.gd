extends GutTest
## Balancing-Tests: Leben, Waffen und Rohstoffe passen zueinander (BalanceMath, TeamEconomy).
## Die Grenzen beschreiben das gewollte Spielgefühl; wer Werte in den .tres-Dateien ändert, sieht hier,
## ob die Rollen noch stimmen.

const EconomyRes := preload("res://src/data/economy/default_economy.tres")

const Soldier := preload("res://src/data/units/soldier.tres")
const Sniper := preload("res://src/data/units/sniper.tres")
const Tank := preload("res://src/data/units/tank.tres")
const Artillery := preload("res://src/data/units/artillery.tres")
const Flak := preload("res://src/data/units/flak.tres")
const Heli := preload("res://src/data/units/helicopter.tres")
const Jet := preload("res://src/data/units/jet.tres")

const Hq := preload("res://src/data/buildings/hq.tres")
const Barracks := preload("res://src/data/buildings/barracks.tres")
const Factory := preload("res://src/data/buildings/factory.tres")
const Airfield := preload("res://src/data/buildings/airfield.tres")

const Rifle := preload("res://src/data/weapons/rifle.tres")
const SniperRifle := preload("res://src/data/weapons/sniper_rifle.tres")
const Cannon := preload("res://src/data/weapons/cannon.tres")
const Howitzer := preload("res://src/data/weapons/howitzer.tres")
const HeliGun := preload("res://src/data/weapons/heli_gun.tres")
const JetCannon := preload("res://src/data/weapons/jet_cannon.tres")
const FlakCannon := preload("res://src/data/weapons/flak_cannon.tres")
const TrenchMg := preload("res://src/data/weapons/trench_mg.tres")
const TurretCannon := preload("res://src/data/weapons/turret_cannon.tres")
const Trench := preload("res://src/data/units/trench.tres")
const Turret := preload("res://src/data/units/turret.tres")

var _weapons: Array[WeaponData] = [Rifle, SniperRifle, Cannon, Howitzer, HeliGun, JetCannon, FlakCannon, TrenchMg,
	TurretCannon]
var _buildings: Array[BuildingData] = [Hq, Barracks, Factory, Airfield]
var _vehicles: Array[UnitData] = [Tank, Artillery, Flak, Heli, Jet]


func test_health_order() -> void:
	assert_gt(Tank.max_health, Heli.max_health, "Panzer hält mehr aus als Hubschrauber")
	assert_gt(Heli.max_health, Jet.max_health, "Hubschrauber gepanzerter als Jet")
	assert_gt(Jet.max_health, Soldier.max_health * 3.0, "Luftfahrzeuge deutlich robuster als Soldaten")
	assert_gt(Soldier.max_health, Sniper.max_health, "Scharfschütze ist leicht gepanzert")
	for building in _buildings:
		assert_gt(building.max_health, Tank.max_health, "%s hält mehr aus als ein Panzer" % building.display_name)
	assert_gt(Hq.max_health, Factory.max_health, "HQ ist das stärkste Gebäude")


func test_tougher_targets_take_longer_for_every_weapon() -> void:
	for weapon in _weapons:
		var soldier_time := BalanceMath.time_to_kill(weapon, Soldier)
		if weapon.can_hit_ground():
			assert_gt(BalanceMath.time_to_kill(weapon, Tank), soldier_time,
				"%s: Panzer hält länger als Soldat" % weapon.display_name)
			# Artillerie ist bewusst die Waffe gegen Gebäude, für sie gilt das nicht.
			if not weapon.indirect:
				assert_gt(BalanceMath.time_to_destroy(weapon, Barracks), BalanceMath.time_to_kill(weapon, Tank),
					"%s: Kaserne hält länger als Panzer" % weapon.display_name)
		if weapon.can_hit_air():
			assert_gt(BalanceMath.time_to_kill(weapon, Heli), soldier_time,
				"%s: Hubschrauber hält länger als Soldat" % weapon.display_name)


func test_sniper_and_cannon_one_shot_infantry() -> void:
	assert_eq(BalanceMath.hits_to_kill(Soldier.max_health, BalanceMath.hit_damage_vs_unit(SniperRifle, Soldier)), 1)
	assert_eq(BalanceMath.hits_to_kill(Sniper.max_health, BalanceMath.hit_damage_vs_unit(SniperRifle, Sniper)), 1)
	assert_eq(BalanceMath.hits_to_kill(Soldier.max_health, BalanceMath.hit_damage_vs_unit(Cannon, Soldier)), 1)


func test_rifle_duel_lasts_a_moment() -> void:
	var hits := BalanceMath.hits_to_kill(Soldier.max_health, BalanceMath.hit_damage_vs_unit(Rifle, Soldier))
	assert_between(hits, 4, 8, "Gewehrtreffer bis ein Soldat fällt")


func test_tank_duel_needs_several_shots() -> void:
	var hits := BalanceMath.hits_to_kill(Tank.max_health, BalanceMath.hit_damage_vs_unit(Cannon, Tank))
	assert_between(hits, 5, 8)
	assert_between(BalanceMath.time_to_kill(Cannon, Tank), 15.0, 40.0)


func test_infantry_cannot_raze_bases_or_tanks_alone() -> void:
	assert_gt(BalanceMath.time_to_destroy(Rifle, Barracks), 120.0, "ein Soldat braucht über 2 Minuten für eine Kaserne")
	assert_gt(BalanceMath.time_to_kill(Rifle, Tank), 120.0, "Gewehre richten gegen Panzer kaum etwas aus")
	assert_gt(BalanceMath.time_to_kill(Rifle, Heli), 60.0, "Gewehre richten gegen Hubschrauber kaum etwas aus")


func test_counters_are_much_faster() -> void:
	assert_lt(BalanceMath.time_to_kill(Cannon, Tank) * 5.0, BalanceMath.time_to_kill(Rifle, Tank), "Panzer kontert Panzer")
	assert_lt(BalanceMath.time_to_kill(FlakCannon, Heli), 8.0, "Flak holt Hubschrauber schnell herunter")
	assert_lt(BalanceMath.time_to_kill(FlakCannon, Heli) * 2.0, BalanceMath.time_to_kill(HeliGun, Heli),
		"Flak schlägt Hubschrauber im Luftkampf deutlich")
	assert_lt(BalanceMath.time_to_destroy(Howitzer, Barracks), BalanceMath.time_to_destroy(Cannon, Barracks),
		"Artillerie ist die beste Waffe gegen Gebäude")
	assert_eq(BalanceMath.time_to_kill(Cannon, Heli), INF, "Panzerkanone trifft keine Luftziele")


func test_single_tank_needs_a_minute_for_hq() -> void:
	assert_between(BalanceMath.time_to_destroy(Cannon, Hq), 45.0, 120.0)


func test_defenses_hold_their_ground() -> void:
	assert_gt(Turret.max_health, Tank.max_health, "Geschützturm hält mehr aus als ein Panzer")
	assert_gt(Trench.max_health, Soldier.max_health * 5.0, "Graben schützt besser als offenes Feld")
	assert_lt(BalanceMath.time_to_kill(TurretCannon, Tank), BalanceMath.time_to_kill(Cannon, Turret),
		"im Duell Turm gegen Panzer gewinnt der Turm")
	assert_lt(BalanceMath.time_to_kill(TrenchMg, Soldier), 1.0, "MG im Graben mäht Infanterie nieder")
	assert_gt(BalanceMath.time_to_kill(Rifle, Trench), 30.0, "Gewehre allein knacken keinen Graben")
	assert_eq(BalanceMath.time_to_kill(TurretCannon, Heli), INF, "Turm trifft keine Luftziele")


func test_time_for_shots_includes_reload() -> void:
	var weapon := WeaponData.new()
	weapon.fire_rate = 10.0
	weapon.magazine_size = 5
	weapon.reload_time = 2.0
	assert_eq(BalanceMath.time_for_shots(weapon, 1), 0.0)
	assert_almost_eq(BalanceMath.time_for_shots(weapon, 5), 0.4, 0.0001)
	# Sechster Schuss nach dem Nachladen: 0,4 s Magazin + 2 s Nachladen.
	assert_almost_eq(BalanceMath.time_for_shots(weapon, 6), 2.4, 0.0001)
	assert_almost_eq(BalanceMath.sustained_dps(weapon, 10.0), 50.0 / 2.4, 0.0001)


func test_vehicles_cost_metal_infantry_does_not() -> void:
	assert_eq(Soldier.metal_cost, 0)
	assert_eq(Sniper.metal_cost, 0)
	for vehicle in _vehicles:
		assert_gt(vehicle.metal_cost, 0, "%s kostet Metall" % vehicle.display_name)
		assert_gt(vehicle.cost, Soldier.cost, "%s kostet mehr Geld als ein Soldat" % vehicle.display_name)
	assert_gt(Jet.metal_cost, Tank.metal_cost, "Jet ist das teuerste Fahrzeug")


func test_start_resources_allow_a_real_opening() -> void:
	var tanks := floori(float(EconomyRes.start_metal) / Tank.metal_cost)
	assert_between(tanks, 5, 6, "zu Beginn reicht Metall für fünf bis sechs Panzer (verdoppelter Startvorrat)")
	# Startgeld: Fabrik plus ein paar Soldaten, ohne erst warten zu müssen.
	assert_gte(EconomyRes.start_money, Factory.cost + 4 * Soldier.cost)
	assert_lt(EconomyRes.start_money, EconomyRes.money_cap)
	assert_lt(EconomyRes.start_metal, EconomyRes.metal_cap)


func test_salvage_is_worth_it_but_cannot_snowball() -> void:
	for vehicle in _vehicles:
		var salvage := TeamEconomy.salvage_for(vehicle, EconomyRes.salvage_share)
		assert_gt(salvage, 0)
		assert_lt(salvage, vehicle.metal_cost, "ein Abschuss bezahlt kein ganzes Fahrzeug gleichen Typs")
	# Zwei zerstörte Panzer bringen mindestens einen neuen.
	assert_gte(2 * TeamEconomy.salvage_for(Tank, EconomyRes.salvage_share), Tank.metal_cost)


func test_reserve_keeps_a_team_in_the_game() -> void:
	# Ohne Metall kommt in höchstens drei Minuten wieder genug für einen Panzer zusammen.
	var account := TeamEconomy.new(EconomyRes)
	account.metal = 0.0
	var seconds := 0
	while account.metal + 0.0001 < Tank.metal_cost and seconds < 600:
		account.tick(1.0, 0)
		seconds += 1
	assert_lte(seconds, 180)
	assert_gte(EconomyRes.metal_reserve, Tank.metal_cost, "Notreserve reicht für einen Panzer")
	assert_lt(EconomyRes.metal_reserve, EconomyRes.start_metal, "Notreserve ist kleiner als der Startvorrat")


func test_money_keeps_troops_coming() -> void:
	var account := TeamEconomy.new(EconomyRes)
	# Ohne einen einzigen Nachschubpunkt reicht das Grundeinkommen für einen Soldaten pro Minute …
	assert_gte(account.income_per_second(0) * 60.0, float(Soldier.cost))
	# … mit einem Punkt für mindestens drei, aber nicht für eine Flut von Panzern.
	assert_gte(account.income_per_second(1) * 60.0, Soldier.cost * 3.0)
	assert_lt(account.income_per_second(3) * 60.0, Tank.cost * 3.0, "selbst drei Punkte bezahlen keine 3 Panzer pro Minute")
	assert_gt(EconomyRes.money_cap, Factory.cost + Airfield.cost, "Obergrenze erlaubt große Bauvorhaben")
