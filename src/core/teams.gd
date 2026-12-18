class_name Teams
extends RefCounted
## Teams und ihre Eigenschaften. Der Spieler führt immer Team BLUE.

enum Team { BLUE, RED }

const PLAYER_TEAM := Team.BLUE

const COLORS := {
	Team.BLUE: Color(0.08, 0.32, 1.0),
	Team.RED: Color(1.0, 0.12, 0.06),
}


## Sind zwei Teams verfeindet?
static func are_enemies(a: Team, b: Team) -> bool:
	return a != b


static func color_of(team: Team) -> Color:
	return COLORS.get(team, Color.WHITE)


static func name_of(team: Team) -> String:
	return "Blau" if team == Team.BLUE else "Rot"
