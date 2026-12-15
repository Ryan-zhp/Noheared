extends GdUnitTestSuite

const TEST_ROOT := "user://save_migration_test"
const OLD_DIR := TEST_ROOT + "/old/saves"
const NEW_DIR := TEST_ROOT + "/new/saves"


func before_test() -> void:
	_remove_tree(ProjectSettings.globalize_path(TEST_ROOT))


func after_test() -> void:
	_remove_tree(ProjectSettings.globalize_path(TEST_ROOT))


func test_copies_old_saves_when_new_directory_is_empty() -> void:
	_reset()
	_write_text(OLD_DIR.path_join("case1.json"), '{"time": 12.5}')
	var copied := SaveGame.migrate_legacy_saves(
		ProjectSettings.globalize_path(NEW_DIR), ProjectSettings.globalize_path(OLD_DIR)
	)
	assert_int(copied).is_equal(1)
	assert_float(_read_time(NEW_DIR.path_join("case1.json"))).is_equal(12.5)


func test_migration_runs_only_once() -> void:
	_reset()
	_write_text(OLD_DIR.path_join("case1.json"), '{"time": 1.0}')
	(
		assert_int(
			SaveGame.migrate_legacy_saves(
				ProjectSettings.globalize_path(NEW_DIR), ProjectSettings.globalize_path(OLD_DIR)
			)
		)
		. is_equal(1)
	)
	assert_int(DirAccess.remove_absolute(ProjectSettings.globalize_path(NEW_DIR.path_join("case1.json")))).is_equal(OK)
	(
		assert_int(
			SaveGame.migrate_legacy_saves(
				ProjectSettings.globalize_path(NEW_DIR), ProjectSettings.globalize_path(OLD_DIR)
			)
		)
		. is_equal(0)
	)
	assert_bool(FileAccess.file_exists(ProjectSettings.globalize_path(NEW_DIR.path_join("case1.json")))).is_false()


func test_existing_new_save_is_never_overwritten() -> void:
	_reset()
	_write_text(OLD_DIR.path_join("case1.json"), '{"time": 1.0}')
	_write_text(NEW_DIR.path_join("case1.json"), '{"time": 9.0}')
	(
		assert_int(
			SaveGame.migrate_legacy_saves(
				ProjectSettings.globalize_path(NEW_DIR), ProjectSettings.globalize_path(OLD_DIR)
			)
		)
		. is_equal(0)
	)
	assert_float(_read_time(NEW_DIR.path_join("case1.json"))).is_equal(9.0)


func _reset() -> void:
	_remove_tree(ProjectSettings.globalize_path(TEST_ROOT))


func _read_time(path: String) -> float:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(path)))
	assert_bool(parsed is Dictionary).is_true()
	return float(parsed.get("time", -1.0))


func _write_text(path: String, text: String) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	var file := FileAccess.open(absolute, FileAccess.WRITE)
	assert_object(file).is_not_null()
	file.store_string(text)
	file.close()


func _remove_tree(path: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		return
	directory.include_hidden = true
	for file: String in directory.get_files():
		directory.remove(file)
	for dir: String in directory.get_directories():
		_remove_tree(path.path_join(dir))
	directory.remove(path)


func test_resume_uses_newest_readable_save_from_available_cases() -> void:
	var paths := PackedStringArray(["a", "b", "c"])
	assert_str(SaveGame.latest_case_id(paths, NEW_DIR)).is_empty()
	_write_text(NEW_DIR.path_join("a.json"), '{"time": 12.0}')
	# FileAccess 暴露秒级修改时间。跨过一秒以验证真实文件排序。
	await get_tree().create_timer(1.1).timeout
	_write_text(NEW_DIR.path_join("b.json"), '{"time": 3.0}')
	_write_text(NEW_DIR.path_join("c.json"), "broken")
	_write_text(NEW_DIR.path_join("unavailable.json"), "{}")
	assert_str(SaveGame.latest_case_id(paths, NEW_DIR)).is_equal(paths[1])


func test_title_can_find_a_local_save_without_loading_the_archive() -> void:
	var dir := "user://local-save-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	assert_bool(SaveGame.has_local_save(dir)).is_false()
	var path := dir.path_join("story.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	assert_bool(SaveGame.has_local_save(dir)).is_false()
	CaseJson.write_json(path, {"time": 10})
	assert_bool(SaveGame.has_local_save(dir)).is_true()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
