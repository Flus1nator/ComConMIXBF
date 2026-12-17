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
	var follow := func(t: float) -> void:
		if is_instance_valid(to_camera) and to_camera.is_inside_tree():
			temp.global_transform = from.interpolate_with(to_camera.global_transform, ease(t, -2.0))
	var finish := func() -> void:
		if is_instance_valid(to_camera) and to_camera.is_inside_tree():
			to_camera.make_current()
		temp.queue_free()
	var tween := temp.create_tween()
	tween.tween_method(follow, 0.0, 1.0, duration)
	tween.tween_callback(finish)
	return temp
