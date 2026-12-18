class_name WorldLighting
extends Node3D
## Licht und Atmosphäre einer Karte (AP 4.2): physikalischer Himmel, Sonne nach Tageszeit mit
## Kaskadenschatten, globale Beleuchtung (SDFGI), volumetrischer Nebel, SSAO/SSIL/SSR, AgX-Tonemapping.
## Die Qualität folgt den Grafikeinstellungen (Autoload `Settings`). Im Compatibility-Renderer (Demo-Video)
## fallen nicht unterstützte Effekte automatisch weg.

## Tageszeit in Stunden (0–24). 12 = Mittag, Sonne im Süden.
@export_range(0.0, 24.0, 0.1) var time_of_day: float = 10.0
## Himmelsrichtung der Mittagssonne (Grad um die Hochachse, 0 = Sonne steht im Süden, also bei +Z).
@export_range(-180.0, 180.0) var sun_azimuth_offset: float = 25.0
## Größte Sonnenhöhe am Mittag (Grad über dem Horizont).
@export_range(10.0, 90.0) var max_sun_elevation: float = 58.0
## Helligkeit der Sonne (Lux-ähnlich, an AgX angepasst).
@export var sun_energy: float = 2.2
## Dichte des Bodennebels / Dunsts (0 = klar).
@export_range(0.0, 0.1, 0.001) var fog_density: float = 0.006
## Farbe des Dunsts (leicht bläulich wirkt wie Luftperspektive).
@export var fog_color: Color = Color(0.72, 0.78, 0.86)

## Anteil der Kartendichte für den einfachen (exponentiellen) und den volumetrischen Nebel.
const FOG_SCALE := 0.25
const VOLUMETRIC_FOG_SCALE := 0.3

var environment: Environment
var world_environment: WorldEnvironment
var sun: DirectionalLight3D
var _sky_material: PhysicalSkyMaterial


func _ready() -> void:
	_build()
	apply_time_of_day()
	if has_node("/root/Settings"):
		var settings: Node = get_node("/root/Settings")
		settings.graphics_changed.connect(apply_quality)
		apply_quality(settings.get("graphics") as GraphicsSettings)
	else:
		apply_quality(GraphicsSettings.new())


## Übernimmt Tageszeit und Dunst einer Karte (AP 4.15).
func apply_map(info: MapInfo) -> void:
	if info == null:
		return
	time_of_day = info.time_of_day
	fog_density = info.fog_density
	fog_color = info.fog_color
	if environment != null:
		_apply_fog()
	apply_time_of_day()


## Dunst aus `fog_density`: Aus der Vogelperspektive blickt die Kamera durch 60–120 m Luft, deshalb wirkt
## der Dunst hier nur schwach (sonst liegt ein milchiger Schleier über dem Schlachtfeld). Die Ferne bleibt dunstig.
func _apply_fog() -> void:
	environment.fog_enabled = fog_density > 0.0
	environment.fog_density = fog_density * FOG_SCALE
	environment.fog_light_color = fog_color
	environment.volumetric_fog_density = fog_density * VOLUMETRIC_FOG_SCALE
	environment.volumetric_fog_albedo = fog_color


## Sonnenhöhe (Grad) zu einer Tageszeit: Aufgang 6 Uhr, höchster Stand 12 Uhr, Untergang 18 Uhr.
static func sun_elevation(hour: float, max_elevation: float) -> float:
	var day_part := (fposmod(hour, 24.0) - 6.0) / 12.0
	return sin(day_part * PI) * max_elevation


## Himmelsrichtung der Sonne (Grad um die Hochachse): morgens im Osten (+X), mittags im Süden, abends im Westen.
static func sun_azimuth(hour: float, offset: float) -> float:
	return (fposmod(hour, 24.0) - 12.0) * 15.0 + offset


## Basis einer DirectionalLight3D, deren Licht (-Z) von der Sonne zum Boden zeigt.
static func sun_basis(elevation_degrees: float, azimuth_degrees: float) -> Basis:
	var elevation := deg_to_rad(elevation_degrees)
	var azimuth := deg_to_rad(azimuth_degrees)
	# Richtung zur Sonne: mittags (Azimut 0) aus dem Süden (+Z), morgens aus dem Osten (+X).
	var to_sun := Vector3(sin(-azimuth) * cos(elevation) * -1.0, sin(elevation), cos(azimuth) * cos(elevation))
	var light_dir := -to_sun.normalized()
	var up := Vector3.UP if absf(light_dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	return Basis.looking_at(light_dir, up)


## Stellt die Sonne auf `time_of_day`. Nachts bleibt schwaches Mondlicht.
func apply_time_of_day() -> void:
	if sun == null:
		return
	var elevation := sun_elevation(time_of_day, max_sun_elevation)
	sun.basis = sun_basis(maxf(elevation, 8.0), sun_azimuth(time_of_day, sun_azimuth_offset))
	var daylight := clampf(elevation / 25.0, 0.0, 1.0)
	sun.light_energy = lerpf(0.15, sun_energy, daylight)
	# Tiefe Sonne: wärmeres Licht.
	sun.light_color = Color(1.0, 0.78, 0.55).lerp(Color(1.0, 0.97, 0.92), daylight)


## Wendet eine Grafikqualität an (Schatten, GI, Nebel, Bildschirmeffekte).
func apply_quality(settings: GraphicsSettings) -> void:
	if environment == null or settings == null:
		return
	var values := settings.values()
	var full_renderer := is_forward_plus()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(values["shadow_cascades"]) >= 4 \
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = float(values["shadow_distance"])
	environment.sdfgi_enabled = full_renderer and bool(values["sdfgi"])
	environment.ssao_enabled = full_renderer and bool(values["ssao"])
	environment.ssil_enabled = full_renderer and bool(values["ssil"])
	environment.ssr_enabled = full_renderer and bool(values["ssr"])
	environment.volumetric_fog_enabled = full_renderer and bool(values["volumetric_fog"])
	environment.glow_enabled = bool(values["glow"])


## Läuft der volle Renderer (Forward+)? Im Compatibility-Renderer gibt es kein SDFGI und keinen Volumennebel.
static func is_forward_plus() -> bool:
	var method := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	if DisplayServer.get_name() == "headless":
		return method == "forward_plus"
	return RenderingServer.get_current_rendering_method() == "forward_plus"


func _build() -> void:
	_sky_material = PhysicalSkyMaterial.new()
	_sky_material.rayleigh_coefficient = 2.0
	_sky_material.mie_coefficient = 0.006
	_sky_material.turbidity = 8.0
	_sky_material.ground_color = Color(0.25, 0.24, 0.2)
	_sky_material.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = _sky_material

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 1.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.0
	environment.ssao_radius = 1.5
	environment.ssao_intensity = 1.6
	environment.sdfgi_use_occlusion = true
	environment.sdfgi_cascades = 4
	environment.sdfgi_min_cell_size = 0.4
	environment.glow_intensity = 0.4
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 1.2
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_sky_affect = 0.2
	environment.fog_aerial_perspective = 0.5
	environment.volumetric_fog_length = 120.0
	_apply_fog()
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.12
	environment.adjustment_saturation = 1.12

	world_environment = WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	var attributes := CameraAttributesPractical.new()
	attributes.auto_exposure_enabled = false
	world_environment.camera_attributes = attributes
	add_child(world_environment)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_blend_splits = true
	sun.light_angular_distance = 0.5
	add_child(sun)
