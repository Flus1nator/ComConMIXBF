extends Node
## Autoload "UpdateService": prüft beim Start, ob es auf GitHub eine neuere Version
## gibt (inkl. Vorabversionen), lädt sie auf Wunsch herunter und tauscht die Dateien.
##
## Grundsätze:
## - Fehler (offline, Rate-Limit, kaputte Antwort) blockieren nie den Spielstart;
##   sie werden nur gemeldet (Signal check_finished("error")).
## - Automatisch geprüft wird nur im exportierten Spiel, nicht im Editor/Headless.
## - Die eigene Version steht in project.godot (application/config/version) und
##   muss zum Release-Tag passen (Tag "v0.1.0-alpha.2" = Version "0.1.0-alpha.2").
## Kein class_name, damit es keinen Namenskonflikt mit dem Autoload gibt.

## Eine neuere Version wurde gefunden (Felder siehe ReleasePicker.pick_update).
signal update_available(info: Dictionary)
## Prüfung beendet: "up_to_date", "update", "error" oder "skipped".
signal check_finished(result: String, message: String)
## Download-Fortschritt 0..1 (oder -1, wenn die Größe unbekannt ist).
signal download_progress(ratio: float)
## Update konnte nicht installiert werden.
signal update_failed(message: String)
## Dateien liegen bereit, das Spiel beendet sich gleich und startet neu.
signal update_ready

const REPOSITORY := "Flus1nator/ComConMIXBF"
const RELEASES_URL := "https://api.github.com/repos/%s/releases?per_page=20"
const USER_AGENT := "ComConMIXBF-Updater"
const UPDATE_DIR := "user://update"

@export var check_on_start: bool = true
@export var include_prereleases: bool = true
@export var request_timeout: float = 10.0

var current_version: String = "0.0.0"
## Zuletzt gefundenes Update (leer, wenn keins).
var latest: Dictionary = {}
var is_downloading: bool = false

var _http: HTTPRequest
var _download_path: String = ""


func _ready() -> void:
	current_version = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	get_tree().root.title = "ComConMIXBF %s" % current_version
	if check_on_start and is_auto_check_allowed():
		check_for_updates.call_deferred()


func _process(_delta: float) -> void:
	if not is_downloading or _http == null:
		return
	var total: int = _http.get_body_size()
	download_progress.emit(-1.0 if total <= 0 else float(_http.get_downloaded_bytes()) / total)


## Automatische Prüfung nur im exportierten Spiel mit Fenster.
func is_auto_check_allowed() -> bool:
	return OS.has_feature("template") and DisplayServer.get_name() != "headless"


## Fragt die GitHub-Releases-API ab. Ergebnis kommt über die Signale.
func check_for_updates() -> void:
	if _http != null:
		return
	_http = _new_request()
	_http.request_completed.connect(_on_check_completed, CONNECT_ONE_SHOT)
	var error := _http.request(RELEASES_URL % REPOSITORY, _headers())
	if error != OK:
		_clear_request()
		_finish_check("error", "Anfrage konnte nicht gestartet werden (%s)" % error_string(error))


