class_name SoundLibrary
extends Resource
## Alle Geräusche des Spiels (AP 4.12). Balancing von Lautstärke und Reichweite ohne Codeänderung.

@export var entries: Array[SoundEntry] = []


## Eintrag zu `id` oder null.
func find(id: StringName) -> SoundEntry:
	for entry in entries:
		if entry != null and entry.id == id:
			return entry
	return null
