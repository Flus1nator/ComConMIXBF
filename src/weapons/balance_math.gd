class_name BalanceMath
extends RefCounted
## Balancing-Rechnungen ohne Szene (Architekturregel 8): Treffer und Zeit bis zur Zerstörung
## für eine Waffe gegen einen Einheiten- oder Gebäudetyp. Grundlage der Balancing-Tests
## (tests/unit/test_balance.gd). Gerechnet wird mit Dauerfeuer ohne Fehlschüsse und ohne Flächenschaden.


## Schaden eines direkten Treffers gegen einen Einheitentyp.
static func hit_damage_vs_unit(weapon: WeaponData, target: UnitData) -> float:
	return weapon.damage * WeaponComponent.damage_factor_for(weapon, target)


## Schaden eines direkten Treffers gegen ein Gebäude.
static func hit_damage_vs_building(weapon: WeaponData, target: BuildingData = null) -> float:
	return weapon.damage * WeaponComponent.building_factor(weapon, target)


## Treffer, bis `health` Lebenspunkte bei `per_hit` Schaden aufgebraucht sind (-1 = unmöglich).
static func hits_to_kill(health: float, per_hit: float) -> int:
	if per_hit <= 0.0:
		return -1
	return maxi(ceili(health / per_hit - 0.0001), 1)


## Sekunden für `shots` Schüsse ab dem ersten (der erste fällt bei 0), mit Nachladen nach jedem Magazin.
static func time_for_shots(weapon: WeaponData, shots: int) -> float:
	if shots <= 1:
		return 0.0
	var gap := 1.0 / weapon.fire_rate
	var magazine := maxi(weapon.magazine_size, 1)
	var cycle := (magazine - 1) * gap + maxf(weapon.reload_time, gap)
	var index := shots - 1
	return floori(float(index) / float(magazine)) * cycle + (index % magazine) * gap


## Sekunden, bis eine Waffe eine Einheit dieses Typs zerstört (INF = unmöglich).
static func time_to_kill(weapon: WeaponData, target: UnitData) -> float:
	var hits := hits_to_kill(target.max_health, hit_damage_vs_unit(weapon, target))
	return INF if hits < 0 else time_for_shots(weapon, hits)


## Sekunden, bis eine Waffe ein Gebäude dieses Typs zerstört (INF = unmöglich).
static func time_to_destroy(weapon: WeaponData, target: BuildingData) -> float:
	var hits := hits_to_kill(target.max_health, hit_damage_vs_building(weapon, target))
	return INF if hits < 0 else time_for_shots(weapon, hits)


## Durchschnittlicher Schaden pro Sekunde im Dauerfeuer (inkl. Nachladen) bei `per_hit` Schaden.
static func sustained_dps(weapon: WeaponData, per_hit: float) -> float:
	var gap := 1.0 / weapon.fire_rate
	var magazine := maxi(weapon.magazine_size, 1)
	var cycle := (magazine - 1) * gap + maxf(weapon.reload_time, gap)
	return per_hit * magazine / cycle
