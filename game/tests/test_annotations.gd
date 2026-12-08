extends GdUnitTestSuite


func test_annotation_roundtrip_and_legacy_default() -> void:
	var save := SaveGame.new()
	assert_bool(save.add_annotation(2.5, "  [线索]  ")).is_true()
	assert_bool(save.add_annotation(3, " ")).is_false()
	var restored := SaveGame.new()
	restored.from_dict(JSON.parse_string(JSON.stringify(save.to_dict())))
	assert_array(restored.annotations).is_equal([{"time": 2.5, "text": "[线索]"}])
	restored.from_dict({"time": 3.0})
	assert_array(restored.annotations).is_empty()


func test_flag_hits_only_marker_lane_and_seeks_exact_timestamp() -> void:
	var scrubber: Scrubber = auto_free(Scrubber.new())
	scrubber.size = Vector2(200, 44)
	scrubber.duration = 100
	scrubber.annotations = [{"time": 20.25, "text": "note"}]
	assert_float(scrubber._annotation_at(Vector2(42, 5)).time).is_equal(20.25)
	assert_dict(scrubber._annotation_at(Vector2(42, 25))).is_empty()


func test_unfiltered_annotation_appears_in_notes() -> void:
	var panel: SidePanel = auto_free(SidePanel.new())
	var map: CaseMap = auto_free(TestFixtures.make_map())
	var save := SaveGame.new()
	save.add_annotation(10.5, "[电话]")
	panel.setup(
		TestFixtures.make_case(), Transcript.new(), save, func(id: StringName) -> String: return String(id), map
	)
	assert_array(panel._note_times).is_equal([10.5])
	panel._search.text = "不存在"
	panel.refresh_notes()
	assert_array(panel._note_times).is_empty()


func test_edit_and_delete_persist_without_confusing_notes_at_same_time() -> void:
	var save := SaveGame.new()
	save.case_id = StringName("unit_annotation_%d" % Time.get_ticks_usec())
	save.add_annotation(8, "第一条")
	save.add_annotation(8, "第二条")
	assert_bool(save.edit_annotation(1, "  改过  ")).is_true()
	assert_bool(save.edit_annotation(0, " ")).is_false()
	assert_bool(save.delete_annotation(-1)).is_false()
	assert_int(save.write()).is_equal(OK)
	var reopened := SaveGame.load_for(save.case_id)
	assert_array(reopened.annotations).is_equal([{"time": 8.0, "text": "第一条"}, {"time": 8.0, "text": "改过"}])
	assert_bool(reopened.delete_annotation(0)).is_true()
	assert_int(reopened.write()).is_equal(OK)
	assert_array(SaveGame.load_for(save.case_id).annotations).is_equal([{"time": 8.0, "text": "改过"}])
	DirAccess.remove_absolute(SaveGame.path_for(save.case_id))
