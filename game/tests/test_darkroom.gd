extends GdUnitTestSuite
## 正式入口：不读写真实存档。验证不靠屏幕颜色判断的地图可见规则。

const Investigation := preload("res://ui/darkroom/investigation.gd")


func test_remote_marks_follow_recorder_and_floor_without_revealing_names() -> void:
	var pack := CaseLibrary.by_id(&"case6")
	var game := Investigation.new()
	game.persist = false
	game.ui_theme = UiTheme.build()
	game.case_data = pack.build_case()
	game.map = pack.build_map()
	add_child(game)
	await await_idle_frame()
	game.clock.pause()
	game.clock.seek(611.)
	game.actors.update_at(game.clock.time)
	var start := game.listener.position
	var floor_index := game.map.current_floor
	var cast := game._stage.cast
	var count := 0
	for dot: ActorDot in game.actors.dots.values():
		if not dot.visible or cast.local_actor(dot):
			continue
		count += 1
		assert_bool(cast.person_at(dot.display_center) == dot).is_false()
		game._on_identity_changed(dot.character.id, "试标")
		assert_bool(cast.person_at(dot.display_center) == dot).is_true()
		game._on_identity_changed(dot.character.id, "")
		assert_bool(cast.person_at(dot.display_center) == dot).is_false()
	assert_bool(count > 0).is_true()
	game._next_floor()
	assert_bool(game.map.current_floor != floor_index).is_true()
	assert_bool(game.listener.position == start).is_true()
	assert_bool(game.listener.floor_index == floor_index).is_true()
	game._select_floor(floor_index)
	game.clock.seek(0.)
	game.clock.seek(611.)
	assert_bool(game._stage.masked).is_true()
	assert_bool(game._fog_button.visible).is_false()
	game.free()


func test_touch_toolbar_and_transport_do_not_overlap() -> void:
	var pack := CaseLibrary.by_id(&"case8")
	var game := Investigation.new()
	game.touch_layout = true
	game.persist = false
	game.ui_theme = UiTheme.build()
	game.case_data = pack.build_case()
	game.map = pack.build_map()
	add_child(game)
	await await_idle_frame()
	await await_idle_frame()
	for width in [1600, 2000]:
		game._frame.size = Vector2(width, 900)
		game._safe_margin = 54.
		game._fit_camera()
		await await_idle_frame()
		var nav := game._nav.get_global_rect()
		var zoom := game._zoom_keys.get_global_rect()
		var tabs := game._buttons.get_global_rect()
		assert_bool(nav.end.x <= zoom.position.x and zoom.end.x <= tabs.position.x).is_true()
		assert_bool(tabs.end.x <= width and nav.position.x > 150.).is_true()
		assert_bool(game._wave.get_global_rect().end.x <= game._keys.get_global_rect().position.x).is_true()
		assert_str(game._zoom_keys.get_child(1).text).is_equal("+")
	game.free()


func test_complete_floor_fits_between_controls_and_subtitles() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	add_child(viewport)
	for id in [&"case0", &"case6", &"case8"]:
		var pack := CaseLibrary.by_id(id)
		var game := Investigation.new()
		game.touch_layout = id != &"case6"
		game.persist = false
		game.ui_theme = UiTheme.build()
		game.case_data = pack.build_case()
		game.map = pack.build_map()
		viewport.add_child(game)
		await await_idle_frame()
		for width in [1600, 2000]:
			viewport.size = Vector2i(width, 900)
			await await_idle_frame()
			for floor_index in game.map.floor_count():
				game._select_floor(floor_index)
				game._camera.force_update_scroll()
				var area := game._map_area()
				var sheet := viewport.get_canvas_transform() * game._stage.paper()
				assert_bool(area.grow(1.).encloses(sheet)).is_true()
				assert_bool(area.size.y >= 580. and area.size.x >= width - 100.).is_true()
				assert_bool(game._buttons.get_global_rect().end.y < area.position.y).is_true()
				assert_bool(game._wave.get_global_rect().position.y - area.end.y >= 80.).is_true()
				(
					assert_bool(
						is_equal_approx(sheet.size.x, area.size.x) or is_equal_approx(sheet.size.y, area.size.y)
					)
					. is_true()
				)
		game.free()
	viewport.free()
