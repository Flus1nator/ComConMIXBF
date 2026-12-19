class_name HudStyle
extends RefCounted
## Gemeinsames Aussehen der Spielanzeigen (v0.7): nüchterne Militär-Optik wie in Shootern der Mitte 2000er,
## also helle, leicht grünliche Schrift auf halbdurchsichtigen dunklen Feldern mit feinem Rahmen.
## Reine Darstellung; Teamfarben (Blau/Rot) bleiben für Markierungen reserviert.

## Schriftfarbe der Anzeigen.
const TEXT := Color(0.86, 0.9, 0.8)
## Gedämpfte Schrift für Hinweise.
const TEXT_DIM := Color(0.68, 0.73, 0.64)
## Hintergrund der Felder.
const PANEL := Color(0.04, 0.06, 0.04, 0.58)
## Rahmen der Felder.
const BORDER := Color(0.55, 0.62, 0.5, 0.55)
## Hervorhebung (z. B. Sichtfeld auf der Minikarte).
const ACCENT := Color(0.92, 0.84, 0.45)


## Halbdurchsichtiges Feld mit feinem Rahmen und Innenabstand `padding` (px).
static func panel(padding: float = 8.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.border_color = BORDER
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	box.content_margin_left = padding + 2.0
	box.content_margin_right = padding + 2.0
	box.content_margin_top = padding * 0.6
	box.content_margin_bottom = padding * 0.6
	return box


## Gibt einem Label Schrift, Farbe und (optional) ein Feld im Anzeigenstil.
static func style_label(label: Label, font_size: int, with_panel: bool = true, color: Color = TEXT) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 3)
	if with_panel:
		label.add_theme_stylebox_override("normal", panel())
