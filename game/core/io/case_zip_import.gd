class_name CaseZipImport
extends RefCounted
## 先复制到私有暂存区，关闭并校验后才让档案室看到新卷。


static func install(path: String, root := CaseLibrary.USER_ROOT) -> String:
	var input := FileAccess.open(path, FileAccess.READ)
	if not input:
		return TranslationServer.translate("REEL_READ_FAILED")
	var length := input.get_length()
	if length <= 0 or length > CaseSource.MAX_ZIP:
		return TranslationServer.translate("REEL_READ_FAILED")
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		return TranslationServer.translate("REEL_WRITE_FAILED")
	var stage := root.get_base_dir().path_join("earwitness-import.tmp.zip")
	var error := _copy(input, length, stage)
	if error.is_empty():
		error = _publish(stage, root)
	if FileAccess.file_exists(stage):
		DirAccess.remove_absolute(stage)
	return error


static func _copy(input: FileAccess, remaining: int, stage: String) -> String:
	var out := FileAccess.open(stage, FileAccess.WRITE)
	if not out:
		return TranslationServer.translate("REEL_WRITE_FAILED")
	while remaining > 0:
		var count := mini(remaining, 1024 * 1024)
		var chunk := input.get_buffer(count)
		if chunk.size() != count or not out.store_buffer(chunk):
			return TranslationServer.translate("REEL_WRITE_FAILED")
		remaining -= count
	out.flush()
	return "" if out.get_error() == OK else TranslationServer.translate("REEL_WRITE_FAILED")


static func _publish(stage: String, root: String) -> String:
	var pack := CasePack.new(CaseSource.new(stage))
	if pack.rejected():
		return "\n".join(pack.issues).left(500)
	var id := String(pack.summary.id)
	var target := root.path_join(id + ".zip")
	if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target):
		return TranslationServer.translate("REEL_DUPLICATE")
	for other in CaseLibrary.scan(root, AppSettings.current.case_directory()):
		if not other.rejected() and other.summary.id == pack.summary.id:
			return TranslationServer.translate("REEL_DUPLICATE")
	pack = null
	if DirAccess.rename_absolute(stage, target) != OK:
		return TranslationServer.translate("REEL_WRITE_FAILED")
	return ""
