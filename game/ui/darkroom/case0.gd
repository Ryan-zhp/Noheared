extends "investigation.gd"
## 仅独立样片使用隔离存档和固定教学案。


func _ready() -> void:
	persist = false
	TranslationServer.set_locale("zh_CN")
	AudioBuses.setup()
	ui_theme = UiTheme.build()
	if get_viewport() == get_window():
		get_window().content_scale_aspect = (
			Window.CONTENT_SCALE_ASPECT_EXPAND if touch_layout else Window.CONTENT_SCALE_ASPECT_KEEP
		)
	get_window().title = "耳证 · 旧案重构  /  教学样片"
	var pack := CaseLibrary.by_id(&"case0")
	if not pack:
		push_error("无法打开教学案")
		get_tree().quit(1)
		return
	case_data = pack.build_case()
	map = pack.build_map()
	exit_requested.connect(get_tree().quit)
	preview = true
	super()
