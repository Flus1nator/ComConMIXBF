class_name ControlGroups
extends RefCounted
## Einheitengruppen wie in klassischen Echtzeitstrategiespielen (reine Logik, testbar ohne Szene).
## Strg + Zahl speichert die Auswahl als Gruppe, Zahl wählt sie wieder, zweimal schnell springt die Kamera hin.
## Eine Einheit gehört höchstens zu einer Gruppe; tote oder entfernte Einheiten fallen von selbst heraus.

## Anzahl der Gruppen (Tasten 1–9 und 0).
const GROUP_COUNT := 10
## Zwei Aufrufe derselben Gruppe innerhalb dieser Zeit (s) gelten als Doppeltipp.
const DOUBLE_TAP_TIME := 0.4

var _groups: Array = []
var _last_index: int = -1
var _last_time: float = -100.0


func _init() -> void:
	_groups.resize(GROUP_COUNT)
	for i in GROUP_COUNT:
		_groups[i] = []


## Speichert `units` als Gruppe `index` (ersetzt sie) und nimmt sie aus allen anderen Gruppen.
func assign(index: int, units: Array) -> void:
	if not _valid_index(index):
		return
	for i in GROUP_COUNT:
		_groups[i] = (_groups[i] as Array).filter(func(u): return not units.has(u))
	_groups[index] = units.duplicate()


## Fügt `units` der Gruppe `index` hinzu (Shift + Zahl).
func add(index: int, units: Array) -> void:
	if not _valid_index(index):
		return
	var merged := members(index)
	for unit in units:
		if not merged.has(unit):
			merged.append(unit)
	assign(index, merged)


## Lebende Mitglieder der Gruppe `index`.
func members(index: int) -> Array:
	if not _valid_index(index):
		return []
	_groups[index] = (_groups[index] as Array).filter(_is_alive)
	return (_groups[index] as Array).duplicate()


## Gruppe einer Einheit oder -1.
func group_of(unit: Object) -> int:
	for i in GROUP_COUNT:
		if (_groups[i] as Array).has(unit):
			return i
	return -1


## Meldet einen Abruf der Gruppe zur Zeit `now` (s). true = zweiter Abruf kurz nach dem ersten (Kamera hin).
func register_recall(index: int, now: float) -> bool:
	var double := index == _last_index and now - _last_time <= DOUBLE_TAP_TIME
	_last_index = index
	_last_time = -100.0 if double else now
	return double


## Tastenbeschriftung einer Gruppe (Gruppe 9 liegt auf der Taste 0).
static func key_label(index: int) -> String:
	return "0" if index == 9 else str(index + 1)


func _valid_index(index: int) -> bool:
	return index >= 0 and index < GROUP_COUNT


static func _is_alive(unit: Variant) -> bool:
	if not is_instance_valid(unit):
		return false
	if unit is Node and (unit as Node).is_queued_for_deletion():
		return false
	if unit is Object and (unit as Object).has_method("is_alive"):
		return bool((unit as Object).call("is_alive"))
	return true
