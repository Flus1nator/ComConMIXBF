class_name SupplyHud
extends Label
## Zeigt Geld (mit Einkommen) und Metall des Spielerteams oben rechts (beide Modi).
## Geborgenes Metall blendet kurz einen Hinweis ein.

## Wie lange der Bergungshinweis sichtbar bleibt (s).
const SALVAGE_NOTE_TIME := 3.0

## Wirtschaft der Partie (von der Hauptszene gesetzt).
var economy: MatchEconomy:
	set(value):
		economy = value
		if economy != null and not economy.metal_salvaged.is_connected(_on_metal_salvaged):
			economy.metal_salvaged.connect(_on_metal_salvaged)

var _note := ""
var _note_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 20)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 6)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _process(delta: float) -> void:
	if economy == null or economy.get_team(Teams.PLAYER_TEAM) == null:
		return
	var team := Teams.PLAYER_TEAM
	var account := economy.get_team(team)
	text = format_resources(account.money, economy.income_of(team), economy.points_held(team), account.metal,
		account.data.metal_cap)
	if _note_left > 0.0:
		_note_left -= delta
		text += "\n" + _note


## Anzeige, z. B. "Geld 412  (+5.5/s · 1 Punkt)   Metall 300 / 1200".
static func format_resources(money: float, income_per_second: float, points: int, metal: float,
		metal_cap: int) -> String:
	var point_text := "1 Punkt" if points == 1 else "%d Punkte" % points
	return "Geld %d  (+%s/s · %s)   Metall %d / %d" % [floori(money), _format_rate(income_per_second), point_text,
		floori(metal), metal_cap]


static func _format_rate(rate: float) -> String:
	if is_equal_approx(rate, roundf(rate)):
		return str(roundi(rate))
	return "%.1f" % rate


func _on_metal_salvaged(team: Teams.Team, amount: int) -> void:
	if team != Teams.PLAYER_TEAM:
		return
	_note = "+%d Metall geborgen" % amount
	_note_left = SALVAGE_NOTE_TIME
