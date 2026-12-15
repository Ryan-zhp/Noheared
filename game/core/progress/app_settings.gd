@tool
class_name AppSettings
extends RefCounted
## 全局偏好与案件存档分开；编辑器预览默认使用原始增益。

signal changed

const PATH := "user://settings.cfg"
static var current := AppSettings.new()
var config := ConfigFile.new()
var path := PATH


func read() -> void:
	config.clear()
	if config.load(path) != OK:
		config.clear()


func put(key: String, value: Variant) -> void:
	config.set_value("settings", key, value)
	if config.save(path) != OK:
		push_warning("无法保存设置：%s" % path)
	changed.emit()


func volume(key: String) -> float:
	return clampf(float(config.get_value("settings", key, 1.0)), 0.0, 1.0)


func gain(key: String) -> float:
	return linear_to_db(maxf(volume(key), 0.00001))


func case_directory() -> String:
	var value: Variant = config.get_value("settings", "case_directory", "")
	if (
		value is String
		and (value.begins_with("content://") or (value.is_absolute_path() and not value.contains("://")))
	):
		return value
	return ""


func developer() -> bool:
	return config.get_value("settings", "developer", false)


func font_size() -> int:
	return clampi(int(config.get_value("settings", "font_size", 22)), 16, 38)


## 开场动画："first" 每个案件只播第一次（默认），"always" 每次都播，"off" 不播。
func intro_mode() -> String:
	return str(config.get_value("settings", "intro", "first"))


func wants_intro(case_id: StringName) -> bool:
	match intro_mode():
		"off":
			return false
		"always":
			return true
	return not (config.get_value("settings", "intro_seen", []) as Array).has(String(case_id))


func mark_intro_seen(case_id: StringName) -> void:
	var seen: Array = (config.get_value("settings", "intro_seen", []) as Array).duplicate()
	if not seen.has(String(case_id)):
		seen.append(String(case_id))
		put("intro_seen", seen)


func apply(window: Window) -> void:
	AudioServer.set_bus_volume_db(0, gain("master"))
	AudioServer.set_bus_mute(0, volume("master") == 0)
	var fullscreen: bool = config.get_value("settings", "fullscreen", false)
	if fullscreen != (window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]):
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
