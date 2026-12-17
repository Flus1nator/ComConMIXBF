extends GutTest
## Tests für ReleasePicker (Auswahl aus der GitHub-Releases-Antwort).


func _release(tag: String, prerelease: bool = true, draft: bool = false, with_assets: bool = true) -> Dictionary:
	var assets: Array = []
	if with_assets:
		assets = [
			{"name": "ComConMIXBF-%s-windows.zip" % tag, "size": 1000, "url": "api/%s/win" % tag,
				"browser_download_url": "https://example.invalid/%s/win.zip" % tag},
			{"name": "ComConMIXBF-%s-linux.tar.gz" % tag, "size": 900, "url": "api/%s/lin" % tag,
				"browser_download_url": "https://example.invalid/%s/lin.tar.gz" % tag},
		]
	return {"tag_name": tag, "name": "%s – Testversion" % tag, "body": "Notizen %s" % tag,
		"html_url": "https://example.invalid/releases/%s" % tag,
		"prerelease": prerelease, "draft": draft, "assets": assets}


func test_asset_suffix_per_platform() -> void:
	assert_eq(ReleasePicker.asset_suffix_for("Windows"), "-windows.zip")
	assert_eq(ReleasePicker.asset_suffix_for("Linux"), "-linux.tar.gz")
	assert_eq(ReleasePicker.asset_suffix_for("macOS"), "")


func test_picks_newest_newer_release() -> void:
	var releases: Array = [_release("v0.1.0-alpha.2"), _release("v0.1.0-alpha.3"), _release("v0.1.0-alpha.1")]
	var info := ReleasePicker.pick_update(releases, "0.1.0-alpha.1", "-windows.zip")
	assert_eq(info["version"], "0.1.0-alpha.3")
	assert_eq(info["tag"], "v0.1.0-alpha.3")
	assert_eq(info["asset_name"], "ComConMIXBF-v0.1.0-alpha.3-windows.zip")
	assert_eq(info["asset_url"], "https://example.invalid/v0.1.0-alpha.3/win.zip")
	assert_eq(info["asset_size"], 1000)
	assert_eq(info["html_url"], "https://example.invalid/releases/v0.1.0-alpha.3")


func test_linux_asset() -> void:
	var info := ReleasePicker.pick_update([_release("v0.2.0")], "0.1.0", "-linux.tar.gz")
	assert_eq(info["asset_name"], "ComConMIXBF-v0.2.0-linux.tar.gz")


func test_nothing_when_up_to_date() -> void:
	var info := ReleasePicker.pick_update([_release("v0.1.0-alpha.2")], "0.1.0-alpha.2", "-windows.zip")
	assert_true(info.is_empty())


func test_skips_drafts() -> void:
	var info := ReleasePicker.pick_update([_release("v0.9.0", true, true)], "0.1.0", "-windows.zip")
	assert_true(info.is_empty())


func test_prereleases_can_be_excluded() -> void:
	var releases: Array = [_release("v0.2.0-alpha.1", true), _release("v0.1.5", false)]
	assert_eq(ReleasePicker.pick_update(releases, "0.1.0", "-windows.zip", false)["version"], "0.1.5")
	assert_eq(ReleasePicker.pick_update(releases, "0.1.0", "-windows.zip", true)["version"], "0.2.0-alpha.1")


func test_skips_release_without_matching_asset() -> void:
	# Workflow läuft noch: Release existiert, Dateien fehlen noch.
	var releases: Array = [_release("v0.3.0", true, false, false), _release("v0.2.0")]
	assert_eq(ReleasePicker.pick_update(releases, "0.1.0", "-windows.zip")["version"], "0.2.0")
	assert_true(ReleasePicker.pick_update(releases, "0.1.0", "").is_empty())


func test_ignores_malformed_entries() -> void:
	var releases: Array = ["kaputt", 42, {"tag_name": ""}, {"assets": "nein", "tag_name": "v9.0.0"}, _release("v0.2.0")]
	assert_eq(ReleasePicker.pick_update(releases, "0.1.0", "-windows.zip")["version"], "0.2.0")
