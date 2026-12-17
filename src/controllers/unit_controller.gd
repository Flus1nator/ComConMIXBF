class_name UnitController
extends Node
## Basisklasse für jede Steuerung einer Einheit.
##
## Architekturregel (siehe CLAUDE.md): Eine Einheit hat genau EINEN aktiven
## Controller. Es gibt zwei Arten, die dieselbe Schnittstelle bedienen:
##   - AIController:     steuert die Einheit nach Befehlen aus der Kommandoansicht.
##   - PlayerController: steuert die Einheit direkt über Tastatur/Maus.
## "Übernehmen" bedeutet nur: Controller tauschen und Kamera umschalten.
## Die Einheit selbst weiß nicht, ob ein Mensch oder die KI sie steuert.

## Wird ausgesendet, wenn der Controller eine Einheit übernimmt bzw. abgibt.
signal activated(unit: Node3D)
signal deactivated(unit: Node3D)

## Die aktuell gesteuerte Einheit (null, wenn inaktiv).
var unit: Node3D = null


## Startet inaktiv. Unterklassen mit eigenem _ready() rufen super() auf.
func _ready() -> void:
	set_physics_process(false)
	set_process_unhandled_input(false)


## Übernimmt die Steuerung der Einheit. Unterklassen rufen super() auf.
func activate(target_unit: Node3D) -> void:
	unit = target_unit
	set_physics_process(true)
	set_process_unhandled_input(true)
	activated.emit(unit)


## Gibt die Steuerung ab. Unterklassen rufen super() auf.
func deactivate() -> void:
	var previous := unit
	set_physics_process(false)
	set_process_unhandled_input(false)
	unit = null
	deactivated.emit(previous)


func is_active() -> bool:
	return unit != null
