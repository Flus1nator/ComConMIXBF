class_name TeamEconomy
extends RefCounted
## Nachschub eines Teams: Guthaben, Einkommen und Ausgaben (reine Logik, testbar).

var data: EconomyData
## Aktuelles Guthaben (mit Nachkommastellen, angezeigt wird abgerundet).
var supply: float = 0.0
## Faktor auf das Einkommen (Schwierigkeitsgrad der KI).
var income_multiplier: float = 1.0


func _init(economy_data: EconomyData) -> void:
	data = economy_data
	supply = float(data.start_supply)


## Einkommen pro Sekunde bei `points_held` gehaltenen Nachschubpunkten.
func income_per_second(points_held: int) -> float:
	return (data.base_income + data.point_income * maxi(points_held, 0)) * income_multiplier


## Schreibt das Einkommen für `delta` Sekunden gut.
func tick(delta: float, points_held: int) -> void:
	if delta > 0.0:
		supply += income_per_second(points_held) * delta


## Reicht das Guthaben für `cost`?
func can_afford(cost: int) -> bool:
	return supply + 0.0001 >= float(cost)


## Zieht `cost` ab, wenn genug da ist. true = bezahlt.
func try_spend(cost: int) -> bool:
	if cost < 0 or not can_afford(cost):
		return false
	supply = maxf(supply - float(cost), 0.0)
	return true


## Gibt Nachschub zurück (z. B. abgebrochener Bau).
func refund(amount: int) -> void:
	if amount > 0:
		supply += float(amount)
