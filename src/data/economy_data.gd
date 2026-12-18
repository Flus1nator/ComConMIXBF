class_name EconomyData
extends Resource
## Werte der Wirtschaft: zwei Rohstoffe, Einkommen, Einnehmen von Nachschubpunkten.
##
## Geld bezahlt Truppen und Gebäude und kommt stetig (Grundeinkommen + Nachschubpunkte).
## Metall bezahlt Fahrzeuge und kommt nur durch Bergung zerstörter feindlicher Fahrzeuge
## (plus eine kleine Notreserve, damit ein Team nie ganz ohne Fahrzeuge dasteht).

@export_group("Geld")
## Geld zu Spielbeginn.
@export var start_money: int = 3000
## Höchstes Guthaben: darüber verfällt Einkommen (zwingt zum Ausgeben, verhindert Horten).
@export var money_cap: int = 6000
## Grundeinkommen pro Sekunde (immer).
@export var base_income: float = 2.5
## Zusätzliches Einkommen pro Sekunde je gehaltenem Nachschubpunkt.
@export var point_income: float = 3.0

@export_group("Metall")
## Metall zu Spielbeginn.
@export var start_metal: int = 900
## Höchster Metallvorrat (Bergung darüber verfällt).
@export var metal_cap: int = 1800
## Notreserve: Unter diesem Vorrat kommt langsam Metall nach, aber nie darüber hinaus.
@export var metal_reserve: int = 150
## Metall pro Sekunde, solange der Vorrat unter der Notreserve liegt (0 = keine Notreserve).
@export var metal_reserve_rate: float = 1.0
## Anteil der Metallkosten eines zerstörten feindlichen Fahrzeugs, der geborgen wird (0..1).
@export_range(0.0, 1.0) var salvage_share: float = 0.6

@export_group("Karte")
## Sekunden, die ein einzelner Soldat braucht, um einen neutralen Punkt einzunehmen.
@export var capture_time: float = 8.0
## Radius (m), in dem Soldaten einen Nachschubpunkt einnehmen.
@export var capture_radius: float = 7.0
## Neue Gebäude müssen so nah (m) an einem eigenen Gebäude stehen.
@export var build_radius: float = 40.0
