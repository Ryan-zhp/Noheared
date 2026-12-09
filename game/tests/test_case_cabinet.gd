extends GdUnitTestSuite


func test_shelf_selection_and_tutorial_dossier() -> void:
	var cabinet: CaseCabinet = auto_free(CaseCabinet.new())
	add_child(cabinet)
	assert_int(cabinet._visible.size()).is_equal(CaseLibrary.list_packs().size())
	var pack := CaseLibrary.by_id(&"case0")
	cabinet._select(pack)
	cabinet._open()
	var headings := cabinet._dossier.find_children("*", "Label", true, false)
	assert_bool(headings.any(func(l: Label) -> bool: return l.text == tr("CASE_TUTORIAL"))).is_true()


func test_layers_search_sort_status_and_returns() -> void:
	var packs := CaseLibrary.list_packs().duplicate()
	var rejected := CasePack.new(CaseSource.new("user://missing-test"))
	packs.append(rejected)
	var a := CasePack.new(CaseSource.new("user://external1"))
	a.issues.clear()
	a.json = {"author": "Ink", "series": "Night"}
	packs.append(a)
	var b := CasePack.new(CaseSource.new("user://external2"))
	b.issues.clear()
	packs.append(b)
	var save := SaveGame.new()
	save.solved = true
	var saves := {a: save}
	var rows := ReelIndex.layers(packs, saves, 0, 1, "")
	assert_array(rows.keys()).is_equal([ReelIndex.COLLECTION, "1Night", ReelIndex.UNFILED, ReelIndex.REJECTED])
	assert_object(rows[ReelIndex.COLLECTION][0]).is_same(CaseLibrary.by_id(&"case0"))
	assert_array(ReelIndex.layers(packs, saves, 2, 0, "ink").keys()).is_equal(["1Night"])
	assert_dict(ReelIndex.layers(packs, saves, 1, 0, "Night")).is_empty()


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
