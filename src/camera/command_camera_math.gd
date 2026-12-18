class_name CommandCameraMath
extends RefCounted
## Reine Rechenfunktionen der Kommandokamera (Architekturregel 8: testbar ohne Szene).


## Begrenzt eine Position (x/z) auf ein Rechteck in der Bodenebene.
## bounds.position = (min_x, min_z), bounds.size = (Breite x, Tiefe z).
static func clamp_to_bounds(position: Vector3, bounds: Rect2) -> Vector3:
	var end := bounds.end
	return Vector3(
		clampf(position.x, bounds.position.x, end.x),
		position.y,
		clampf(position.z, bounds.position.y, end.y))


## Neue Ziel-Zoomdistanz nach `steps` Mausradschritten (positiv = hineinzoomen).
static func zoom_distance(current: float, steps: float, step_size: float,
		min_distance: float, max_distance: float) -> float:
	return clampf(current - steps * step_size, min_distance, max_distance)


## Zoomanteil 0 (ganz nah) bis 1 (ganz fern).
static func zoom_ratio(distance: float, min_distance: float, max_distance: float) -> float:
	if is_equal_approx(min_distance, max_distance):
		return 0.0
	return clampf((distance - min_distance) / (max_distance - min_distance), 0.0, 1.0)


## Neigung der Kamera in Grad (negativ = nach unten): nah flacher, fern steiler.
static func pitch_for_zoom(ratio: float, near_pitch: float, far_pitch: float) -> float:
	return lerpf(near_pitch, far_pitch, clampf(ratio, 0.0, 1.0))


## Neigung mit Zoom-Kurve: Der Zoomanteil wird mit `curve` potenziert, damit die Kamera bei mittlerem
## Zoom noch schräg schaut und erst ganz draußen fast senkrecht von oben.
static func curved_pitch_for_zoom(ratio: float, near_pitch: float, far_pitch: float, curve: float) -> float:
	return pitch_for_zoom(pow(clampf(ratio, 0.0, 1.0), maxf(curve, 0.01)), near_pitch, far_pitch)


## Neigung plus vom Spieler eingestellter Kippwinkel `tilt` (Grad), begrenzt auf [steepest, flattest].
## Beide Grenzen negativ (nach unten), steepest < flattest.
static func tilted_pitch(base_pitch: float, tilt: float, steepest: float, flattest: float) -> float:
	return clampf(base_pitch + tilt, steepest, flattest)


## Größere Zoomschritte bei großer Entfernung, damit man schnell ganz hinauszoomt.
static func zoom_step_for(distance: float, base_step: float, reference_distance: float) -> float:
	return base_step * maxf(1.0, distance / maxf(reference_distance, 0.01))


## Kameraabstand, bei dem ein Quadrat mit halber Kantenlänge `half_extent` (m) bei senkrechtem Blick
## (Pitch -90°) und vertikalem Sichtfeld `fov_degrees` vollständig im Bild liegt.
static func distance_to_fit(half_extent: float, fov_degrees: float) -> float:
	return half_extent / tan(deg_to_rad(clampf(fov_degrees, 1.0, 179.0) * 0.5))


## Lokaler Versatz der Kamera relativ zum Drehpunkt am Boden.
## Die Kamera schaut entlang -Z und sitzt dafür hinter (+Z) und über dem Drehpunkt.
static func camera_offset(distance: float, pitch_degrees: float) -> Vector3:
	var pitch := deg_to_rad(-pitch_degrees)
	return Vector3(0.0, sin(pitch) * distance, cos(pitch) * distance)


## Schwenkgeschwindigkeit wächst mit der Zoomdistanz, damit sich Schwenken auf
## jeder Zoomstufe gleich schnell „anfühlt“.
static func pan_speed(base_speed: float, distance: float, reference_distance: float) -> float:
	return base_speed * maxf(distance, 0.01) / maxf(reference_distance, 0.01)


## Schwenkrichtung durch den Bildschirmrand. x: -1 links/+1 rechts,
## y: -1 nach vorn (oberer Rand)/+1 nach hinten (unterer Rand). (0,0), wenn die Maus
## außerhalb des Fensters ist.
static func edge_pan_direction(mouse: Vector2, viewport_size: Vector2, margin: float) -> Vector2:
	if mouse.x < 0.0 or mouse.y < 0.0 or mouse.x > viewport_size.x or mouse.y > viewport_size.y:
		return Vector2.ZERO
	var direction := Vector2.ZERO
	if mouse.x <= margin:
		direction.x = -1.0
	elif mouse.x >= viewport_size.x - margin:
		direction.x = 1.0
	if mouse.y <= margin:
		direction.y = -1.0
	elif mouse.y >= viewport_size.y - margin:
		direction.y = 1.0
	return direction


## Wandelt eine Eingaberichtung (x = rechts, y = hinten) in eine Bewegung in der
## Bodenebene um, passend zur Drehung (yaw, Bogenmaß) der Kamera. Länge max. 1.
static func pan_vector(input: Vector2, yaw: float) -> Vector3:
	var flat := input.limit_length(1.0)
	return Vector3(flat.x, 0.0, flat.y).rotated(Vector3.UP, yaw)
