class_name RadioCallouts
extends CanvasLayer
## Funksprüche (AP 4.14): kurze Meldungen mit Funkknacken und Untertitel bei wichtigen Ereignissen
## (eigene Verluste, Abschüsse, Nachschubpunkte, Sieg/Niederlage). Reine Darstellung.
##
## Echte Sprachaufnahmen gibt es noch nicht; die Meldung steht als Untertitel im Bild und das Funkgeräusch
## läuft auf dem Bus „Voice“.

const SQUELCH := &"radio_squelch"
## Mindestabstand gleicher Meldungen (s), damit Dauergefechte nicht spammen.
const COOLDOWN := 6.0
const SHOW_TIME := 3.5

var _label: Label
var _last_time: Dictionary = {}
var _hide_left: float = 0.0
var _clock: float = 0.0
var _watched_points: Array[SupplyPoint] = []


func _ready() -> void:
	layer = 5
	_label = Label.new()
	_label.name = "Subtitle"
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.75))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 6)
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = -300
	_label.offset_right = 300
	_label.offset_top = -150
	_label.offset_bottom = -120
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.visible = false
	add_child(_label)
	GameEvents.unit_died.connect(_on_unit_died)
	GameEvents.building_destroyed.connect(_on_building_destroyed)
	GameEvents.match_ended.connect(_on_match_ended)
	_connect_supply_points.call_deferred()


func _process(delta: float) -> void:
	_clock += delta
	if _hide_left > 0.0:
		_hide_left -= delta
		if _hide_left <= 0.0:
			_label.visible = false


## Meldungstext zu einem Ereignis aus Sicht des Spielerteams, leer = keine Meldung.
static func text_for(event: StringName, own: bool, detail: String = "") -> String:
	match event:
		&"unit_lost":
			return ("Wir haben %s verloren!" % detail) if own else ("Feindliche Einheit ausgeschaltet: %s." % detail)
		&"building_lost":
			return ("Gebäude verloren: %s!" % detail) if own else ("Feindliches Gebäude zerstört: %s." % detail)
		&"point_taken":
			return ("Nachschubpunkt %s gesichert." % detail) if own else ("Feind hat Nachschubpunkt %s erobert!" % detail)
		&"victory":
			return "Sieg! Der Gegner ist geschlagen."
		&"defeat":
			return "Wir sind geschlagen. Rückzug!"
		&"order_ack":
			return "Verstanden, rücken vor."
		&"base_attacked":
			return "Basis wird angegriffen!"
	return ""


## Zeigt eine Meldung, wenn sie nicht gerade erst kam. Gibt true zurück, wenn sie gezeigt wurde.
func say(key: String, text: String) -> bool:
	if text.is_empty():
		return false
	if _last_time.has(key) and _clock - float(_last_time[key]) < COOLDOWN:
		return false
	_last_time[key] = _clock
	_label.text = "Funk: " + text
	_label.visible = true
	_hide_left = SHOW_TIME
	Sfx.play_ui(self, SQUELCH)
	return true


## Meldet „Verstanden“ auf Marschbefehle des Spielers (Signal von CommandOrders).
func watch_orders(orders: CommandOrders) -> void:
	if orders != null and not orders.move_ordered.is_connected(_on_move_ordered):
		orders.move_ordered.connect(_on_move_ordered)


## Meldet Treffer auf das eigene HQ (mit Abklingzeit).
func watch_headquarters(hq: Building) -> void:
	if hq == null or hq.health == null:
		return
	hq.health.damaged.connect(func(_amount: float, _source: Node) -> void:
		say("base_attacked", text_for(&"base_attacked", true)))


## Aktueller Untertitel (für Tests).
func get_subtitle() -> String:
	return _label.text if _label.visible else ""


func _on_move_ordered(units: Array, _target: Vector3) -> void:
	# Die KI nutzt dieselben Befehle; nur Befehle an eigene Einheiten bestätigen.
	var first := units[0] as Unit if not units.is_empty() else null
	if first != null and first.team == Teams.PLAYER_TEAM:
		say("order_ack", text_for(&"order_ack", true))


func _on_unit_died(unit: Node3D) -> void:
	var dead := unit as Unit
	if dead == null or dead.data == null:
		return
	var own := dead.team == Teams.PLAYER_TEAM
	# Feindliche Infanterie fällt zu oft für eine eigene Meldung; nur Fahrzeuge und Stellungen melden.
	if not own and not (dead.data.is_vehicle or dead.data.is_structure):
		return
	say("unit_%s_%s" % [own, dead.data.display_name], text_for(&"unit_lost", own, dead.data.display_name))


func _on_building_destroyed(building: Node3D) -> void:
	var lost := building as Building
	if lost == null or lost.data == null:
		return
	var own := lost.team == Teams.PLAYER_TEAM
	say("building_%s_%s" % [own, lost.name], text_for(&"building_lost", own, lost.data.display_name))


func _on_match_ended(winning_team: int) -> void:
	_last_time.clear()
	say("end", text_for(&"victory" if winning_team == Teams.PLAYER_TEAM else &"defeat", true))


func _connect_supply_points() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("supply_points"):
		var point := node as SupplyPoint
		if point == null or point in _watched_points:
			continue
		_watched_points.append(point)
		point.owner_changed.connect(func(new_owner: int) -> void:
			if new_owner < 0:
				return
			var own := new_owner == Teams.PLAYER_TEAM
			say("point_%s_%s" % [point.name, own], text_for(&"point_taken", own, point.display_name)))
