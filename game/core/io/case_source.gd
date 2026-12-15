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
var _members := {}
var _prefix := ""
var _snapshot: FileAccess
var _offsets := {}
var _archive: FileAccess
var _directory_start := 0


func _init(path: String, document: AndroidCaseTree = null, deferred := false) -> void:
	_document = document
	root = path.trim_suffix("/")
	if deferred:
		return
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
	return root if root.begins_with("content://") else ProjectSettings.globalize_path(root)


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
	_archive = file
	var index := 0
	for member in files:
		if member in _members:
			report("ERROR: ZIP 文件名重复：" + member)
			return
		if _offsets.has(index):
			_offsets[member] = _offsets[index]
			_offsets.erase(index)
		index += 1
		if not _allowed(member.trim_suffix("/")):
			return
		_members[member] = true
	if not "case.json" in files and not files.is_empty():
		var folder := files[0].get_slice("/", 0) + "/"
		if Array(files).all(func(p: String) -> bool: return p.begins_with(folder)):
			_prefix = folder


func needs_document_tree() -> bool:
	return _document != null and _zip == null


## Android 文档提供器上的随机查找代价很高。仅在打开录音时顺序读取一份有界的
## 临时快照；快照仍走相同的 ZIP 目录校验。失败则回退到原读取器。
func playback_source() -> CaseSource:
	if not _document or not _zip:
		return self
	var input := FileAccess.open(_document.uri, FileAccess.READ)
	if not input or input.get_length() <= 0 or input.get_length() > MAX_ZIP:
		return self
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE, "earwitness-", "zip")
	if not temp:
		return self
	while input.get_position() < input.get_length():
		var count := mini(input.get_length() - input.get_position(), 1024 * 1024)
		var bytes := input.get_buffer(count)
		if bytes.size() != count or not temp.store_buffer(bytes):
			return self
	temp.flush()
	var snapshot := CaseSource.new(temp.get_path_absolute())
	if not snapshot.issues.is_empty() or snapshot._zip == null or snapshot.text("case.json") != text("case.json"):
		return self
	snapshot._snapshot = temp
	return snapshot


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
		_directory_start = offset
		file.seek(offset)
		for n in tail.decode_u16(i + 10):
			var header := file.get_buffer(46)
			if header.size() != 46 or header.decode_u32(0) != 0x02014b50 or header.decode_u32(24) > MAX_MEMBER:
				return false
			if header.decode_u16(10) == 8 and not (header.decode_u16(8) & 1):
				_offsets[n] = header
			file.seek(file.get_position() + header.decode_u16(28) + header.decode_u16(30) + header.decode_u16(32))
		return file.get_position() == end
	return false


func exists(rel: String) -> bool:
	if not _allowed(rel):
		return false
	if _zip:
		return _members.has(_prefix + rel)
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
	for member: String in _members:
		if member.begins_with(base) and not member.trim_prefix(base).contains("/"):
			out.append(member.trim_prefix(base))
	return out


## ZIPReader 按文件名查找会反复遍历中央目录。常见 DEFLATE 条目用已校验的偏移直接读取，
## 给同一压缩流补上 gzip 头、CRC 和原长，交由引擎限长解压。其他格式仍由 ZIPReader 处理。
func _inflate(member: String, header: PackedByteArray) -> PackedByteArray:
	var start := header.decode_u32(42)
	var compressed := header.decode_u32(20)
	var length := header.decode_u32(24)
	if length == 0 or compressed > MAX_MEMBER or start + 30 + compressed > _directory_start:
		return []
	_archive.seek(start)
	var local := _archive.get_buffer(30)
	if local.size() != 30 or local.decode_u32(0) != 0x04034b50 or local.decode_u16(8) != 8:
		return []
	var name_size := local.decode_u16(26)
	var offset := start + 30 + name_size + local.decode_u16(28)
	if offset + compressed > _directory_start or _archive.get_buffer(name_size) != member.to_utf8_buffer():
		return []
	_archive.seek(offset)
	var payload := _archive.get_buffer(compressed)
	if payload.size() != compressed:
		return []
	var gzip := PackedByteArray([31, 139, 8, 0, 0, 0, 0, 0, 0, 255])
	gzip.append_array(payload)
	gzip.append_array(header.slice(16, 20))
	gzip.append_array(header.slice(24, 28))
	return gzip.decompress(length, FileAccess.COMPRESSION_GZIP)


func read_bytes(rel: String) -> PackedByteArray:
	if not exists(rel):
		return []
	if _zip:
		var member := _prefix + rel
		if _offsets.has(member):
			var bytes := _inflate(member, _offsets[member])
			if not bytes.is_empty():
				return bytes
		return _zip.read_file(member)
	var path := _document.find(rel).uri if _document else root.path_join(rel)
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_MEMBER:
		report("ERROR: 文件不可读或超过大小限制：" + rel)
		return []
	return file.get_buffer(file.get_length())


func text(rel: String) -> String:
	return read_bytes(rel).get_string_from_utf8()


func texture(rel: String) -> Texture2D:
	if not exists(rel) or rel.get_extension() not in ["jpg", "png"]:
		return null
	if builtin():
		return load(root.path_join(rel)) as Texture2D
	return decode_texture(rel, read_bytes(rel))


static func decode_texture(rel: String, bytes: PackedByteArray) -> Texture2D:
	var img := Image.new()
	var err := img.load_png_from_buffer(bytes) if rel.ends_with(".png") else img.load_jpg_from_buffer(bytes)
	return ImageTexture.create_from_image(img) if err == OK else null


func audio(rel: String) -> AudioStream:
	if not exists(rel) or not rel.ends_with(".ogg"):
		return null
	if builtin():
		return load(root.path_join(rel)) as AudioStream
	return AudioStreamOggVorbis.load_from_buffer(read_bytes(rel))
