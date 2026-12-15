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
	data.sfx = [{"time": 1.0, "audio": "voice.ogg"}]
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
	var archive := scanned[-1].source
	for name: String in files:
		assert_bool(archive.read_bytes(name) == files[name]).is_true()
	assert_bool(folder.rejected()).is_false()
	assert_array(Array(folder.issues)).contains(["WARN: 找不到海报"])
	assert_bool(scanned[-1].rejected()).is_true()
	assert_str(scanned[-1].issues[-1]).contains("重复")
	for p: CasePack in [folder, CasePack.new(scanned[-1].source)]:
		assert_object(p.art("screen")).is_not_null()
		assert_object(p.summary.voice_lines[0].stream).is_null()
		var game: Game = auto_free(Game.new())
		game.persist = false
		var progress := CaseOpening.new()
		add_child(progress)
		await progress.start(p)
		game.case_data = await progress.load_recordings(p)
		assert_float(progress.bar.ratio).is_equal(1.0)
		assert_object(game.case_data.sfx_events[0].stream).is_not_null()
		assert_object(p.summary.sfx_events[0].stream).is_null()
		assert_object(p.summary.voice_lines[0].stream).is_null()
		assert_int(game.case_data.voice_lines.size()).is_equal(p.summary.voice_lines.size())
		progress.hide()
		progress.queue_free()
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


func test_pack_styles_and_wall_furniture() -> void:
	var data := CaseLibrary.by_id(&"case0").json.duplicate(true)
	var path := "user://map-fixture-%d" % Time.get_ticks_usec()
	var assets := [
		"props/clock.png", "materials/walls/brick.png", "doors/oak_open.png", "doors/oak_closed.png", "stairs/iron.png"
	]
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	for asset: String in assets:
		DirAccess.make_dir_recursive_absolute(path.path_join(asset.get_base_dir()))
		img.save_png(path.path_join(asset))
	CaseJson.write_json(
		path.path_join("props/catalog.json"), {"clock": {"size": [20, 18], "mount": "wall", "block": true}}
	)
	var d: Dictionary = data.map.doors[0]
	d.style = "oak"
	data.map.rooms[0].wall_material = "brick"
	data.map.stair_style = "iron"
	data.map.stairs = [{"room_a": d.room_a, "room_b": d.room_b, "end_a": [100, 100], "end_b": [600, 100]}]
	data.map.props = [{"type": "clock", "position": d.position, "room": d.room_a}]
	var source := CaseSource.new(path)
	var map: CaseMap = auto_free(CaseJson.build_map(data.map, source))
	map.refresh()
	var prop := map.get_props()[0]
	var room := map.get_room(prop.room_name)
	assert_bool(room.contains_point(prop.position)).is_true()
	assert_bool(map.is_walkable(prop.position, room.floor_index)).is_false()
	assert_object(map.get_rooms()[0].wall_texture).is_not_null()
	assert_object(map.get_stairs()[0].style_texture).is_not_null()
	assert_object(map.get_doors()[0].open_texture).is_not_null()
	assert_float(room.closest_wall_point(prop.position).distance_to(prop.position)).is_equal_approx(
		9 + MapStyle.WALL_WIDTH * 0.5, 0.01
	)
	var issues := CaseValidator.validate(CaseJson.build_case(data, source, false), map, source)
	assert_bool(Array(issues).any(func(s: String) -> bool: return s.contains("墙饰挡住门"))).is_true()
	DirAccess.remove_absolute(path.path_join("props/catalog.json"))
	for asset: String in assets:
		DirAccess.remove_absolute(path.path_join(asset))
	for sub in ["props", "doors", "stairs", "materials/walls", "materials", ""]:
		DirAccess.remove_absolute(path.path_join(sub))
