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


func font_size() -> int:
	return clampi(int(config.get_value("settings", "font_size", 22)), 16, 38)


func apply(window: Window) -> void:
	AudioServer.set_bus_volume_db(0, gain("master"))
	AudioServer.set_bus_mute(0, volume("master") == 0)
	var fullscreen: bool = config.get_value("settings", "fullscreen", false)
	if fullscreen != (window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]):
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
