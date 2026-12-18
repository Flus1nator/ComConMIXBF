class_name SoundEntry
extends Resource
## Ein Geräusch der SoundLibrary (AP 4.12): mehrere Varianten, Bus, Lautstärke und Grenzen.

@export var id: StringName
## Pfade zu den Varianten (zufällig gewählt). Fehlende Dateien werden übersprungen.
@export var paths: PackedStringArray = []
@export var bus: StringName = &"SFX"
@export_range(-40.0, 12.0) var volume_db: float = 0.0
## Zufällige Tonhöhenabweichung (0.08 = ±8 %), damit Wiederholungen nicht gleich klingen.
@export_range(0.0, 0.5) var pitch_variance: float = 0.06
## Hörweite in Metern (3D).
@export var max_distance: float = 120.0
## Höchstens so viele gleichzeitige Wiedergaben (z. B. Dauerfeuer vieler MGs).
@export_range(1, 64) var max_voices: int = 8
@export var loop: bool = false
