extends GdUnitTestSuite


func test_both_questions_and_identities_must_be_correct() -> void:
	var data := TestFixtures.make_case()
	var identities := {"W": "行人", "S": "坐着的人"}
	var partial := Scoring.evaluate(data, {"W": "行人"}, {"q1": "行人"})
	assert_bool(partial.solved()).is_false()
	assert_int(partial.identities_correct).is_equal(1)
	assert_array(partial.wrong_questions).is_empty()
	var wrong := Scoring.evaluate(data, identities, {"q1": "坐着的人"})
	assert_bool(wrong.solved()).is_false()
	assert_array(wrong.wrong_questions).contains([&"q1"])
	assert_bool(Scoring.evaluate(data, identities, {"q1": "行人"}).solved()).is_true()


func test_grade_counts_submissions_across_reload_and_sticks() -> void:
	var data := TestFixtures.make_case()
	var miss := Scoring.evaluate(data, {}, {})
	var hit := Scoring.evaluate(data, {"W": "行人", "S": "坐着的人"}, {"q1": "行人"})
	for n in range(1, 6):
		var save := SaveGame.new()
		for i in n - 1:
			save.record_submission(miss)
		var loaded := SaveGame.new()
		loaded.from_dict(save.to_dict())
		loaded.record_submission(hit)
		assert_int(loaded.submissions).is_equal(n)
		loaded.record_submission(miss)
		loaded.record_submission(hit)
		save.from_dict(loaded.to_dict())
		assert_bool(save.solved).is_true()
		assert_str(save.grade).is_equal(["S", "A", "A", "B", "B"][n - 1])
		assert_int(save.submissions).is_equal(n + 2)


func test_legacy_solved_save_has_no_invented_grade() -> void:
	var save := SaveGame.new()
	save.from_dict({"solved": true, "best_score": 0.8, "identities": {"W": "行人"}})
	assert_int(save.submissions).is_equal(0)
	assert_bool(save.solved).is_true()
	assert_str(save.grade).is_empty()
	assert_str(save.identities.W).is_equal("行人")
