class_name BuildingData
extends Resource
## Werte eines Gebäudetyps (Architekturregel 7).

@export var display_name: String = "Gebäude"
@export_range(1.0, 100000.0) var max_health: float = 1000.0
## Baukosten in Geld.
@export var cost: int = 0
## Bauzeit in Sekunden.
@export var build_time: float = 0.0
## Größe des Gebäudes (Breite, Höhe, Tiefe) in Metern.
@export var size: Vector3 = Vector3(8, 4, 8)
## Aussehen (BuildingVisuals): &"hq", &"barracks", &"factory", &"airfield"; leer = schlichter Block.
@export var visual_style: StringName = &""
## Kann das Gebäude Einheiten herstellen? Ein Team mit Produktion ist ohne Einheiten nicht besiegt.
@export var is_producer: bool = false
## Nur Waffen mit Sprengwirkung beschädigen das Gebäude (Panzersperre); Gewehre prallen ab.
@export var explosive_only: bool = false
## Sekunden, die ein feindlicher Soldat direkt daneben zum Abbauen braucht (0 = nicht abbaubar).
## Mehrere Soldaten bauen schneller ab (höchstens Building.MAX_DISMANTLERS).
@export var dismantle_time: float = 0.0
## Verteidigungsbauwerk: darf auch nahe gehaltener Nachschubpunkte stehen, nicht nur an der Basis.
@export var is_defense: bool = false
## Szene des Gebäudes (als Pfad, damit Szene und Daten sich nicht gegenseitig laden). Eine Szene mit
## DefenseStructure als Wurzel wird als stationäre Einheit errichtet (Schützengraben, Geschützturm).
@export_file("*.tscn") var scene_path: String = ""
## Gebäude, die von hier aus errichtet werden können (z. B. vom Hauptquartier).
@export var build_options: Array[BuildingData] = []
## Voraussetzungen: Gebäudetypen, die das Team fertig gebaut haben muss.
@export var requires: Array[BuildingData] = []
