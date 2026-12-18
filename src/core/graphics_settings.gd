class_name GraphicsSettings
extends RefCounted
## Grafikqualität als reine Daten (Architekturregel 8): Voreinstellungen, Speichern und Laden.
## Angewendet wird sie vom Autoload `Settings` (Viewport) und von `WorldLighting` (Umgebung, Schatten).

enum Preset { LOW, MEDIUM, HIGH, ULTRA }

const PRESET_NAMES: Array[String] = ["Niedrig", "Mittel", "Hoch", "Ultra"]
const SETTINGS_PATH := "user://settings.cfg"
const MIN_RENDER_SCALE := 0.5
const MAX_RENDER_SCALE := 1.0

var preset: Preset = Preset.HIGH
## Auflösungsskalierung der 3D-Ansicht (0,5 bis 1,0). Unter 1 wird FSR zum Hochrechnen genutzt.
var render_scale: float = 1.0


## Alle Werte einer Voreinstellung. Schlüssel siehe Rückgabe; WorldLighting und Settings lesen sie.
static func preset_values(which: Preset) -> Dictionary:
	match which:
		Preset.LOW:
			return {"shadow_size": 2048, "shadow_cascades": 2, "shadow_distance": 120.0, "sdfgi": false,
				"ssao": false, "ssil": false, "ssr": false, "volumetric_fog": false, "glow": true, "taa": false,
				"msaa": Viewport.MSAA_DISABLED, "fxaa": true, "vegetation_density": 0.35}
		Preset.MEDIUM:
			return {"shadow_size": 4096, "shadow_cascades": 4, "shadow_distance": 200.0, "sdfgi": false,
				"ssao": true, "ssil": false, "ssr": false, "volumetric_fog": true, "glow": true, "taa": true,
				"msaa": Viewport.MSAA_DISABLED, "fxaa": false, "vegetation_density": 0.65}
		Preset.ULTRA:
			return {"shadow_size": 8192, "shadow_cascades": 4, "shadow_distance": 400.0, "sdfgi": true,
				"ssao": true, "ssil": true, "ssr": true, "volumetric_fog": true, "glow": true, "taa": true,
				"msaa": Viewport.MSAA_2X, "fxaa": false, "vegetation_density": 1.4}
		_:
			return {"shadow_size": 4096, "shadow_cascades": 4, "shadow_distance": 300.0, "sdfgi": true,
				"ssao": true, "ssil": false, "ssr": true, "volumetric_fog": true, "glow": true, "taa": true,
				"msaa": Viewport.MSAA_DISABLED, "fxaa": false, "vegetation_density": 1.0}


## Werte der aktuellen Voreinstellung.
func values() -> Dictionary:
	return preset_values(preset)


## Begrenzt die Auflösungsskalierung auf den erlaubten Bereich.
static func clamp_render_scale(value: float) -> float:
	return clampf(value, MIN_RENDER_SCALE, MAX_RENDER_SCALE)


## Speichert die Einstellungen in `path`. Gibt den Godot-Fehlercode zurück.
func save(path: String = SETTINGS_PATH) -> Error:
	var config := ConfigFile.new()
	config.load(path)  # andere Abschnitte (z. B. Audio) erhalten
	config.set_value("graphics", "preset", int(preset))
	config.set_value("graphics", "render_scale", render_scale)
	return config.save(path)


## Lädt die Einstellungen aus `path`. Fehlende oder kaputte Werte fallen auf die Standardwerte zurück.
func load_from(path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	var stored := int(config.get_value("graphics", "preset", int(Preset.HIGH)))
	preset = clampi(stored, 0, Preset.size() - 1) as Preset
	render_scale = clamp_render_scale(float(config.get_value("graphics", "render_scale", 1.0)))
