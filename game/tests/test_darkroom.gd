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
