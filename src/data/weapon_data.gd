class_name WeaponData
extends Resource
## Werte einer Waffe (Architekturregel 7). Instanzen liegen unter src/data/weapons/.

@export var display_name: String = "Waffe"
## Schaden pro Treffer.
@export_range(0.0, 10000.0) var damage: float = 25.0
## Schüsse pro Sekunde.
@export_range(0.1, 50.0) var fire_rate: float = 8.0
## Reichweite in Metern.
@export_range(1.0, 5000.0) var max_range: float = 120.0
## Patronen pro Magazin.
@export_range(1, 500) var magazine_size: int = 30
## Nachladezeit in Sekunden.
@export_range(0.0, 20.0) var reload_time: float = 2.0
## Streuung als halber Öffnungswinkel in Grad (0 = exakt).
@export_range(0.0, 45.0) var spread_degrees: float = 0.8
## Faktor auf die Streuung beim Zielen mit Zoom (Taste `aim`), z. B. 0,5 = halbe Streuung.
@export_range(0.0, 1.0) var aim_spread_factor: float = 0.5
## true = Dauerfeuer bei gehaltener Taste, false = ein Schuss pro Druck.
@export var automatic: bool = true
## Faktor für Schaden an Gebäuden (Gewehre richten wenig aus, Kanonen viel).
@export_range(0.0, 10.0) var building_damage_factor: float = 1.0
## Faktor für Schaden an Fahrzeugen (Gewehre prallen an Panzerung fast ab).
@export_range(0.0, 10.0) var vehicle_damage_factor: float = 1.0
## Faktor für Schaden an Luftfahrzeugen (0 = kann sie nicht bekämpfen; ersetzt den Fahrzeugfaktor).
@export_range(0.0, 10.0) var air_damage_factor: float = 1.0
## Faktor für Schaden an Bodeneinheiten (Flugabwehr trifft am Boden schlecht; 0 = nur Luftziele).
@export_range(0.0, 10.0) var ground_damage_factor: float = 1.0
## Radius des Flächenschadens in Metern (0 = kein Flächenschaden).
@export_range(0.0, 50.0) var splash_radius: float = 0.0
## Flächenschaden im Zentrum, fällt zum Rand linear auf 0.
@export_range(0.0, 10000.0) var splash_damage: float = 0.0
## Geschossgeschwindigkeit in m/s (0 = Hitscan: Treffer sofort, ohne Flugzeit).
@export_range(0.0, 2000.0) var projectile_speed: float = 0.0
## Faktor auf die Schwerkraft für den Geschossabfall (nur bei Projektilen).
@export_range(0.0, 5.0) var gravity_scale: float = 1.0
## Indirektes Feuer (Artillerie): Bogenschuss ohne Sichtlinie, KI zielt mit Abschusswinkel statt direkt.
@export var indirect: bool = false
## Mindestreichweite in Metern (näher kann die Waffe nicht wirken).
@export_range(0.0, 1000.0) var min_range: float = 0.0


## Hat die Waffe Sprengwirkung (Flächenschaden)? Nur solche Waffen beschädigen z. B. Panzersperren.
func is_explosive() -> bool:
	return splash_radius > 0.0 and splash_damage > 0.0


## Kann die Waffe Luftfahrzeuge bekämpfen?
func can_hit_air() -> bool:
	return air_damage_factor > 0.0


## Kann die Waffe Bodeneinheiten bekämpfen?
func can_hit_ground() -> bool:
	return ground_damage_factor > 0.0
## Schussgeräusch (Eintrag in der SoundLibrary, leer = still).
@export var fire_sound: StringName = &""
