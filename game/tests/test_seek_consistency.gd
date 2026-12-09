extends GdUnitTestSuite
## 拖动、倒退后的状态必须与顺序播放到同一时刻完全一致。

const CASE_ID := &"case5"


func test_active_line_indices() -> void:
	var data := TestFixtures.make_case()
	data.sort_voice_lines()
	assert_array(Array(CueScheduler.active_line_indices(data.voice_lines, 1.0))).is_empty()
	assert_array(Array(CueScheduler.active_line_indices(data.voice_lines, 4.5))).is_equal([0, 1])
	assert_array(Array(CueScheduler.active_line_indices(data.voice_lines, 5.0))).is_equal([1])
	assert_array(Array(CueScheduler.active_line_indices(data.voice_lines, 31.0))).is_equal([2])


func test_game_state_after_seek_matches_sequential_playback() -> void:
	var data: CaseData = CaseLibrary.by_id(CASE_ID).build_case()
	var game := Game.new()
	game.case_data = data
	game.map = CaseLibrary.by_id(CASE_ID).build_map()
	game.persist = false
	game.ui_theme = UiTheme.build()
	add_child(game)
	auto_free(game)
	await await_idle_frame()

	var checkpoints := [125.0, 640.0, 1250.0]
	var sequential := {}
	for t: float in checkpoints:
		game.clock.seek(t)
		await await_idle_frame()
		sequential[t] = _snapshot(game)

	for t: float in [1250.0, 125.0, 640.0]:
		game.clock.seek(1799.0)
		await await_idle_frame()
		game.clock.seek(t)
		await await_idle_frame()
		assert_dict(_snapshot(game)).is_equal(sequential[t])


func _snapshot(game: Game) -> Dictionary:
	var positions := {}
	for c in game.case_data.characters:
		positions[String(c.id)] = [
			game.actors.get_pose(c.id).position, game.actors.get_room_name(c.id), game.actors.dots[c.id].display_center
		]
	var lines := []
	for a in game.scheduler.active_lines:
		lines.append([a.index, a.clarity])
	return {"positions": positions, "lines": lines}


func test_overlapping_tokens_spread_and_pick_without_moving_tracks() -> void:
	var map: CaseMap = auto_free(TestFixtures.make_map())
	var data := TestFixtures.make_case()
	var clock: TimelineClock = auto_free(TimelineClock.new(60.0))
	var actors: ActorSystem = auto_free(ActorSystem.new())
	var origin := Vector2(50, 50)
	data.get_character(&"S").track = [TrackKey.make(0.0, origin)]
	actors.setup(data, map, clock)
	var sitter: ActorDot = actors.dots[&"S"]
	var walker: ActorDot = actors.dots[&"W"]
	sitter.portrait = GradientTexture2D.new()
	for zoom: float in [0.5, 2.0]:
		actors.pixels_per_unit = zoom
		actors.update_at(0.0)
		var at_start := sitter.display_center
		assert_vector(sitter.position).is_equal(origin)
		assert_vector(walker.position).is_equal(origin)
		assert_float(sitter.display_center.distance_to(walker.display_center) * zoom).is_greater(40.0)
		for dot: ActorDot in [sitter, walker]:
			assert_object(actors.dot_at(dot.display_center)).is_same(dot)
			assert_object(actors.dot_at(dot.display_center + Vector2.UP * dot.radius() / zoom)).is_same(dot)
		actors.update_at(20.0)
		assert_vector(sitter.display_center).is_equal(origin)
		assert_vector(walker.display_center).is_equal(Vector2(150, 50))
		actors.update_at(0.0)
		assert_vector(sitter.display_center).is_equal(at_start)


func test_clear_line_targets_use_candidate_pose_not_last_played_frame() -> void:
	var map: CaseMap = auto_free(TestFixtures.make_map())
	var data := TestFixtures.make_case()
	var graph := map.build_acoustics()
	# W 的第一句在 A，最后一句在 B；S 在 C，从 B 只能听见含糊声。
	assert_float(CueScheduler.clear_line_target(data, map, graph, &"B", 0, 1)).is_equal(29.5)
	assert_float(CueScheduler.clear_line_target(data, map, graph, &"B", 29.5, 1)).is_equal(29.5)
	assert_float(CueScheduler.clear_line_target(data, map, graph, &"C", 40, -1)).is_equal(3.5)
	assert_float(CueScheduler.clear_line_target(data, map, graph, &"D", 40, -1)).is_equal(40.0)


func test_line_jump_after_rewind_matches_sequential_state() -> void:
	var game: Game = auto_free(Game.new())
	game.case_data = CaseLibrary.by_id(CASE_ID).build_case()
	game.map = CaseLibrary.by_id(CASE_ID).build_map()
	game.persist = false
	game.ui_theme = UiTheme.build()
	add_child(game)
	game.clock.advance(1.0)
	game._jump_line(1)
	var target := game.clock.time
	assert_float(target).is_greater(1.0)
	await await_idle_frame()
	var jumped := _snapshot(game)
	game.clock.seek(0)
	game.clock.advance(target * 0.5)
	game.clock.advance(target * 0.5)
	await await_idle_frame()
	assert_dict(_snapshot(game)).is_equal(jumped)
	game.clock.seek(game.case_data.duration)
	game.clock.seek(1.0)
	game._jump_line(1)
	assert_float(game.clock.time).is_equal(target)
	await await_idle_frame()
	assert_dict(_snapshot(game)).is_equal(jumped)
