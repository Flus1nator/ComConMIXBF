class_name ScopeOverlay
extends Control
## Zielfernrohr-Ansicht: schwarzer Rand mit Fadenkreuz, solange die übernommene Einheit mit
## starkem Zoom zielt (aim_fov unter SCOPE_FOV). Liest nur den Zustand, ändert nichts.

## Ab diesem Zoom (Grad Sichtfeld) gilt eine Waffe als Zielfernrohr.
const SCOPE_FOV := 20.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(_delta: float) -> void:
	var scoped := is_scoped(ModeManager.possessed_unit as Unit)
	if scoped != visible:
		visible = scoped
	if visible:
		queue_redraw()


## Zeigt `unit` gerade durch ein Zielfernrohr?
static func is_scoped(unit: Unit) -> bool:
	if unit == null or not is_instance_valid(unit) or unit.data == null:
		return false
	return unit.wants_aim and unit.data.aim_fov > 0.0 and unit.data.aim_fov < SCOPE_FOV


func _draw() -> void:
	var area := get_rect().size
	var center := area * 0.5
	var radius := minf(area.x, area.y) * 0.42
	var black := Color(0, 0, 0, 1)
	# Rand außerhalb des Kreises als breiter Ring zeichnen.
	var thickness := maxf(area.x, area.y)
	draw_arc(center, radius + thickness * 0.5, 0.0, TAU, 96, black, thickness)
	var line := Color(0, 0, 0, 0.85)
	draw_line(center - Vector2(radius, 0), center + Vector2(radius, 0), line, 2.0)
	draw_line(center - Vector2(0, radius), center + Vector2(0, radius), line, 2.0)
	draw_circle(center, 2.5, Color(0.9, 0.1, 0.1))
