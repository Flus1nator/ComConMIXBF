extends Node
## Autoload für Spieleinstellungen (Grafik und Audio). Lädt beim Start aus user://settings.cfg,
## wendet die Viewport-Werte an und meldet Änderungen per Signal (z. B. an WorldLighting).

## Die Grafikeinstellungen haben sich geändert.
signal graphics_changed(settings: GraphicsSettings)

## Eine Lautstärke hat sich geändert.
signal audio_changed(settings: AudioSettings)

var graphics := GraphicsSettings.new()
var audio := AudioSettings.new()


func _ready() -> void:
	graphics.load_from()
	apply_viewport()
	audio.load_from()
	audio.apply()


## Setzt die Lautstärke eines Busses (0–1), wendet sie an und speichert sie.
func set_volume(bus: StringName, value: float) -> void:
	audio.set_volume(bus, value)
	audio.apply()
	audio.save()
	audio_changed.emit(audio)


## Setzt Voreinstellung und Auflösungsskalierung, wendet sie an und speichert sie.
func set_graphics(preset: GraphicsSettings.Preset, render_scale: float) -> void:
	graphics.preset = preset
	graphics.render_scale = GraphicsSettings.clamp_render_scale(render_scale)
	apply_viewport()
	graphics.save()
	graphics_changed.emit(graphics)


## Wendet Kantenglättung und Auflösungsskalierung auf das Hauptfenster an.
func apply_viewport() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var values := graphics.values()
	viewport.msaa_3d = values["msaa"]
	viewport.use_taa = values["taa"]
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if values["fxaa"] else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.scaling_3d_scale = graphics.render_scale
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if graphics.render_scale < 0.999 \
		else Viewport.SCALING_3D_MODE_BILINEAR
	RenderingServer.directional_shadow_atlas_set_size(int(values["shadow_size"]), true)
