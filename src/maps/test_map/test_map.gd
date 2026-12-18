class_name TestMap
extends GameMap
## Testkarte aus Phase 1 (200 × 200 m) mit Hügel in der Mitte, zwei Teichen und Randhügeln.

## Halbe Kantenlänge und Höhe des Hügelplateaus in der Mitte.
const PLATEAU_HALF := 15.0
const PLATEAU_HEIGHT := 4.0


## Bodenhöhe: das Plateau in der Mitte, sonst flach.
func ground_height(x: float, z: float) -> float:
	return PLATEAU_HEIGHT if absf(x) <= PLATEAU_HALF and absf(z) <= PLATEAU_HALF else 0.0
