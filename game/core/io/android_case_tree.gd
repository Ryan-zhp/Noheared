@tool
class_name AndroidCaseTree
extends RefCounted
## 系统文件选择器给的是文档树 URI，不是磁盘路径。只在用户授权的树内按需列目录。

var name: String
var uri: String
var directory: bool
var _doc: Object
var _children := {}
var _listed := false


static func _activity() -> Object:
	return Engine.get_singleton("AndroidRuntime").getActivity()


static func _uri(path: String) -> Object:
	return Engine.get_singleton("JavaClassWrapper").wrap("android.net.Uri").parse(path)


static func open(path: String) -> AndroidCaseTree:
	if not OS.has_feature("android") or not path.begins_with("content://"):
		return null
	var docs: Object = Engine.get_singleton("JavaClassWrapper").wrap("androidx.documentfile.provider.DocumentFile")
	var doc: Object = docs.fromTreeUri(_activity(), _uri(path))
	if doc == null or not doc.isDirectory() or not doc.canRead():
		return null
	return AndroidCaseTree.new(doc)


static func permission(path: String, keep: bool) -> void:
	if not OS.has_feature("android") or not path.begins_with("content://"):
		return
	var resolver: Object = _activity().getContentResolver()
	if keep:
		resolver.takePersistableUriPermission(_uri(path), 1)
	else:
		resolver.releasePersistableUriPermission(_uri(path), 1)


func _init(doc: Object) -> void:
	_doc = doc
	name = str(doc.getName())
	uri = str(doc.getUri().toString())
	directory = doc.isDirectory()


func children() -> Dictionary:
	if not _listed and directory:
		_listed = true
		for child: Object in _doc.listFiles():
			var entry := AndroidCaseTree.new(child)
			if CaseSource.safe_id(entry.name):
				_children[entry.name] = entry
	return _children


func find(rel: String) -> AndroidCaseTree:
	var node := self
	for part in rel.split("/", false):
		node = node.children().get(part)
		if not node:
			return null
	return node
