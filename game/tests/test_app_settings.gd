extends GdUnitTestSuite


func test_preferences_survive_reopen_and_missing_file_uses_defaults() -> void:
	var prefs := AppSettings.new()
	prefs.path = "user://unit-settings-%d.cfg" % Time.get_ticks_usec()
	prefs.read()
	assert_int(prefs.font_size()).is_equal(22)
	prefs.put("font_size", 32)
	prefs.put("voice", 0.35)
	prefs.put("fullscreen", true)
	prefs.put("film_grain", false)
	var reopened := AppSettings.new()
	reopened.path = prefs.path
	reopened.read()
	assert_int(reopened.font_size()).is_equal(32)
	assert_float(reopened.volume("voice")).is_equal_approx(0.35, 0.001)
	assert_bool(reopened.config.get_value("settings", "fullscreen")).is_true()
	assert_bool(reopened.config.get_value("settings", "film_grain", true)).is_false()
	DirAccess.remove_absolute(prefs.path)
