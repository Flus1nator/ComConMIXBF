class_name EconomyData
extends Resource
## Werte der Wirtschaft (Nachschub): Startguthaben, Einkommen, Einnehmen von Nachschubpunkten.

## Nachschub zu Spielbeginn.
@export var start_supply: int = 400
## Grundeinkommen pro Sekunde (immer).
@export var base_income: float = 2.0
## Zusätzliches Einkommen pro Sekunde je gehaltenem Nachschubpunkt.
@export var point_income: float = 3.0
## Sekunden, die ein einzelner Soldat braucht, um einen neutralen Punkt einzunehmen.
@export var capture_time: float = 8.0
## Radius (m), in dem Soldaten einen Nachschubpunkt einnehmen.
@export var capture_radius: float = 7.0
