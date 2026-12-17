class_name HealthComponent
extends Node
## Lebenspunkte einer Einheit. Kennt weder Schadensquelle noch Darstellung;
## andere Systeme reagieren auf die Signale.

## Leben hat sich geändert (Schaden oder Heilung).
signal health_changed(current: float, maximum: float)
## Schaden wurde angewendet. source = Verursacher (darf null sein).
signal damaged(amount: float, source: Node)
## Leben ist auf 0 gefallen. Wird genau einmal ausgesendet.
signal died

@export_range(1.0, 10000.0) var max_health: float = 100.0

var current_health: float = 100.0


func _ready() -> void:
	current_health = max_health


## Setzt Maximum und volles Leben (z. B. aus UnitData).
func setup(new_max_health: float) -> void:
	max_health = maxf(new_max_health, 1.0)
	current_health = max_health
	health_changed.emit(current_health, max_health)


## Wendet Schaden an und gibt den tatsächlich abgezogenen Wert zurück.
## Negative Werte und Schaden an Toten werden ignoriert.
func take_damage(amount: float, source: Node = null) -> float:
	if amount <= 0.0 or is_dead():
		return 0.0
	var applied := minf(amount, current_health)
	current_health -= applied
	damaged.emit(applied, source)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		current_health = 0.0
		died.emit()
	return applied


## Heilt bis zum Maximum und gibt den tatsächlich geheilten Wert zurück.
## Tote werden nicht geheilt.
func heal(amount: float) -> float:
	if amount <= 0.0 or is_dead():
		return 0.0
	var applied := minf(amount, max_health - current_health)
	if applied <= 0.0:
		return 0.0
	current_health += applied
	health_changed.emit(current_health, max_health)
	return applied


func is_dead() -> bool:
	return current_health <= 0.0


## Anteil 0..1 (für Lebensbalken).
func get_ratio() -> float:
	return current_health / max_health
