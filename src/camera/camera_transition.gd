class_name CameraTransition
extends RefCounted
## Weicher Kameraflug zwischen zwei Ansichten (Übernehmen/Zurückwechseln).
##
## Eine temporäre Kamera fliegt von `from` zur aktuellen Position der Zielkamera
## (die sich währenddessen bewegen darf) und übergibt dann an die Zielkamera.


## Startet den Flug. Gibt die temporäre Kamera zurück (oder null ohne Flug).
static func fly(from: Transform3D, to_camera: Camera3D, duration: float) -> Camera3D:
	if to_camera == null or duration <= 0.0 or not to_camera.is_inside_tree():
		return null
	var temp := Camera3D.new()
	temp.name = "CameraTransition"
	temp.fov = to_camera.fov
	to_camera.get_tree().root.add_child(temp)
	temp.global_transform = from
	temp.make_current()
	# Nur IDs einfangen: Lambdas mit eingefangenen, inzwischen freigegebenen
	# Objekten lösen Engine-Fehler aus (Zielkamera kann während des Flugs verschwinden).
	var target_id := to_camera.get_instance_id()
	var temp_id := temp.get_instance_id()
	var follow := func(t: float) -> void:
		var target := instance_from_id(target_id) as Camera3D
		var cam := instance_from_id(temp_id) as Camera3D
		if target != null and cam != null and target.is_inside_tree():
			cam.global_transform = from.interpolate_with(target.global_transform, ease(t, -2.0))
	var finish := func() -> void:
		var target := instance_from_id(target_id) as Camera3D
		if target != null and target.is_inside_tree():
			target.make_current()
		var cam := instance_from_id(temp_id) as Camera3D
		if cam != null:
			cam.queue_free()
	var tween := temp.create_tween()
	tween.tween_method(follow, 0.0, 1.0, duration)
	tween.tween_callback(finish)
	return temp
