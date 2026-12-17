extends GutTest
## Tests für den UpdateService ohne Netz: Auswertung der API-Antwort,
## Fehlerfälle und Entpacken.

const ServiceScript := preload("res://src/update/update_service.gd")
const TMP_DIR := "user://test_update"

var _service: Node


func before_each() -> void:
	_service = ServiceScript.new()
	_service.check_on_start = false
	add_child_autofree(_service)
	_service.current_version = "0.1.0-alpha.1"
	watch_signals(_service)


func after_each() -> void:
	_remove_dir(ProjectSettings.globalize_path(TMP_DIR))


func _body(data: Variant) -> PackedByteArray:
	return JSON.stringify(data).to_utf8_buffer()


func _releases() -> Array:
	var suffix := ReleasePicker.asset_suffix_for(OS.get_name())
	return [{"tag_name": "v0.1.0-alpha.2", "prerelease": true, "draft": false, "html_url": "h",
		"assets": [{"name": "ComConMIXBF-v0.1.0-alpha.2" + suffix, "size": 5, "browser_download_url": "d"}]}]


func test_project_has_version() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	assert_ne(version, "", "application/config/version fehlt in project.godot")
	assert_eq(VersionUtil.parse(version)["core"].size(), 3)


func test_no_automatic_check_outside_export() -> void:
	# Im Editor und in Tests darf nie automatisch ins Netz gegangen werden.
	assert_false(_service.is_auto_check_allowed())


func test_update_found() -> void:
	_service.handle_releases_response(HTTPRequest.RESULT_SUCCESS, 200, _body(_releases()))
	assert_signal_emitted(_service, "update_available")
	assert_signal_emitted_with_parameters(_service, "check_finished", ["update", "Version 0.1.0-alpha.2 verfügbar"])
	assert_eq(_service.latest["version"], "0.1.0-alpha.2")


func test_up_to_date() -> void:
	_service.current_version = "0.1.0-alpha.2"
	_service.handle_releases_response(HTTPRequest.RESULT_SUCCESS, 200, _body(_releases()))
	assert_signal_not_emitted(_service, "update_available")
	assert_eq(get_signal_parameters(_service, "check_finished")[0], "up_to_date")
	assert_true(_service.latest.is_empty())


func test_offline_is_reported_not_fatal() -> void:
	_service.handle_releases_response(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedByteArray())
	assert_eq(get_signal_parameters(_service, "check_finished")[0], "error")
	assert_signal_not_emitted(_service, "update_available")


func test_rate_limit_is_reported() -> void:
	_service.handle_releases_response(HTTPRequest.RESULT_SUCCESS, 403, _body({"message": "API rate limit exceeded"}))
	var params: Array = get_signal_parameters(_service, "check_finished")
	assert_eq(params[0], "error")
	assert_string_contains(params[1], "Abfragelimit")


func test_not_found_and_bad_json_are_reported() -> void:
	_service.handle_releases_response(HTTPRequest.RESULT_SUCCESS, 404, PackedByteArray())
	assert_eq(get_signal_parameters(_service, "check_finished")[0], "error")
	_service.handle_releases_response(HTTPRequest.RESULT_SUCCESS, 200, "kein json".to_utf8_buffer())
	assert_eq(get_signal_parameters(_service, "check_finished")[0], "error")
	_service.handle_releases_response(HTTPRequest.RESULT_SUCCESS, 200, _body({"message": "x"}))
	assert_eq(get_signal_parameters(_service, "check_finished")[0], "error")


func test_download_refused_in_editor() -> void:
	_service.handle_releases_response(HTTPRequest.RESULT_SUCCESS, 200, _body(_releases()))
	_service.download_and_install()
	assert_signal_emitted(_service, "update_failed")
	assert_false(_service.is_downloading)


func test_safe_archive_paths() -> void:
	assert_true(ServiceScript.is_safe_archive_path("ComConMIXBF.exe"))
	assert_true(ServiceScript.is_safe_archive_path("data/README.md"))
	assert_false(ServiceScript.is_safe_archive_path("../boese.exe"))
	assert_false(ServiceScript.is_safe_archive_path("a/../../b"))
	assert_false(ServiceScript.is_safe_archive_path("/etc/passwd"))
	assert_false(ServiceScript.is_safe_archive_path("C:/Windows/x.dll"))
	assert_false(ServiceScript.is_safe_archive_path(""))


func test_extract_zip_roundtrip() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	var zip_path := ProjectSettings.globalize_path(TMP_DIR + "/paket.zip")
	var packer := ZIPPacker.new()
	assert_eq(packer.open(zip_path), OK)
	packer.start_file("ComConMIXBF.exe")
	packer.write_file("spiel".to_utf8_buffer())
	packer.close_file()
	packer.start_file("sub/README.md")
	packer.write_file("lies mich".to_utf8_buffer())
	packer.close_file()
	packer.close()
	var target := ProjectSettings.globalize_path(TMP_DIR + "/staging")
	assert_eq(ServiceScript.extract_zip(zip_path, target), OK)
	assert_eq(FileAccess.get_file_as_string(target.path_join("ComConMIXBF.exe")), "spiel")
	assert_eq(FileAccess.get_file_as_string(target.path_join("sub/README.md")), "lies mich")


func test_extract_zip_rejects_escaping_paths() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	var zip_path := ProjectSettings.globalize_path(TMP_DIR + "/boese.zip")
	var packer := ZIPPacker.new()
	packer.open(zip_path)
	packer.start_file("../ausbruch.txt")
	packer.write_file("x".to_utf8_buffer())
	packer.close_file()
	packer.close()
	var reader := ZIPReader.new()
	reader.open(zip_path)
	var has_entry := reader.get_files().has("../ausbruch.txt")
	reader.close()
	if not has_entry:
		pass_test("ZIPPacker schreibt solche Pfade gar nicht erst")
		return
	var target := ProjectSettings.globalize_path(TMP_DIR + "/staging")
	assert_eq(ServiceScript.extract_zip(zip_path, target), ERR_FILE_BAD_PATH)
	assert_false(FileAccess.file_exists(ProjectSettings.globalize_path(TMP_DIR + "/ausbruch.txt")))


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)
