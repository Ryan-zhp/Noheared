extends Node
## 在主界面、档案室和游戏界面之间切换。

var _theme: Theme
var _current: Node
var _opening := false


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
	title.resume_requested.connect(show_cabinet.bind(true))
	_swap(title)


func show_cabinet(resume_latest := false) -> void:
	var cabinet := CaseCabinet.new()
	cabinet.theme = _theme
	cabinet.resume_latest = resume_latest
	cabinet.case_chosen.connect(start_case)
	cabinet.back_requested.connect(show_title)
	_swap(cabinet)


func start_case(pack: CasePack) -> void:
	if pack == null or pack.rejected():
		push_error("无法加载退件")
		return
	if _opening:
		return
	_opening = true
	var started := Time.get_ticks_msec()
	var opening := CaseOpening.new()
	_swap(opening)
	await opening.start(pack)
	var play_intro := AppSettings.current.wants_intro(pack.summary.id)
	if not pack.source.builtin():
		var reader := pack.reopen()
		var live := CasePack.new(reader) if reader else null
		if not live or live.rejected() or live.summary.id != pack.summary.id:
			_opening = false
			show_cabinet()
			var notice := AcceptDialog.new()
			notice.dialog_text = tr("REEL_GONE")
			_current.add_child(notice)
			notice.popup_centered()
			return
		CaseLibrary.replace_pack(pack, live)
		pack = live
	if play_intro:
		var intro := ProjectionIntro.new()
		intro.theme = _theme
		intro.case_data = pack.summary
		add_child(intro)
	var data := await opening.load_recordings(pack)
	var game := preload("darkroom/investigation.gd").new()
	# 只有内置放映室采用定制布景，同名外部包仍按实际几何绘制。
	game.cinema = pack.summary.id == &"case0" and pack.source.root == "res://cases/case0"
	game.ui_theme = _theme
	game.case_data = data
	game.map = pack.build_map()
	game.exit_requested.connect(show_cabinet)
	_swap(game)
	_opening = false
	if play_intro:
		AppSettings.current.mark_intro_seen(data.id)
	if OS.is_debug_build():
		print("[开案] %s: %d ms" % [data.id, Time.get_ticks_msec() - started])


func _swap(node: Node) -> void:
	if _current:
		_current.queue_free()
	_current = node
	add_child(node)
