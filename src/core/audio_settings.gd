class_name AudioSettings
extends RefCounted
## Lautstärken je Audiobus (AP 4.12), 0 bis 1 linear. Gespeichert im Abschnitt „audio“ von user://settings.cfg.

const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Ambience", &"Voice"]
const BUS_LABELS := {
	&"Master": "Gesamt", &"Music": "Musik", &"SFX": "Effekte", &"Ambience": "Umgebung", &"Voice": "Funk",
}
const DEFAULTS := {&"Master": 0.8, &"Music": 0.5, &"SFX": 0.9, &"Ambience": 0.7, &"Voice": 0.9}

var volumes: Dictionary = DEFAULTS.duplicate()


## Lineare Lautstärke (0–1) in Dezibel; 0 wird stumm (-80 dB).
static func linear_to_bus_db(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return -80.0 if clamped <= 0.001 else linear_to_db(clamped)


## Lautstärke eines Busses (0–1).
func get_volume(bus: StringName) -> float:
	return float(volumes.get(bus, 1.0))


## Setzt die Lautstärke eines bekannten Busses (wird auf 0–1 begrenzt).
func set_volume(bus: StringName, value: float) -> void:
	if bus in BUSES:
		volumes[bus] = clampf(value, 0.0, 1.0)


## Speichert die Lautstärken, andere Abschnitte bleiben erhalten.
func save(path: String = GraphicsSettings.SETTINGS_PATH) -> Error:
	var config := ConfigFile.new()
	config.load(path)
	for bus in BUSES:
		config.set_value("audio", String(bus), get_volume(bus))
	return config.save(path)


## Lädt die Lautstärken; fehlende oder kaputte Werte bleiben auf dem Standard.
func load_from(path: String = GraphicsSettings.SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	for bus in BUSES:
		var stored: Variant = config.get_value("audio", String(bus), DEFAULTS[bus])
		if stored is float or stored is int:
			set_volume(bus, float(stored))


## Überträgt die Lautstärken auf den AudioServer.
func apply() -> void:
	for bus in BUSES:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, linear_to_bus_db(get_volume(bus)))
