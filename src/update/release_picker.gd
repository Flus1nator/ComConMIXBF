class_name ReleasePicker
extends RefCounted
## Wählt aus der Antwort der GitHub-Releases-API die passende neueste Version.


## Endung des Downloads je Plattform (wie vom Release-Workflow erzeugt).
static func asset_suffix_for(os_name: String) -> String:
	match os_name:
		"Windows":
			return "-windows.zip"
		"Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD":
			return "-linux.tar.gz"
		_:
			return ""


## Neuester Release (inkl. Vorabversionen, ohne Entwürfe), der neuer als `current`
## ist und einen Download für die Plattform hat. Leeres Dictionary, wenn keiner.
## Ergebnis: {"version", "tag", "name", "notes", "html_url", "asset_name", "asset_api_url", "asset_url", "asset_size"}
static func pick_update(releases: Array, current: String, asset_suffix: String,
		include_prereleases: bool = true) -> Dictionary:
	var best: Dictionary = {}
	for entry in releases:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var release := entry as Dictionary
		if release.get("draft", false):
			continue
		if release.get("prerelease", false) and not include_prereleases:
			continue
		var tag := str(release.get("tag_name", ""))
		if tag.is_empty() or not VersionUtil.is_newer(tag, current):
			continue
		var asset := _find_asset(release.get("assets", []), asset_suffix)
		if asset.is_empty():
			continue
		if not best.is_empty() and VersionUtil.compare(tag, best["tag"]) <= 0:
			continue
		best = {
			"version": tag.trim_prefix("v"),
			"tag": tag,
			"name": str(release.get("name", tag)),
			"notes": str(release.get("body", "")),
			"html_url": str(release.get("html_url", "")),
			"asset_name": str(asset.get("name", "")),
			"asset_api_url": str(asset.get("url", "")),
			"asset_url": str(asset.get("browser_download_url", "")),
			"asset_size": int(asset.get("size", 0)),
		}
	return best


static func _find_asset(assets: Variant, suffix: String) -> Dictionary:
	if suffix.is_empty() or typeof(assets) != TYPE_ARRAY:
		return {}
	for a in assets:
		if typeof(a) == TYPE_DICTIONARY and str(a.get("name", "")).ends_with(suffix):
			return a
	return {}
