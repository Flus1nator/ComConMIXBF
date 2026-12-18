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
## true = Dauerfeuer bei gehaltener Taste, false = ein Schuss pro Druck.
@export var automatic: bool = true
## Faktor für Schaden an Gebäuden (Gewehre richten wenig aus, Kanonen viel).
@export_range(0.0, 10.0) var building_damage_factor: float = 1.0
