extends GdUnitTestSuite


func test_open_only_after_solving_and_jump_in_time_order() -> void:
	var game := Game.new()
	var data: CaseData = CaseLibrary.by_id(&"case4").build_case()
	var later := TruthBeat.new()
	later.time = 25.0
	later.text = "门响"
	var first := TruthBeat.new()
	first.time = 4.5
	first.text = "钟响"
	data.truth_beats = [later, first]
	game.case_data = data
	game.persist = false
	game.map = CaseLibrary.by_id(game.case_data.id).build_map()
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


func test_nameplate_and_ballot_use_chosen_names_without_marking_them_correct() -> void:
	var game: Game = auto_free(Game.new())
	game.case_data = CaseLibrary.by_id(&"case0").build_case()
	game.persist = false
	game.map = CaseLibrary.by_id(game.case_data.id).build_map()
	game.ui_theme = UiTheme.build()
	add_child(game)
	var people := game.case_data.characters
	game._select_person(people[0].id)
	var card: PersonCard = game._side._people_rows[people[0].id]
	for tag in card._choices.get_children():
		if tag.text == people[1].display_name:
			tag.pressed.emit()
	assert_str(game.save.identities[people[0].id]).is_equal(people[1].display_name)
	for q in game.case_data.questions:
		var group: ButtonGroup = game._side._question_inputs[q.id]
		for choice in group.get_buttons():
			if choice.get_meta("answer") == q.answer:
				choice.button_pressed = true
	game._side._on_submit()
	assert_bool(game.save.solved).is_false()
	assert_str(game._side._stamp.text).is_equal(tr("STAMP_OPEN"))
	for q in game.case_data.questions:
		assert_str(game.save.answers[q.id]).is_equal(q.answer)
