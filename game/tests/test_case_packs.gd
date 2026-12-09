extends GdUnitTestSuite


func test_all_builtin_runtime_models_match_editor_resources() -> void:
	var count := 0
	for p in CaseLibrary.list_packs():
		if not p.source.builtin():
			continue
		count += 1
		var editor: CaseData = load(p.source.root.path_join("case.tres"))
		var runtime := p.build_case()
		var expected := CaseJson.export_case(editor, p.source.root)
		var actual := CaseJson.export_case(runtime, p.source.root)
		var map := p.build_map()
		actual["map"] = CaseJson.export_map(map)
		assert_dict(actual).is_equal(expected)
		var editor_map := editor.map_scene.instantiate() as CaseMap
		assert_array(Array(p.issues)).is_equal(Array(CaseValidator.validate(editor, editor_map)))
		var props := map.get_props()
		for i in props.size():
			var other := editor_map.get_props()[i]
			assert_vector(props[i].size).is_equal(other.size)
			assert_bool(props[i].blocks).is_equal(other.blocks)
		map.free()
		editor_map.free()
	assert_int(count).is_equal(10)


func test_folder_and_wrapped_zip_read_data_and_reject_conflicts() -> void:
	var root := "user://pack-test-%d" % Time.get_ticks_usec()
	var path := root.path_join("folder")
	DirAccess.make_dir_recursive_absolute(path)
	var data := CaseLibrary.by_id(&"case0").json.duplicate(true)
	data.id = "external"
	var audio: String = data.voice_lines[0].audio
	var bytes := FileAccess.get_file_as_bytes("res://cases/case0/" + audio)
	for line: Dictionary in data.voice_lines:
		line.audio = "voice.ogg"
	var files := {
		"case.json": JSON.stringify(data).to_utf8_buffer(),
		"voice.ogg": bytes,
		"art/screen.png": Image.create_empty(4, 4, false, Image.FORMAT_RGB8).save_png_to_buffer()
	}
	DirAccess.make_dir_recursive_absolute(path.path_join("art"))
	var zip := ZIPPacker.new()
	zip.open(root.path_join("wrapped.zip"))
	for key: String in files:
		var file := FileAccess.open(path.path_join(key), FileAccess.WRITE)
		file.store_buffer(files[key])
		file.close()
		zip.start_file("nested/" + key)
		zip.write_file(files[key])
		zip.close_file()
	zip.close()
	var scanned := CaseLibrary.scan(root)
	var folder := scanned[-2]
	assert_bool(folder.rejected()).is_false()
	assert_array(Array(folder.issues)).contains(["WARN: 找不到海报"])
	assert_bool(scanned[-1].rejected()).is_true()
	assert_str(scanned[-1].issues[-1]).contains("重复")
	for p: CasePack in [folder, CasePack.new(scanned[-1].source)]:
		assert_object(p.art("screen")).is_not_null()
		assert_object(p.summary.voice_lines[0].stream).is_null()
		var game: Game = auto_free(Game.new())
		game.persist = false
		game.case_data = p.build_case()
		game.map = p.build_map()
		game.ui_theme = UiTheme.build()
		add_child(game)
		assert_object(game.case_data.voice_lines[0].stream).is_not_null()
	for bad: String in ["../x", "/etc/x", "C:/x", "a\\b"]:
		assert_bool(folder.source.exists(bad)).is_false()
	for key: String in files:
		DirAccess.remove_absolute(path.path_join(key))
	DirAccess.remove_absolute(path.path_join("art"))
	for sample: String in ["{", '{"format":99,"id":"new","map":{}}', '{"id":"../bad","map":{}}']:
		var file := FileAccess.open(path.path_join("case.json"), FileAccess.WRITE)
		file.store_string(sample)
		file.close()
		assert_bool(CasePack.new(CaseSource.new(path)).rejected()).is_true()
	DirAccess.remove_absolute(path.path_join("case.json"))
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(root.path_join("wrapped.zip"))
	DirAccess.remove_absolute(root)
