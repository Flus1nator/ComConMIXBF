class_name MapMaterials
extends RefCounted
## Gemeinsame Oberflächen für Kartenobjekte (Putz, Ziegel, Beton, Asphalt, Holz, Fels, Metall).
##
## Liegen unter assets/textures/<name>/ Albedo-, Normal- und Rauheitskarte (CC0), werden sie genutzt
## (Triplanar in Weltkoordinaten, damit beliebig große Kisten nicht verzerren). Sonst bleibt eine passende
## Grundfarbe, damit die Karten auch ohne Texturen funktionieren.

const TEXTURE_ROOT := "res://assets/textures/%s/%s_%s.jpg"
const BASE_COLORS := {
	&"plaster": Color(0.78, 0.72, 0.6),
	&"brick": Color(0.55, 0.3, 0.22),
	&"concrete": Color(0.6, 0.6, 0.58),
	&"asphalt": Color(0.2, 0.2, 0.21),
	&"wood": Color(0.42, 0.3, 0.19),
	&"rock": Color(0.45, 0.43, 0.4),
	&"painted_metal": Color(0.32, 0.36, 0.3),
	&"roof": Color(0.42, 0.26, 0.19),
	&"sand": Color(0.76, 0.68, 0.5),
	&"hedge": Color(0.14, 0.24, 0.08),
	&"container_red": Color(0.55, 0.16, 0.12),
	&"container_blue": Color(0.12, 0.26, 0.45),
}
## Einfärbung der Texturen: Dächer verwittert braunrot (Ziegeltextur), Putz staubig-ocker,
## Asphalt dunkler (die Textur ist sehr hell).
const TEXTURE_TINTS := {
	&"roof": Color(0.72, 0.58, 0.52),
	&"plaster": Color(0.92, 0.86, 0.74),
	&"asphalt": Color(0.5, 0.5, 0.52),
	&"concrete": Color(0.85, 0.85, 0.83),
}
## Wiederholung der Texturen pro Meter.
const TEXTURE_SCALE := 0.25

static var _cache: Dictionary = {}


## Material für `kind` (z. B. &"plaster"), zwischengespeichert.
static func get_material(kind: StringName) -> StandardMaterial3D:
	if _cache.has(kind):
		return _cache[kind]
	var material := StandardMaterial3D.new()
	material.albedo_color = BASE_COLORS.get(kind, Color(0.5, 0.5, 0.5))
	material.roughness = 0.9
	var albedo := texture_path(kind, "albedo")
	if ResourceLoader.exists(albedo):
		material.albedo_color = TEXTURE_TINTS.get(kind, Color.WHITE)
		material.albedo_texture = load(albedo)
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * TEXTURE_SCALE
		var normal := texture_path(kind, "normal")
		if ResourceLoader.exists(normal):
			material.normal_enabled = true
			material.normal_texture = load(normal)
		var roughness := texture_path(kind, "roughness")
		if ResourceLoader.exists(roughness):
			material.roughness_texture = load(roughness)
			material.roughness = 1.0
	if kind == &"painted_metal":
		material.metallic = 0.5
	_cache[kind] = material
	return material


## Pfad einer Texturkarte (`map` = albedo, normal oder roughness). Dächer nutzen die Ziegeltextur.
static func texture_path(kind: StringName, map: String) -> String:
	var folder := "brick" if kind == &"roof" else String(kind)
	return TEXTURE_ROOT % [folder, folder, map]
