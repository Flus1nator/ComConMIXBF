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
## Sichtweiten-Dunst (Look klassischer Militär-Shooter): ab hier (m vor der Kamera) beginnt er …
@export var haze_begin: float = 70.0
## … und erreicht hier seine volle Stärke. In der Kommandoansicht wandern beide mit der Kamerahöhe nach hinten.
@export var haze_end: float = 380.0
## Größte Deckkraft des Dunsts in der Ferne (0 = aus, 1 = Horizont verschwindet ganz).
@export_range(0.0, 1.0) var haze_max: float = 0.85
## Farbstimmung: 0 = neutral, 1 = warm-staubig (Lichter gelblich, Schatten kühl).
@export_range(0.0, 1.0) var warmth: float = 0.5
## Farbsättigung des Bilds (unter 1 = entsättigt, gedeckte Militärfarben).
@export_range(0.5, 1.5) var saturation: float = 0.85


## Größte Kantenlänge (m).
func longest_side() -> float:
	return maxf(bounds.size.x, bounds.size.y)


## Größter Zoomabstand der Kommandokamera, damit die ganze Karte ins Bild passt (200 m → 210 m).
func camera_max_distance() -> float:
	return longest_side() * 1.05
