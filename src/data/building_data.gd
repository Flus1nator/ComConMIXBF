class_name BuildingData
extends Resource
## Werte eines Gebäudetyps (Architekturregel 7).

@export var display_name: String = "Gebäude"
@export_range(1.0, 100000.0) var max_health: float = 1000.0
## Baukosten in Nachschub.
@export var cost: int = 0
## Bauzeit in Sekunden.
@export var build_time: float = 0.0
## Größe des Gebäudes (Breite, Höhe, Tiefe) in Metern.
@export var size: Vector3 = Vector3(8, 4, 8)
## Kann das Gebäude Einheiten herstellen? Ein Team mit Produktion ist ohne Einheiten nicht besiegt.
@export var is_producer: bool = false
## Szene des Gebäudes (als Pfad, damit Szene und Daten sich nicht gegenseitig laden).
@export_file("*.tscn") var scene_path: String = ""
## Gebäude, die von hier aus errichtet werden können (z. B. vom Hauptquartier).
@export var build_options: Array[BuildingData] = []
## Voraussetzungen: Gebäudetypen, die das Team fertig gebaut haben muss.
@export var requires: Array[BuildingData] = []
