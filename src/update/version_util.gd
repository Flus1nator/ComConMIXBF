class_name VersionUtil
extends RefCounted
## Semantische Versionen vergleichen (z. B. "0.1.0-alpha.2", "v1.2.3").
## Vorabversionen sind älter als die gleiche Version ohne Zusatz.


## Zerlegt eine Version in {"core": [major, minor, patch], "pre": ["alpha", 2]}.
static func parse(version: String) -> Dictionary:
	var text := version.strip_edges()
	if text.begins_with("v") or text.begins_with("V"):
		text = text.substr(1)
	text = text.split("+")[0]  # Build-Metadaten ignorieren
	var dash := text.find("-")
	var core_text := text if dash < 0 else text.substr(0, dash)
	var pre_text := "" if dash < 0 else text.substr(dash + 1)
	var core: Array[int] = [0, 0, 0]
	var parts := core_text.split(".")
	for i in mini(parts.size(), 3):
		core[i] = parts[i].to_int() if parts[i].is_valid_int() else 0
	var pre: Array = []
	if not pre_text.is_empty():
		for p in pre_text.split("."):
			pre.append(p.to_int() if p.is_valid_int() else p)
	return {"core": core, "pre": pre}


## -1 wenn a < b, 0 wenn gleich, 1 wenn a > b.
static func compare(a: String, b: String) -> int:
	var va := parse(a)
	var vb := parse(b)
	for i in 3:
		if va["core"][i] != vb["core"][i]:
			return -1 if va["core"][i] < vb["core"][i] else 1
	var pa: Array = va["pre"]
	var pb: Array = vb["pre"]
	if pa.is_empty() and pb.is_empty():
		return 0
	if pa.is_empty():
		return 1
	if pb.is_empty():
		return -1
	for i in mini(pa.size(), pb.size()):
		var x: Variant = pa[i]
		var y: Variant = pb[i]
		if typeof(x) == typeof(y):
			if x != y:
				return -1 if x < y else 1
		else:
			# Zahlen sind kleiner als Text (SemVer-Regel).
			return -1 if typeof(x) == TYPE_INT else 1
	if pa.size() == pb.size():
		return 0
	return -1 if pa.size() < pb.size() else 1


static func is_newer(candidate: String, current: String) -> bool:
	return compare(candidate, current) > 0
