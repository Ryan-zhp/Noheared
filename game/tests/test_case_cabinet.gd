extends GdUnitTestSuite


func test_index_reaches_every_case_and_last_tab_is_inside_drawer() -> void:
	var cabinet: CaseCabinet = auto_free(CaseCabinet.new())
	add_child(cabinet)
	var original := cabinet._front
	cabinet._front = 0
	cabinet._arrange(false)
	assert_int(cabinet._index.get_child_count()).is_equal(CaseLibrary.list_case_paths().size())
	var last := cabinet._cases.size() - 1
	assert_int(last).is_greater(6)
	for i in range(mini(last + 1, 9)):
		assert_float(cabinet._files[i].modulate.a).is_equal(1.0)
		assert_float(cabinet._tabs[i].get_global_rect().position.y).is_greater(cabinet._stage.global_position.y)
	(cabinet._index.get_child(last) as Button).pressed.emit()
	assert_int(cabinet._front).is_equal(last)
	cabinet._front = original
	cabinet._arrange(false)
