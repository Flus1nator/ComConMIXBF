extends GutTest
## Asset-Pipeline (AP 4.1): Jede Datei unter res://assets hat Herkunft und Lizenz in CREDITS.md und hält
## das Größenbudget ein.

const ASSET_ROOT := "res://assets"
const CREDITS := "res://assets/CREDITS.md"
const ALLOWED_LICENSES: Array[String] = ["CC0", "CC-BY-4.0", "eigen"]
const MAX_FILE_BYTES := 8 * 1024 * 1024
const MAX_TOTAL_BYTES := 300 * 1024 * 1024


func test_every_asset_has_a_credit_with_allowed_license() -> void:
	var credits := _read_credits()
	for path in _asset_files(ASSET_ROOT):
		var relative := credited_path(path.trim_prefix(ASSET_ROOT + "/"), credits)
		assert_true(credits.has(relative), "Kein Eintrag in CREDITS.md für %s" % relative)
		if credits.has(relative):
			assert_true(ALLOWED_LICENSES.has(credits[relative]), "Lizenz für %s nicht erlaubt: %s" % [relative, credits[relative]])


func test_assets_stay_within_size_budget() -> void:
	var total := 0
	for path in _asset_files(ASSET_ROOT):
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var size := file.get_length()
		total += size
		assert_lte(size, MAX_FILE_BYTES, "%s ist größer als 8 MB" % path)
	assert_lte(total, MAX_TOTAL_BYTES, "Assets zusammen größer als 300 MB")


func test_credit_parser_reads_table_rows() -> void:
	var parsed := parse_credits("| Datei | Quelle | Urheber | Lizenz |\n|---|---|---|---|\n| textures/grass/albedo.png | Poly Haven | Rob Tuytel | CC0 |\n")
	assert_eq(parsed.get("textures/grass/albedo.png"), "CC0")
	assert_false(parsed.has("Datei"), "Kopfzeile ist kein Eintrag")


func test_extracted_model_textures_inherit_model_credit() -> void:
	var credits := {"models/props/barrel.glb": "CC0"}
	assert_eq(credited_path("models/props/barrel_Barrel_01_diff_1k.jpg", credits), "models/props/barrel.glb")
	assert_eq(credited_path("models/props/other.jpg", credits), "models/props/other.jpg")


## Godot legt beim Import eingebettete Texturen eines glTF als `<modell>_<bild>` daneben ab. Solche Dateien
## gehören zum Modell und erben dessen Zeile.
static func credited_path(relative: String, credits: Dictionary) -> String:
	if credits.has(relative) or not (relative.ends_with(".png") or relative.ends_with(".jpg")):
		return relative
	for key: String in credits:
		if key.ends_with(".glb") and relative.begins_with(key.trim_suffix(".glb") + "_"):
			return key
	return relative


## Liest die Tabelle aus CREDITS.md: Dateipfad → Lizenz.
static func parse_credits(text: String) -> Dictionary:
	var result := {}
	for line in text.split("\n"):
		var cells := line.strip_edges().split("|")
		if cells.size() < 6:
			continue
		var path := cells[1].strip_edges()
		var license := cells[4].strip_edges()
		if path.is_empty() or path == "Datei" or path.begins_with("---"):
			continue
		result[path] = license
	return result


func _read_credits() -> Dictionary:
	var file := FileAccess.open(CREDITS, FileAccess.READ)
	if file == null:
		return {}
	return parse_credits(file.get_as_text())


func _asset_files(dir_path: String) -> Array[String]:
	var files: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return files
	for file_name in dir.get_files():
		if file_name.ends_with(".import") or file_name.ends_with(".md") or file_name.ends_with(".uid"):
			continue
		files.append(dir_path + "/" + file_name)
	for sub in dir.get_directories():
		files.append_array(_asset_files(dir_path + "/" + sub))
	return files
