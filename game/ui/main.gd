extends Node
## 在主界面、档案室和游戏界面之间切换。

var _theme: Theme
var _current: Node


func _ready() -> void:
	SaveGame.migrate_legacy_saves()
	AppSettings.current.read()
	TranslationServer.set_locale(
		AppSettings.current.config.get_value("settings", "locale", TranslationServer.get_locale())
	)
	AppSettings.current.apply(get_window())
	AppSettings.current.changed.connect(func() -> void: AppSettings.current.apply(get_window()))
	_theme = UiTheme.build()
	AudioBuses.setup()
	get_window().title = tr("APP_TITLE")
	show_title()


func show_title() -> void:
	var title := TitleScreen.new()
	title.theme = _theme
	title.start_requested.connect(show_cabinet)
	title.resume_requested.connect(start_case)
	_swap(title)


func show_cabinet() -> void:
	var cabinet := CaseCabinet.new()
	cabinet.theme = _theme
	cabinet.case_chosen.connect(start_case)
	cabinet.back_requested.connect(show_title)
	_swap(cabinet)


func start_case(path: String) -> void:
	var data := CaseLibrary.load_case(path)
	if data == null:
		push_error("无法加载案件：%s" % path)
		return
	var game := Game.new()
	game.ui_theme = _theme
	game.case_data = data
	game.exit_requested.connect(show_cabinet)
	_swap(game)
	if AppSettings.current.wants_intro(data.id):
		AppSettings.current.mark_intro_seen(data.id)
		var intro := ProjectionIntro.new()
		intro.theme = _theme
		intro.case_data = data
		add_child(intro)


func _swap(node: Node) -> void:
	if _current:
		_current.queue_free()
	_current = node
	add_child(node)
