class_name SettingsDialog
extends AcceptDialog

## 案件内容提供其他语言后重新开放；隐藏入口不覆盖原有 locale 偏好。
const SHOW_LANGUAGE_PICKER := false
const INTRO_MODES: Array[String] = ["first", "always", "off"]


static func open(parent: Control) -> void:
	var dialog := SettingsDialog.new()
	dialog.theme = parent.theme
	parent.add_child(dialog)
	dialog.popup_centered(Vector2i(480, 0))


func _ready() -> void:
	var body := DialogChrome.setup(self, tr("MENU_SETTINGS"))
	visibility_changed.connect(
		func() -> void:
			if not visible:
				queue_free()
	)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	for key: String in ["master", "voice", "sfx", "steps"]:
		_label(grid, "SETTINGS_" + key.to_upper())
		_slider(grid, key, 0, 100, roundi(AppSettings.current.volume(key) * 100))
	_label(grid, "SETTINGS_FONT")
	_slider(grid, "font_size", 16, 38, AppSettings.current.font_size())
	_label(grid, "SETTINGS_FULLSCREEN")
	var fs := CheckButton.new()
	fs.text = tr("SETTINGS_FULLSCREEN")
	fs.button_pressed = AppSettings.current.config.get_value("settings", "fullscreen", false)
	fs.toggled.connect(func(on: bool) -> void: AppSettings.current.put("fullscreen", on))
	grid.add_child(fs)
	_label(grid, "ANNOTATION")
	var overlay := CheckButton.new()
	overlay.text = tr("SHOW_OVERLAY")
	overlay.button_pressed = AppSettings.current.config.get_value("settings", "overlay", true)
	overlay.toggled.connect(func(on: bool) -> void: AppSettings.current.put("overlay", on))
	grid.add_child(overlay)
	_label(grid, "DESK_ATMOSPHERE")
	var film := CheckButton.new()
	film.text = tr("FILM_GRAIN")
	film.button_pressed = AppSettings.current.config.get_value("settings", "film_grain", true)
	film.toggled.connect(func(on: bool) -> void: AppSettings.current.put("film_grain", on))
	grid.add_child(film)
	_label(grid, "INTRO_ANIMATION")
	var intro := OptionButton.new()
	for key: String in INTRO_MODES:
		intro.add_item(tr("INTRO_" + key.to_upper()))
	intro.select(maxi(INTRO_MODES.find(AppSettings.current.intro_mode()), 0))
	intro.item_selected.connect(func(i: int) -> void: AppSettings.current.put("intro", INTRO_MODES[i]))
	grid.add_child(intro)
	if not OS.has_feature("android"):
		_label(grid, "REEL_DIRECTORY")
		var open_dir := Button.new()
		open_dir.text = tr("REEL_OPEN_DIR")
		open_dir.pressed.connect(
			func() -> void:
				if DirAccess.make_dir_recursive_absolute(CaseLibrary.USER_ROOT) == OK:
					OS.shell_open(ProjectSettings.globalize_path(CaseLibrary.USER_ROOT))
		)
		grid.add_child(open_dir)
	_label(grid, "REEL_DEVELOPER")
	var dev := CheckButton.new()
	dev.button_pressed = AppSettings.current.developer()
	dev.toggled.connect(func(on: bool) -> void: AppSettings.current.put("developer", on))
	grid.add_child(dev)
	if SHOW_LANGUAGE_PICKER:
		_add_language_picker(grid)


func _add_language_picker(grid: GridContainer) -> void:
	_label(grid, "SETTINGS_LANGUAGE")
	var lang := OptionButton.new()
	lang.add_item("中文")
	lang.add_item("English")
	var locale: String = AppSettings.current.config.get_value("settings", "locale", TranslationServer.get_locale())
	lang.select(1 if locale.begins_with("en") else 0)
	lang.item_selected.connect(func(i: int) -> void: AppSettings.current.put("locale", "en" if i else "zh_CN"))
	grid.add_child(lang)


func _label(grid: GridContainer, key: String) -> void:
	var label := Label.new()
	label.text = tr(key)
	grid.add_child(label)


func _slider(grid: GridContainer, key: String, low: int, high: int, initial: int) -> void:
	var row := HBoxContainer.new()
	grid.add_child(row)
	var slider := HSlider.new()
	slider.custom_minimum_size.x = 160
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.min_value = low
	slider.max_value = high
	slider.step = 1
	slider.value = initial
	row.add_child(slider)
	var value := Label.new()
	value.custom_minimum_size.x = 48
	var format := "%d" if key == "font_size" else "%d%%"
	value.text = format % initial
	row.add_child(value)
	slider.value_changed.connect(
		func(v: float) -> void:
			value.text = format % v
			AppSettings.current.put(key, v if key == "font_size" else v / 100.0)
	)
