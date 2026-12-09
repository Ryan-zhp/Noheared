extends GdUnitTestSuite


func test_index_reaches_every_case_and_last_tab_is_inside_drawer() -> void:
	var cabinet: CaseCabinet = auto_free(CaseCabinet.new())
	add_child(cabinet)
	var original := cabinet._front
	cabinet._front = 0
	cabinet._arrange(false)
	assert_int(cabinet._index.get_child_count()).is_equal(CaseLibrary.list_packs().size())
	var last := cabinet._cases.size() - 1
	assert_int(last).is_greater(6)
	for i in range(mini(last + 1, 9)):
		assert_float(cabinet._files[i].modulate.a).is_equal(1.0)
		assert_float(cabinet._tabs[i].get_global_rect().position.y).is_greater(cabinet._stage.global_position.y)
	(cabinet._index.get_child(last) as Button).pressed.emit()
	assert_int(cabinet._front).is_equal(last)
	cabinet._front = original
	cabinet._arrange(false)


func test_tutorial_does_not_consume_a_file_number() -> void:
	var cabinet: CaseCabinet = auto_free(CaseCabinet.new())
	add_child(cabinet)
	for i in range(10):
		var tag := tr("CASE_TUTORIAL") if i == 0 else "%02d" % i
		var label := tag if i == 0 else tr("CASE_FILE") % tag
		assert_str((cabinet._index.get_child(i) as Button).text).starts_with(tag)
		assert_str((cabinet._tabs[i].get_child(0) as Label).text).starts_with(tag)
		var dossier: Control = auto_free(cabinet._make_dossier(i))
		var headings := dossier.find_children("*", "Label", true, false)
		assert_bool(headings.any(func(node: Label) -> bool: return node.text == label)).is_true()


func test_only_tutorial_help_repeats_the_dossier_guide() -> void:
	for id in ["case0", "case1"]:
		var game: Game = auto_free(Game.new())
		game.persist = false
		game.case_data = CaseLibrary.by_id(id).build_case()
		game.map = CaseLibrary.by_id(game.case_data.id).build_map()
		game.ui_theme = UiTheme.build()
		add_child(game)
		var dialogs := game.find_children("*", "AcceptDialog", true, false)
		var help := dialogs.filter(func(d: AcceptDialog) -> bool: return d.title == tr("HELP_TITLE"))
		assert_int(help.size()).is_equal(1)
		var labels: Array[Node] = help[0].find_children("*", "Label", true, false)
		(
			assert_bool(labels.any(func(l: Label) -> bool: return l.text == game.case_data.description))
			. is_equal(id == "case0")
		)
