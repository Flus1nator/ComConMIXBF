extends GutTest
## Tests für VersionUtil (Versionsvergleich nach SemVer).


func test_parse_strips_v_prefix_and_build_metadata() -> void:
	var v := VersionUtil.parse("v1.2.3-alpha.4+build7")
	assert_eq(v["core"], [1, 2, 3])
	assert_eq(v["pre"], ["alpha", 4])


func test_equal_versions() -> void:
	assert_eq(VersionUtil.compare("0.1.0", "v0.1.0"), 0)
	assert_eq(VersionUtil.compare("0.1.0-alpha.1", "0.1.0-alpha.1"), 0)


func test_core_parts_compare_numerically() -> void:
	assert_true(VersionUtil.is_newer("0.10.0", "0.9.9"))
	assert_true(VersionUtil.is_newer("1.0.0", "0.99.99"))
	assert_false(VersionUtil.is_newer("0.1.0", "0.1.1"))


func test_prerelease_is_older_than_release() -> void:
	assert_true(VersionUtil.is_newer("0.1.0", "0.1.0-alpha.9"))
	assert_false(VersionUtil.is_newer("0.1.0-rc.1", "0.1.0"))


func test_prerelease_order() -> void:
	assert_true(VersionUtil.is_newer("0.1.0-alpha.2", "0.1.0-alpha.1"))
	assert_true(VersionUtil.is_newer("0.1.0-alpha.10", "0.1.0-alpha.9"))
	assert_true(VersionUtil.is_newer("0.1.0-beta.1", "0.1.0-alpha.5"))
	assert_true(VersionUtil.is_newer("0.1.0-alpha.1", "0.1.0-alpha"))
	assert_true(VersionUtil.is_newer("0.1.0-alpha", "0.1.0-1"))


func test_garbage_counts_as_zero() -> void:
	assert_eq(VersionUtil.compare("kaputt", "0.0.0"), 0)
	assert_true(VersionUtil.is_newer("0.0.1", "kaputt"))
