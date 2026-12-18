class_name MatchRules
extends RefCounted
## Siegbedingung der Testpartie (Architekturregel 8): Ein Team gewinnt, sobald das
## andere keine lebenden Einheiten mehr hat.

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


## Meldung für den Spieler (aus Sicht von Teams.PLAYER_TEAM).
static func result_text(winning_team: int) -> String:
	if winning_team == Teams.PLAYER_TEAM:
		return "Sieg! Alle Gegner sind besiegt."
	return "Niederlage! Alle eigenen Einheiten sind gefallen."
