class_name TeamEconomy
extends RefCounted
## Rohstoffe eines Teams: Geld und Metall, Einkommen und Ausgaben (reine Logik, testbar).
##
## Geld kommt stetig (Grundeinkommen + Nachschubpunkte) und ist bei data.money_cap gedeckelt.
## Metall kommt nur durch Bergung zerstörter feindlicher Fahrzeuge (add_metal, gedeckelt bei data.metal_cap);
## liegt der Vorrat unter data.metal_reserve, füllt eine langsame Notreserve bis dorthin auf.

var data: EconomyData
## Geld (mit Nachkommastellen, angezeigt wird abgerundet).
var money: float = 0.0
## Metall (mit Nachkommastellen, angezeigt wird abgerundet).
var metal: float = 0.0
## Faktor auf Einkommen und Notreserve (Schwierigkeitsgrad der KI).
var income_multiplier: float = 1.0


func _init(economy_data: EconomyData) -> void:
	data = economy_data
	money = float(data.start_money)
	metal = float(data.start_metal)


## Geldeinkommen pro Sekunde bei `points_held` gehaltenen Nachschubpunkten.
func income_per_second(points_held: int) -> float:
	return (data.base_income + data.point_income * maxi(points_held, 0)) * income_multiplier


## Metall pro Sekunde aus der Notreserve beim aktuellen Vorrat (0, sobald die Reserve erreicht ist).
func metal_refill_per_second() -> float:
	if metal >= float(data.metal_reserve):
		return 0.0
	return data.metal_reserve_rate * income_multiplier


## Schreibt Einkommen und Notreserve für `delta` Sekunden gut.
func tick(delta: float, points_held: int) -> void:
	if delta <= 0.0:
		return
	# Über der Obergrenze (z. B. durch Erstattung) nichts abziehen, nur nichts mehr dazugeben.
	var money_limit := maxf(float(data.money_cap), money)
	money = minf(money + income_per_second(points_held) * delta, money_limit)
	var refill := metal_refill_per_second()
	if refill > 0.0:
		metal = minf(metal + refill * delta, float(data.metal_reserve))


## Reichen Geld (`cost`) und Metall (`metal_cost`)?
func can_afford(cost: int, metal_cost: int = 0) -> bool:
	return money + 0.0001 >= float(cost) and metal + 0.0001 >= float(metal_cost)


## Kann sich das Team die Einheit leisten?
func can_afford_unit(unit_data: UnitData) -> bool:
	return unit_data != null and can_afford(unit_data.cost, unit_data.metal_cost)


## Zieht Geld und Metall ab, wenn beides reicht. true = bezahlt.
func try_spend(cost: int, metal_cost: int = 0) -> bool:
	if cost < 0 or metal_cost < 0 or not can_afford(cost, metal_cost):
		return false
	money = maxf(money - float(cost), 0.0)
	metal = maxf(metal - float(metal_cost), 0.0)
	return true


## Gibt Geld und Metall zurück (z. B. abgebrochener Auftrag). Erstattungen sind nicht gedeckelt.
func refund(amount: int, metal_amount: int = 0) -> void:
	if amount > 0:
		money += float(amount)
	if metal_amount > 0:
		metal += float(metal_amount)


## Schreibt geborgenes Metall gut (bis data.metal_cap). Gibt die tatsächlich gutgeschriebene Menge zurück.
func add_metal(amount: int) -> int:
	if amount <= 0:
		return 0
	var room := maxf(float(data.metal_cap) - metal, 0.0)
	var gained := minf(float(amount), room)
	metal += gained
	return floori(gained)


## Metall, das ein zerstörtes Fahrzeug mit `unit_data` beim Gegner einbringt (0 für Infanterie).
static func salvage_for(unit_data: UnitData, share: float) -> int:
	if unit_data == null or not unit_data.is_vehicle or unit_data.metal_cost <= 0:
		return 0
	return floori(float(unit_data.metal_cost) * clampf(share, 0.0, 1.0))
