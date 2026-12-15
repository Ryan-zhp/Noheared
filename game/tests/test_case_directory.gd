extends GdUnitTestSuite

var _root: String
var _folder: String
var _prefs: AppSettings


func before_test() -> void:
	_prefs = AppSettings.current
	_root = ProjectSettings.globalize_path("user://scan-%d" % Time.get_ticks_usec())
	_folder = _root.path_join("外部片库")
	DirAccess.make_dir_recursive_absolute(_folder.path_join("sample"))
	DirAccess.make_dir_recursive_absolute(_folder.path_join("unrelated"))
	AppSettings.current = AppSettings.new()
	AppSettings.current.path = _root.path_join("settings.cfg")
	var data := CaseLibrary.by_id(&"case0").json.duplicate(true)
	data.id = "scan_folder"
	CaseJson.write_json(_folder.path_join("sample/case.json"), data)
	data.id = "scan_archive"
	var zip := ZIPPacker.new()
	zip.open(_folder.path_join("other.ZIP"))
	zip.start_file("case.json")
	zip.write_file(JSON.stringify(data).to_utf8_buffer())
	zip.close_file()
	zip.close()


func after_test() -> void:
	AppSettings.current = _prefs
	CaseLibrary.list_packs(true)
	for file in ["sample/case.json", "sample", "unrelated", "other.ZIP", "bad.zip", "duplicate.zip"]:
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)
	DirAccess.remove_absolute(_root.path_join("settings.cfg"))
	DirAccess.remove_absolute(_root)


func test_folder_and_zip_reopen_refresh_and_detach() -> void:
	assert_str(AppSettings.current.case_directory()).is_empty()
	var count := CaseLibrary.list_packs(true).size()
	AppSettings.current.put("case_directory", _folder)
	AppSettings.current.read()
	assert_str(AppSettings.current.case_directory()).is_equal(_folder)
	assert_int(CaseLibrary.list_packs(true).size()).is_equal(count + 2)
	assert_object(CaseLibrary.by_id(&"scan_folder")).is_not_null()
	assert_object(CaseLibrary.by_id(&"scan_archive")).is_not_null()
	AppSettings.current.put("case_directory", _folder.path_join("sample"))
	assert_int(CaseLibrary.list_packs(true).size()).is_equal(count + 1)
	assert_object(CaseLibrary.by_id(&"scan_archive")).is_null()
	AppSettings.current.put("case_directory", "")
	assert_int(CaseLibrary.list_packs(true).size()).is_equal(count)
	assert_object(CaseLibrary.by_id(&"scan_folder")).is_null()
	assert_bool(FileAccess.file_exists(_folder.path_join("sample/case.json"))).is_true()


func test_rescan_filters_conflicts_and_missing_directory() -> void:
	var count := CaseLibrary.list_packs(true).size()
	AppSettings.current.put("case_directory", _folder)
	var shelf: CaseCabinet = auto_free(CaseCabinet.new())
	add_child(shelf)
	assert_int(shelf._packs.size()).is_equal(count + 2)
	DirAccess.copy_absolute(_folder.path_join("other.ZIP"), _folder.path_join("duplicate.zip"))
	FileAccess.open(_folder.path_join("bad.zip"), FileAccess.WRITE).close()
	shelf._scan(true)
	assert_int(shelf._packs.size()).is_equal(count + 4)
	assert_bool(shelf._packs[-4].rejected()).is_true()
	assert_str(shelf._packs[-2].issues[-1]).contains("重复")
	assert_bool(CaseLibrary.by_id(&"scan_archive").rejected()).is_false()
	AppSettings.current.put("case_directory", _folder.path_join("missing"))
	assert_int(CaseLibrary.list_packs(true).size()).is_equal(count)
	assert_bool(CaseLibrary.readable(AppSettings.current.case_directory())).is_false()


func test_same_physical_directory_is_not_counted_twice() -> void:
	var path := _folder.path_join("sample")
	var once := CaseLibrary.scan(_folder)
	var twice := CaseLibrary.scan(_folder, path)
	assert_int(twice.size()).is_equal(once.size())
	assert_int(CaseLibrary.scan(_folder, _folder).size()).is_equal(once.size())
