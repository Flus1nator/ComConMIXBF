class_name WeaponState
extends RefCounted
## Reine Waffenlogik ohne Szene (Architekturregel 8): Feuerrate, Magazin, Nachladen.

var data: WeaponData
## Patronen im Magazin.
var ammo: int = 0
## Sekunden bis zum nächsten möglichen Schuss.
var cooldown: float = 0.0
## Verbleibende Nachladezeit (0 = lädt nicht nach).
var reload_left: float = 0.0


func _init(weapon_data: WeaponData) -> void:
	data = weapon_data
	ammo = data.magazine_size


## Lässt Zeit vergehen. Gibt true zurück, wenn in diesem Schritt das Nachladen fertig wurde.
func tick(delta: float) -> bool:
	# Rest der Wartezeit über Frames mitnehmen (sonst sinkt die Feuerrate durch
	# Frame-Rundung), aber höchstens einen Schritt, damit nach Pausen kein Doppelschuss kommt.
	if cooldown > 0.0:
		cooldown = maxf(cooldown - delta, -delta)
	if reload_left <= 0.0:
		return false
	reload_left -= delta
	if reload_left > 0.0:
		return false
	reload_left = 0.0
	ammo = data.magazine_size
	return true


func is_reloading() -> bool:
	return reload_left > 0.0


## Kann jetzt geschossen werden?
func can_fire() -> bool:
	return not is_reloading() and cooldown <= 0.0 and ammo > 0


## Verbraucht einen Schuss, wenn möglich. true = Schuss wurde abgegeben.
func try_fire() -> bool:
	if not can_fire():
		return false
	ammo -= 1
	cooldown += 1.0 / data.fire_rate
	return true


## Startet das Nachladen. false, wenn schon voll oder es bereits läuft.
func start_reload() -> bool:
	if is_reloading() or ammo >= data.magazine_size:
		return false
	reload_left = maxf(data.reload_time, 0.0001)
	return true


## Streut eine Richtung zufällig innerhalb eines Kegels (spread_degrees = halber Öffnungswinkel).
static func apply_spread(direction: Vector3, spread_degrees: float, rng: RandomNumberGenerator) -> Vector3:
	var dir := direction.normalized()
	if spread_degrees <= 0.0:
		return dir
	var perpendicular := dir.cross(Vector3.UP)
	if perpendicular.length_squared() < 0.0001:
		perpendicular = dir.cross(Vector3.RIGHT)
	perpendicular = perpendicular.normalized()
	var angle := deg_to_rad(spread_degrees) * sqrt(rng.randf())
	var roll := rng.randf() * TAU
	return dir.rotated(perpendicular.rotated(dir, roll), angle).normalized()
