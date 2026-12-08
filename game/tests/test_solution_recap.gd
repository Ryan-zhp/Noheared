extends GdUnitTestSuite


func test_open_only_after_solving_and_jump_in_time_order() -> void:
	var game := Game.new()
	var data: CaseData = load("res://cases/case4/case.tres").duplicate()
	var later := TruthBeat.new()
	later.time = 25.0
	later.text = "门响"
	var first := TruthBeat.new()
	first.time = 4.5
	first.text = "钟响"
	data.truth_beats = [later, first]
	game.case_data = data
	game.persist = false
	game.ui_theme = UiTheme.build()
	add_child(game)
	auto_free(game)
	game._show_recap()
	assert_object(game._recap).is_null()
	for c in data.characters:
		game.save.identities[c.id] = c.display_name
	for q in data.questions:
		game.save.answers[q.id] = q.answer
	game.clock.play()
	game._on_submit()
	assert_bool(game.clock.playing).is_false()
	assert_bool(game._recap.visible).is_true()
	var buttons := game._recap.find_children("*", "Button", true, false)
	assert_str(buttons[0].text).contains("钟响")
	buttons[0].pressed.emit()
	assert_float(game.clock.time).is_equal(4.5)
	assert_bool(game._recap.visible).is_false()
	game._side.recap_requested.emit()
	assert_bool(game._recap.visible).is_true()
	assert_int(game.save.submissions).is_equal(1)