## Wertet eine API-Antwort aus (öffentlich, damit sie ohne Netz testbar ist).
func handle_releases_response(result: int, code: int, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_finish_check("error", "Keine Verbindung zu GitHub (Code %d)" % result)
		return
	if code == 403 or code == 429:
		_finish_check("error", "GitHub-Abfragelimit erreicht, später erneut versuchen")
		return
	if code != 200:
		_finish_check("error", "GitHub antwortet mit HTTP %d" % code)
		return
	# JSON.new().parse() statt JSON.parse_string(): meldet Fehler still über den Rückgabewert.
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or typeof(json.data) != TYPE_ARRAY:
		_finish_check("error", "Unerwartete Antwort von GitHub")
		return
	var data: Array = json.data
	var suffix := ReleasePicker.asset_suffix_for(OS.get_name())
	latest = ReleasePicker.pick_update(data, current_version, suffix, include_prereleases)
	if latest.is_empty():
		_finish_check("up_to_date", "Version %s ist aktuell" % current_version)
		return
	update_available.emit(latest)
	_finish_check("update", "Version %s verfügbar" % latest["version"])


## Lädt das gefundene Update und installiert es (Spiel beendet sich danach).
func download_and_install() -> void:
	if latest.is_empty() or is_downloading:
		return
	if not OS.has_feature("template"):
		update_failed.emit("Updates funktionieren nur im exportierten Spiel")
		return
	DirAccess.make_dir_recursive_absolute(UPDATE_DIR)
	_download_path = "%s/%s" % [UPDATE_DIR, latest["asset_name"]]
	_http = _new_request()
	_http.timeout = 0.0  # große Dateien: kein Gesamt-Timeout
	_http.download_file = _download_path
	_http.request_completed.connect(_on_download_completed, CONNECT_ONE_SHOT)
	var error := _http.request(latest["asset_url"], _headers())
	if error != OK:
		_clear_request()
		update_failed.emit("Download konnte nicht gestartet werden (%s)" % error_string(error))
		return
	is_downloading = true


## Release-Seite im Browser öffnen (Ausweg, falls das Update scheitert).
func open_release_page() -> void:
	var url := str(latest.get("html_url", "https://github.com/%s/releases" % REPOSITORY))
	OS.shell_open(url)


## Entpackt ein Zip-Archiv nach target_dir (absolute oder user://-Pfade).
static func extract_zip(zip_path: String, target_dir: String) -> Error:
	var reader := ZIPReader.new()
	var error := reader.open(zip_path)
	if error != OK:
		return error
	DirAccess.make_dir_recursive_absolute(target_dir)
	for file_path: String in reader.get_files():
		if not is_safe_archive_path(file_path):
			reader.close()
			return ERR_FILE_BAD_PATH
		var destination := target_dir.path_join(file_path)
		if file_path.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(destination)
			continue
		DirAccess.make_dir_recursive_absolute(destination.get_base_dir())
		var file := FileAccess.open(destination, FileAccess.WRITE)
		if file == null:
			reader.close()
			return FileAccess.get_open_error()
		file.store_buffer(reader.read_file(file_path))
		file.close()
	reader.close()
	return OK


## Schützt vor Archiven, die Dateien außerhalb des Zielordners schreiben wollen.
static func is_safe_archive_path(path: String) -> bool:
	if path.is_empty() or path.begins_with("/") or path.begins_with("\\") or path.contains(":"):
		return false
	for part in path.replace("\\", "/").split("/"):
		if part == "..":
			return false
	return true


func _on_check_completed(result: int, code: int, _headers_out: PackedStringArray, body: PackedByteArray) -> void:
	_clear_request()
	handle_releases_response(result, code, body)


func _on_download_completed(result: int, code: int, _headers_out: PackedStringArray, _body: PackedByteArray) -> void:
	is_downloading = false
	_clear_request()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		update_failed.emit("Download fehlgeschlagen (Code %d / HTTP %d)" % [result, code])
		return
	var size := FileAccess.get_file_as_bytes(_download_path).size()
	var expected := int(latest.get("asset_size", 0))
	if expected > 0 and size != expected:
		update_failed.emit("Download unvollständig (%d von %d Bytes)" % [size, expected])
		return
	download_progress.emit(1.0)
	_install(_download_path)


func _install(archive_path: String) -> void:
	var install_dir := OS.get_executable_path().get_base_dir()
	var exe_name := OS.get_executable_path().get_file()
	var archive := ProjectSettings.globalize_path(archive_path)
	var pid := OS.get_process_id()
	var script_path := ""
	var error := OK
	if OS.get_name() == "Windows":
		var staging := ProjectSettings.globalize_path(UPDATE_DIR + "/staging")
		error = extract_zip(archive, staging)
		if error != OK:
			update_failed.emit("Entpacken fehlgeschlagen (%s)" % error_string(error))
			return
		script_path = ProjectSettings.globalize_path(UPDATE_DIR + "/apply_update.bat")
		error = _write_text(script_path, UpdateScript.windows_batch(pid, staging, install_dir, exe_name))
		if error == OK and OS.create_process("cmd.exe", ["/c", script_path]) < 0:
			error = FAILED
	else:
		script_path = ProjectSettings.globalize_path(UPDATE_DIR + "/apply_update.sh")
		error = _write_text(script_path, UpdateScript.linux_shell(pid, archive, install_dir, exe_name))
		if error == OK and OS.create_process("/bin/sh", [script_path]) < 0:
			error = FAILED
	if error != OK:
		update_failed.emit("Update-Helfer konnte nicht gestartet werden (%s)" % error_string(error))
		return
	update_ready.emit()
	get_tree().quit()


func _write_text(path: String, content: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(content)
	file.close()
	return OK


func _finish_check(result: String, message: String) -> void:
	print("[Update] %s" % message)
	check_finished.emit(result, message)


func _headers() -> PackedStringArray:
	return PackedStringArray([
		"User-Agent: %s/%s" % [USER_AGENT, current_version],
		"Accept: application/vnd.github+json",
	])


func _new_request() -> HTTPRequest:
	var request := HTTPRequest.new()
	request.timeout = request_timeout
	request.max_redirects = 10
	request.use_threads = true
	add_child(request)
	return request


func _clear_request() -> void:
	if _http != null:
		_http.queue_free()
		_http = null
