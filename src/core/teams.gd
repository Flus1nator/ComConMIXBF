class_name Teams
extends RefCounted
## Teams und ihre Eigenschaften. Der Spieler führt immer Team BLUE.

enum Team { BLUE, RED }

const PLAYER_TEAM := Team.BLUE

const COLORS := {
	Team.BLUE: Color(0.08, 0.32, 1.0),
	Team.RED: Color(1.0, 0.12, 0.06),
}


## Grundton der Uniformen und Fahrzeuge: Blau trägt Waldtarn (oliv), Rot Wüstentarn (sand).
## Die Teamfarbe liegt nur als Hauch darüber; erkennbar sind Teams an Markierungen, Minikarte und Akzenten.
const UNIFORM_COLORS := {
	Team.BLUE: Color(0.33, 0.37, 0.26),
	Team.RED: Color(0.6, 0.52, 0.37),
}
## Anteil der Teamfarbe im Modellton.
const MODEL_TEAM_SHARE := 0.35


## Sind zwei Teams verfeindet?
static func are_enemies(a: Team, b: Team) -> bool:
	return a != b


static func color_of(team: Team) -> Color:
	return COLORS.get(team, Color.WHITE)


## Gedeckter Modellton eines Teams (Tarnfarbe mit Hauch Teamfarbe).
static func model_tint(team: Team) -> Color:
	var base: Color = UNIFORM_COLORS.get(team, Color(0.4, 0.4, 0.4))
	return base.lerp(color_of(team), MODEL_TEAM_SHARE)


static func name_of(team: Team) -> String:
	return "Blau" if team == Team.BLUE else "Rot"
