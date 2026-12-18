class_name SupplyHud
extends Label
## Zeigt Nachschub und Einkommen des Spielerteams oben rechts (beide Modi).

## Wirtschaft der Partie (von der Hauptszene gesetzt).
var economy: MatchEconomy


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 20)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 6)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _process(_delta: float) -> void:
	if economy == null or economy.get_team(Teams.PLAYER_TEAM) == null:
		return
	var team := Teams.PLAYER_TEAM
	text = format_supply(economy.get_team(team).supply, economy.income_of(team), economy.points_held(team))


## Anzeige, z. B. "Nachschub 412  (+5/s · 1 Punkt)".
static func format_supply(supply: float, income_per_second: float, points: int) -> String:
	var point_text := "1 Punkt" if points == 1 else "%d Punkte" % points
	return "Nachschub %d  (+%s/s · %s)" % [floori(supply), _format_rate(income_per_second), point_text]


static func _format_rate(rate: float) -> String:
	if is_equal_approx(rate, roundf(rate)):
		return str(roundi(rate))
	return "%.1f" % rate
