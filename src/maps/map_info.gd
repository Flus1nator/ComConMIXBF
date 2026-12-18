class_name MapInfo
extends Resource
## Beschreibung einer Karte (AP 4.15): Anzeige im Hauptmenü, Grenzen für Kamera, Nebel und Minikarte, Licht.

@export var id: StringName
@export var display_name: String = "Karte"
@export_multiline var description: String = ""
## Szene der Karte (Wurzel erbt von GameMap).
@export_file("*.tscn") var scene_path: String
## Spielbare Fläche in x/z (Mitte der Karte liegt im Ursprung).
@export var bounds: Rect2 = Rect2(-100, -100, 200, 200)
## Tageszeit in Stunden (WorldLighting).
@export_range(5.0, 20.0) var time_of_day: float = 10.0
## Dichte des Bodendunsts.
@export_range(0.0, 0.05) var fog_density: float = 0.006
## Farbe des Dunsts.
@export var fog_color: Color = Color(0.62, 0.68, 0.74)


## Größte Kantenlänge (m).
func longest_side() -> float:
	return maxf(bounds.size.x, bounds.size.y)


## Größter Zoomabstand der Kommandokamera, damit die ganze Karte ins Bild passt (200 m → 210 m).
func camera_max_distance() -> float:
	return longest_side() * 1.05
