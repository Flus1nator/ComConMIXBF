class_name BuildRequirements
extends RefCounted
## Bauvoraussetzungen (reine Logik): Welche Gebäude fehlen dem Team noch?


## Erste fehlende Voraussetzung für `data` (oder null). `completed` = Daten der fertigen eigenen Gebäude.
static func missing(data: BuildingData, completed: Array) -> BuildingData:
	if data == null:
		return null
	for required: BuildingData in data.requires:
		if not completed.has(required):
			return required
	return null


## Text für die Oberfläche ("" = alles erfüllt).
static func problem_text(data: BuildingData, completed: Array) -> String:
	var lacking := missing(data, completed)
	return "" if lacking == null else "Benötigt: %s" % lacking.display_name
