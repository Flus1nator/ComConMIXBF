class_name StepMath
extends RefCounted
## Rechnungen zum Überwinden niedriger Kanten (testbar ohne Szene).

## Ab dieser Steilheit (Normalen-y kleiner) ist eine Fläche eine Kante statt eines Hangs.
const LEDGE_NORMAL_Y := 0.6


## Ist die getroffene Fläche eine Kante (fast senkrecht), die man übersteigen statt hinauffahren muss?
static func is_ledge(normal: Vector3) -> bool:
	return normal.length_squared() > 0.0001 and normal.normalized().y < LEDGE_NORMAL_Y
