class_name StatusMarkers
extends Node3D
## Zustandsanzeigen über und unter einer Einheit oder einem Gebäude (nur Darstellung):
## - Lebensbalken über dem Kopf: grün, schrumpft mit den Lebenspunkten, ab 20 % Rest rot.
##   Sichtbar, solange das Objekt ausgewählt ist (show_health).
## - Roter Kreis am Boden: das Objekt wird gerade angegriffen (set_targeted).
## Unit und Building hängen den Baustein in _ready selbst an; er liest nur die HealthComponent.

## Ab diesem Anteil (einschließlich) wird der Balken rot.
const LOW_HEALTH_RATIO := 0.2
const COLOR_OK := Color(0.15, 0.95, 0.2)
const COLOR_LOW := Color(1.0, 0.12, 0.08)
const COLOR_BACK := Color(0.0, 0.0, 0.0, 0.7)
const COLOR_TARGET := Color(1.0, 0.1, 0.05, 0.9)

## Breite des Balkens (m).
var bar_width: float = 1.6
## Höhe des Balkens über dem Ursprung (m).
var bar_height: float = 2.6
## Radius des roten Zielkreises (m).
var ring_radius: float = 1.0

var _health: HealthComponent
var _bar: Node3D
var _fill: MeshInstance3D
var _fill_mesh: QuadMesh
var _fill_material: StandardMaterial3D
var _ring: MeshInstance3D
var _show_health := false
var _targeted := false


## Anteil der Lebenspunkte (0 bis 1).
static func health_ratio(current: float, maximum: float) -> float:
	if maximum <= 0.0:
		return 0.0
	return clampf(current / maximum, 0.0, 1.0)


## Farbe des Lebensbalkens: grün, ab LOW_HEALTH_RATIO Rest rot.
static func bar_color(ratio: float) -> Color:
	return COLOR_LOW if ratio <= LOW_HEALTH_RATIO else COLOR_OK


## Richtet die Anzeigen ein. Vor oder nach dem Einhängen aufrufbar.
func setup(health: HealthComponent, width: float, height: float, radius: float) -> void:
	_health = health
	bar_width = width
	bar_height = height
	ring_radius = radius
	_build()
	if _health != null and not _health.health_changed.is_connected(_on_health_changed):
		_health.health_changed.connect(_on_health_changed)
	_refresh()


## Lebensbalken zeigen oder verstecken (z. B. bei Auswahl).
func show_health(value: bool) -> void:
	_show_health = value
	if _bar != null:
		_bar.visible = value
	_refresh()


## Roter Zielkreis: wird das Objekt gerade angegriffen?
func set_targeted(value: bool) -> void:
	_targeted = value
	if _ring != null:
		_ring.visible = value


func is_targeted() -> bool:
	return _targeted


func is_health_visible() -> bool:
	return _show_health


## Aktueller Anteil des Balkens (für Tests).
func get_fill_ratio() -> float:
	if _fill_mesh == null:
		return 0.0
	return _fill_mesh.size.x / maxf(bar_width, 0.001)


## Aktuelle Farbe des Balkens (für Tests).
func get_fill_color() -> Color:
	return _fill_material.albedo_color if _fill_material != null else Color.BLACK


func _build() -> void:
	if _bar != null:
		return
	_bar = Node3D.new()
	_bar.name = "HealthBar"
	_bar.position = Vector3(0, bar_height, 0)
	_bar.visible = _show_health
	add_child(_bar)
	var back := MeshInstance3D.new()
	var back_mesh := QuadMesh.new()
	back_mesh.size = Vector2(bar_width + 0.08, 0.26)
	back_mesh.material = _billboard_material(COLOR_BACK, 0)
	back.mesh = back_mesh
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(back)
	_fill = MeshInstance3D.new()
	_fill_mesh = QuadMesh.new()
	_fill_mesh.size = Vector2(bar_width, 0.18)
	_fill_material = _billboard_material(COLOR_OK, 1)
	_fill_mesh.material = _fill_material
	_fill.mesh = _fill_mesh
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(_fill)

	_ring = MeshInstance3D.new()
	_ring.name = "TargetRing"
	var torus := TorusMesh.new()
	torus.inner_radius = ring_radius * 1.05
	torus.outer_radius = ring_radius * 1.05 + maxf(0.12, ring_radius * 0.12)
	torus.rings = 32
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.albedo_color = COLOR_TARGET
	torus.material = ring_material
	_ring.mesh = torus
	_ring.position.y = 0.08
	_ring.scale = Vector3(1.0, 0.25, 1.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = _targeted
	add_child(_ring)


func _billboard_material(color: Color, priority: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	material.render_priority = priority
	material.albedo_color = color
	return material


func _refresh() -> void:
	if _fill_mesh == null or _health == null:
		return
	var ratio := health_ratio(_health.current_health, _health.max_health)
	var width := bar_width * ratio
	_fill_mesh.size.x = maxf(width, 0.001)
	# Linksbündig schrumpfen: Mitte um die fehlende halbe Breite nach links schieben.
	_fill_mesh.center_offset = Vector3(-(bar_width - width) * 0.5, 0.0, 0.001)
	_fill_material.albedo_color = bar_color(ratio)


func _on_health_changed(_current: float, _maximum: float) -> void:
	_refresh()
