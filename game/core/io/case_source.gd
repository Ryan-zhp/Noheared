@tool
class_name CaseSource
extends RefCounted
## 只读数据读取器，绝不把外部文件名传给 ResourceLoader。

const MAX_ZIP := 1024 * 1024 * 1024
const MAX_MEMBER := 64 * 1024 * 1024
var root: String
var issues := PackedStringArray()
var _document: AndroidCaseTree
var _zip: ZIPReader
var _prefix := ""


func _init(path: String, document: AndroidCaseTree = null) -> void:
	_document = document
	root = path.trim_suffix("/")
	if not safe_path(root.get_file()) or _linked(""):
		report("ERROR: 路径不合法：" + path)
	elif not builtin() and path.get_extension().to_lower() == "zip":
		if not (document.directory if document else DirAccess.dir_exists_absolute(path)):
			_open_zip(document.uri if document else root)


static func safe_path(rel: String) -> bool:
	return (
		not rel.is_empty()
		and not rel.contains("\\")
		and not rel.contains(":")
		and not Array(rel.split("/")).any(
			func(s: String) -> bool: return s in ["", ".", ".."] or not s.is_valid_filename()
		)
	)


static func safe_id(id: String) -> bool:
	return safe_path(id) and not id.contains("/")


func report(message: String) -> void:
	if message not in issues:
		issues.append(message)


func builtin() -> bool:
	return root.begins_with("res://")


func describe() -> String:
	return root if _document else ProjectSettings.globalize_path(root)


func _linked(rel: String) -> bool:
	if builtin() or _document or _zip:
		return false
	var path := root.path_join(rel) if rel else root
	while true:
		var parent := path.get_base_dir()
		if parent == path:
			break
		var dir := DirAccess.open(parent)
		if dir and dir.is_link(path.get_file()):
			return true
		if path == "user://" or (path == root and not root.begins_with("user://")):
			break
		path = parent
	return false


func _allowed(rel: String) -> bool:
	if safe_path(rel) and not _linked(rel):
		return true
	report("ERROR: 路径不合法：" + rel)
	return false


func _open_zip(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_ZIP or not _bounded_directory(file):
		report("ERROR: zip 损坏或超过大小限制")
		return
	_zip = ZIPReader.new()
	if _zip.open(path) != OK:
		report("ERROR: 无法读取 zip")
		return
	var files := _zip.get_files()
	for member in files:
		if not _allowed(member.trim_suffix("/")):
			return
	if not "case.json" in files and not files.is_empty():
		var folder := files[0].get_slice("/", 0) + "/"
		if Array(files).all(func(p: String) -> bool: return p.begins_with(folder)):
			_prefix = folder


## ZIPReader 没有提供大小查询；解压条目前先检查 ZIP32 中央目录。
func _bounded_directory(file: FileAccess) -> bool:
	var length := file.get_length()
	file.seek(maxi(0, length - 65557))
	var tail := file.get_buffer(length - file.get_position())
	for i in range(tail.size() - 22, -1, -1):
		if tail.decode_u32(i) != 0x06054b50 or i + 22 + tail.decode_u16(i + 20) != tail.size():
			continue
		var end := length - tail.size() + i
		var offset := tail.decode_u32(i + 16)
		if offset + tail.decode_u32(i + 12) != end or tail.decode_u32(i + 4) != 0:
			return false
		file.seek(offset)
		for n in tail.decode_u16(i + 10):
			var header := file.get_buffer(46)
			if header.size() != 46 or header.decode_u32(0) != 0x02014b50 or header.decode_u32(24) > MAX_MEMBER:
				return false
			file.seek(file.get_position() + header.decode_u16(28) + header.decode_u16(30) + header.decode_u16(32))
		return file.get_position() == end
	return false


func exists(rel: String) -> bool:
	if not _allowed(rel):
		return false
	if _zip:
		return _zip.file_exists(_prefix + rel)
	if _document:
		var entry := _document.find(rel)
		return entry != null and not entry.directory
	var path := root.path_join(rel)
	return FileAccess.file_exists(path) or (builtin() and ResourceLoader.exists(path))


func list(rel_dir: String) -> PackedStringArray:
	if rel_dir and not _allowed(rel_dir):
		return []
	if not _zip and _document:
		var folder := _document.find(rel_dir)
		var names := PackedStringArray()
		if folder:
			for child: AndroidCaseTree in folder.children().values():
				if not child.directory:
					names.append(child.name)
		return names
	if not _zip:
		return DirAccess.get_files_at(root.path_join(rel_dir))
	var out := PackedStringArray()
	var base := _prefix + (rel_dir + "/" if rel_dir else "")
	for member in _zip.get_files():
		if member.begins_with(base) and not member.trim_prefix(base).contains("/"):
			out.append(member.trim_prefix(base))
	return out


func _bytes(rel: String) -> PackedByteArray:
	if not exists(rel):
		return []
	if _zip:
		return _zip.read_file(_prefix + rel)
	var path := _document.find(rel).uri if _document else root.path_join(rel)
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_MEMBER:
		report("ERROR: 文件不可读或超过大小限制：" + rel)
		return []
	return file.get_buffer(file.get_length())


func text(rel: String) -> String:
	return _bytes(rel).get_string_from_utf8()


func texture(rel: String) -> Texture2D:
	if not exists(rel) or rel.get_extension() not in ["jpg", "png"]:
		return null
	if builtin():
		return load(root.path_join(rel)) as Texture2D
	var img := Image.new()
	var bytes := _bytes(rel)
	var err := img.load_png_from_buffer(bytes) if rel.ends_with(".png") else img.load_jpg_from_buffer(bytes)
	return ImageTexture.create_from_image(img) if err == OK else null


func audio(rel: String) -> AudioStream:
	if not exists(rel) or not rel.ends_with(".ogg"):
		return null
	if builtin():
		return load(root.path_join(rel)) as AudioStream
	return AudioStreamOggVorbis.load_from_buffer(_bytes(rel))
