class_name MatchSettings
extends RefCounted
## Einstellungen für das nächste Gefecht (vom Hauptmenü gesetzt, von der Partie gelesen).

enum Difficulty { EASY, NORMAL, HARD }

const DIFFICULTY_NAMES := ["Leicht", "Normal", "Schwer"]

static var difficulty: Difficulty = Difficulty.NORMAL


## Einkommensfaktor des KI-Teams.
static func ai_income_multiplier(level: Difficulty) -> float:
	return [0.75, 1.0, 1.35][level]


## Sekunden zwischen zwei Entscheidungen des KI-Kommandanten.
static func ai_think_interval(level: Difficulty) -> float:
	return [2.5, 1.5, 1.0][level]
