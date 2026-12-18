class_name UnitData
extends Resource
## Werte eines Einheitentyps (Architekturregel 7: Balancing ohne Codeänderung).
## Instanzen liegen als .tres unter src/data/units/.

@export var display_name: String = "Einheit"
## Rolle für die Truppenplanung der KI (infantry, sniper, tank, artillery, air_defense, helicopter, jet, defense).
@export var role: StringName = &"infantry"
@export_range(1.0, 10000.0) var max_health: float = 100.0
## Gehtempo in m/s.
@export_range(0.0, 100.0) var move_speed: float = 5.0
## Faktor beim Sprinten.
@export_range(1.0, 3.0) var sprint_multiplier: float = 1.6
## Beschleunigung in m/s², wie schnell das Zieltempo erreicht wird.
@export_range(0.1, 200.0) var acceleration: float = 40.0
## Sprunggeschwindigkeit nach oben in m/s (0 = kann nicht springen).
@export_range(0.0, 20.0) var jump_velocity: float = 4.5
## Höchste Kante in Metern, über die die Einheit ohne Sprung steigt (passt zu `agent_max_climb` der Navmeshes).
@export_range(0.0, 1.0) var step_height: float = 0.6
## Drehgeschwindigkeit des Körpers in Grad/s, wenn die KI steuert.
@export_range(1.0, 1080.0) var turn_speed: float = 540.0

## Sichtfeld beim Zielen (Taste `aim`) in Grad; 0 = kein Zoom.
@export_range(0.0, 120.0) var aim_fov: float = 0.0

@export_group("Fahrzeug")
## Gepanzert: Waffen nutzen den vehicle_damage_factor. Gilt für Fahrzeuge und auch für Bauwerke
## (Sandsäcke, Beton), damit Gewehre ihnen kaum schaden.
@export var is_vehicle: bool = false
## Drehgeschwindigkeit des Turms in Grad pro Sekunde.
@export_range(1.0, 720.0) var turret_turn_speed: float = 90.0

@export_group("Bauwerk")
## Stationäre Verteidigung (Schützengraben, Geschützturm): bewegt sich nie, nimmt keine Marschbefehle an
## und gehört nicht zu Angriffswellen der KI. Wird über das Baumenü errichtet, kann aber übernommen werden.
@export var is_structure: bool = false

@export_group("Luftfahrzeug")
## Fliegt (keine Schwerkraft im Flug, Höhe über vertical_input, KI hält Reiseflughöhe).
@export var is_aircraft: bool = false
## Steig-/Sinkgeschwindigkeit in m/s.
@export_range(0.0, 50.0) var climb_speed: float = 6.0
## Flughöhe über Grund, die die KI hält (m).
@export_range(0.0, 200.0) var cruise_altitude: float = 22.0
## Höchste Flughöhe über Grund (m).
@export_range(1.0, 500.0) var max_altitude: float = 60.0
## Mindestgeschwindigkeit in m/s (0 = kann schweben, z. B. Hubschrauber; > 0 = Flugzeug).
@export_range(0.0, 200.0) var min_speed: float = 0.0
@export_group("Produktion")
## Kosten in Geld.
@export var cost: int = 100
## Kosten in Metall (Fahrzeuge; Metall gibt es nur durch zerstörte feindliche Fahrzeuge).
@export var metal_cost: int = 0
## Bauzeit in Sekunden.
@export_range(0.1, 300.0) var build_time: float = 6.0
## Szene der Einheit (als Pfad, damit Szene und Daten sich nicht gegenseitig laden).
@export_file("*.tscn") var scene_path: String = ""

@export_group("KI")
## Sichtweite der KI in Metern (Ziele werden nur bis hier erkannt).
@export_range(1.0, 1000.0) var sight_range: float = 60.0
## Reaktionszeit in Sekunden, bevor die KI auf ein neues Ziel schießt.
@export_range(0.0, 5.0) var reaction_time: float = 0.5
## Zielfehler der KI in Grad (zusätzlich zur Waffenstreuung).
@export_range(0.0, 20.0) var aim_error_degrees: float = 2.0
## Motor- oder Rotorgeräusch als Schleife (Eintrag in der SoundLibrary, leer = keins).
@export var engine_sound: StringName = &""

## --- Modell (Phase 4, AP 4.7–4.9) ---
## Importiertes 3D-Modell; ohne Modell bleibt die Platzhaltergrafik.
@export var model_scene: PackedScene
## Zielgröße in Metern: längste waagrechte Seite (bei Soldaten die Höhe, siehe model_fit_height).
@export var model_length: float = 6.0
## Drehung des Modells um die Hochachse, damit seine Front nach -Z zeigt.
@export var model_yaw_degrees: float = 0.0
## Soldaten werden auf die Höhe statt auf die Länge eingepasst.
@export var model_fit_height: bool = false
## Teile oberhalb dieses Anteils der Modellhöhe gehören zum Turm und drehen mit (0 = kein Turm).
@export_range(0.0, 1.0) var model_turret_split: float = 0.0
## Rotor als eigenes Modell im selben Koordinatensystem wie model_scene (Hubschrauber).
@export var rotor_model_scene: PackedScene

