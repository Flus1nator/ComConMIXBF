class_name TerrainMath
extends RefCounted
## Reine Rechnungen für das Höhenfeld-Gelände (AP 4.4), ohne Szenenbaum testbar.


## 0 innerhalb des flachen Spielfelds (|x|, |z| ≤ inner_half), 1 ab inner_half + ramp, dazwischen weich.
static func ring_mask(x: float, z: float, inner_half: float, ramp: float) -> float:
	var distance := maxf(absf(x), absf(z))
	if ramp <= 0.0:
		return 1.0 if distance > inner_half else 0.0
	return smoothstep(inner_half, inner_half + ramp, distance)


## Höhe an (x, z). `noise_value` liegt in [-1, 1] (FastNoiseLite). Außen immer > 0, damit die
## Hügel das Spielfeld umrahmen; innen nur sanfte Wellen mit `playfield_amplitude`.
static func height(noise_value: float, x: float, z: float, amplitude: float, playfield_amplitude: float,
		inner_half: float, ramp: float) -> float:
	var n01 := clampf(noise_value * 0.5 + 0.5, 0.0, 1.0)
	var mask := ring_mask(x, z, inner_half, ramp)
	var outer := amplitude * (0.25 + 0.75 * n01)
	var inner := playfield_amplitude * (n01 - 0.5)
	return lerpf(inner, outer, mask)


## Steigung (0 = flach, 1 = senkrecht) aus einer Flächennormale.
static func slope(normal: Vector3) -> float:
	return 1.0 - clampf(normal.normalized().y, 0.0, 1.0)


## Normale eines Höhenfelds aus vier Nachbarhöhen (zentrale Differenzen, Abstand `cell`).
static func normal_from_heights(left: float, right: float, back: float, front: float, cell: float) -> Vector3:
	return Vector3(left - right, 2.0 * cell, back - front).normalized()
