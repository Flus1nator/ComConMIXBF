extends GutTest
## Tests für MatchRules (Siegbedingung, AP 1.15).


func test_no_winner_while_both_alive() -> void:
	assert_eq(MatchRules.winner({Teams.Team.BLUE: 3, Teams.Team.RED: 1}), MatchRules.NO_WINNER)


func test_winner_when_other_team_is_gone() -> void:
	assert_eq(MatchRules.winner({Teams.Team.BLUE: 2, Teams.Team.RED: 0}), Teams.Team.BLUE)
	assert_eq(MatchRules.winner({Teams.Team.BLUE: 0, Teams.Team.RED: 4}), Teams.Team.RED)


func test_no_winner_if_both_gone() -> void:
	assert_eq(MatchRules.winner({Teams.Team.BLUE: 0, Teams.Team.RED: 0}), MatchRules.NO_WINNER)


func test_single_team_is_no_match() -> void:
	assert_eq(MatchRules.winner({Teams.Team.BLUE: 3}), MatchRules.NO_WINNER)


func test_result_text_from_player_view() -> void:
	assert_string_contains(MatchRules.result_text(Teams.PLAYER_TEAM), "Sieg")
	assert_string_contains(MatchRules.result_text(Teams.Team.RED), "Niederlage")


func test_debug_overlay_text() -> void:
	var overlay_script := preload("res://src/ui/debug_overlay.gd")
	var text: String = overlay_script.build_text(59.6, "Kommando", [])
	assert_string_contains(text, "FPS: 60")
	assert_string_contains(text, "Modus: Kommando")
	assert_string_contains(text, "Einheiten: 0")
