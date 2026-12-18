class_name ProductionQueue
extends RefCounted
## Bau-Warteschlange eines Produktionsgebäudes (reine Logik, testbar).
## Kosten (Geld und Metall) werden beim Einreihen bezahlt und beim Abbrechen erstattet.
## Gebaut wird immer nur der erste Eintrag.

const MAX_SIZE := 5

var items: Array[UnitData] = []
## Bisherige Bauzeit des ersten Eintrags in Sekunden.
var progress: float = 0.0


func is_full() -> bool:
	return items.size() >= MAX_SIZE


## Reiht `data` ein und bezahlt mit `account`. false = voll oder zu teuer.
func enqueue(data: UnitData, account: TeamEconomy) -> bool:
	if data == null or account == null or is_full():
		return false
	if not account.try_spend(data.cost, data.metal_cost):
		return false
	items.append(data)
	return true


## Bricht den letzten Eintrag ab und erstattet die Kosten. Gibt ihn zurück (oder null).
func cancel_last(account: TeamEconomy) -> UnitData:
	if items.is_empty():
		return null
	var data: UnitData = items.pop_back()
	if items.is_empty():
		progress = 0.0
	if account != null:
		account.refund(data.cost, data.metal_cost)
	return data


## Baut `delta` Sekunden weiter. Gibt die fertigen Einträge zurück (in Reihenfolge).
func tick(delta: float) -> Array[UnitData]:
	var finished: Array[UnitData] = []
	var left := delta
	while not items.is_empty() and left > 0.0:
		var needed := items[0].build_time - progress
		if left < needed:
			progress += left
			break
		left -= needed
		progress = 0.0
		finished.append(items.pop_front())
	return finished


## Fortschritt des ersten Eintrags 0..1.
func current_ratio() -> float:
	if items.is_empty():
		return 0.0
	return clampf(progress / items[0].build_time, 0.0, 1.0)
