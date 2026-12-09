extends GdUnitTestSuite
## 默认镜头应完整框住每层纸边与纸影，而不只是房间。


func test_whole_sheet_inside_map_pane() -> void:
	for id: String in ["case0", "case6", "case8"]:
		var game := Game.new()
		game.persist = false
		game.map = CaseLibrary.by_id(id).build_map()
		game.ui_theme = UiTheme.build()
		game.case_data = CaseLibrary.by_id(id).build_case()
		add_child(game)
		await await_idle_frame()
		for floor_index in game.map.floor_count():
			game._select_floor(floor_index)
			game._camera.force_update_scroll()
			var projected := game.map.get_global_transform_with_canvas() * game.map.sheet_bounds
			assert_bool(game._map_area().grow(-10).encloses(projected)).is_true()
		game.free()
