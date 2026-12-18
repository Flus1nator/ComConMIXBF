class_name MatchRules
extends RefCounted
## Siegbedingung (Architekturregel 8).
## Ein Team ist besiegt, wenn sein Hauptquartier zerstört ist oder es weder Einheiten
## noch Produktionsgebäude mehr hat. Gewinner ist das einzige nicht besiegte Team.

const NO_WINNER := -1


## Siegerteam oder NO_WINNER. counts: Team → Anzahl lebender Einheiten.
## Sind beide Teams ausgelöscht (gleichzeitig), gibt es keinen Sieger.
static func winner(counts: Dictionary) -> int:
	var alive: Array = []
	for team: Variant in counts:
		if int(counts[team]) > 0:
			alive.append(team)
	if alive.size() == 1 and counts.size() > 1:
		return int(alive[0])
	return NO_WINNER


## Ist ein Team mit diesem Stand besiegt?
static func is_defeated(units_alive: int, has_hq: bool, producers: int) -> bool:
	return not has_hq or (units_alive <= 0 and producers <= 0)


## Siegerteam oder NO_WINNER. states: Team → {"units": int, "hq": bool, "producers": int}.
## Fehlende Einträge zählen als 0 bzw. false.
static func winner_from_states(states: Dictionary) -> int:
	var counts: Dictionary = {}
	for team: Variant in states:
		var state: Dictionary = states[team]
		var defeated := is_defeated(int(state.get("units", 0)), bool(state.get("hq", false)), int(state.get("producers", 0)))
		counts[team] = 0 if defeated else 1
	return winner(counts)


## Meldung für den Spieler (aus Sicht von Teams.PLAYER_TEAM).
static func result_text(winning_team: int) -> String:
	if winning_team == Teams.PLAYER_TEAM:
		return "Sieg! Der Gegner ist besiegt."
	return "Niederlage! Deine Basis ist gefallen."
