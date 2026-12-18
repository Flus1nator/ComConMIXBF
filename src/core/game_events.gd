extends Node
## Autoload "GameEvents": globale Spielereignisse (Architekturregel 6).
## Sparsam verwenden: nur für Ereignisse, die viele unabhängige Systeme betreffen.

## Eine Einheit ist gestorben (HUD, KI, Siegbedingung, ModeManager hören zu).
@warning_ignore("unused_signal")
signal unit_died(unit: Node3D)

## Die Partie ist entschieden. team = Index des Siegerteams.
@warning_ignore("unused_signal")
signal match_ended(winning_team: int)

## Ein Gebäude wurde zerstört.
@warning_ignore("unused_signal")
signal building_destroyed(building: Node3D)

## Eine Explosion ist eingeschlagen (Kamerawackeln, später Funk). radius = sichtbarer Radius in m.
@warning_ignore("unused_signal")
signal explosion_happened(position: Vector3, radius: float)
