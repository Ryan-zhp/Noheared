class_name CaseCabinet
extends Control

signal case_chosen(pack: CasePack)
signal back_requested

const DESK := preload("res://art/title/desk.jpg")
const PHOTO_DIR := "res://art/title/photo_%s.png"
const STAGE := Vector2(1600, 900)
const MANILA := Color("cbb683")
const MANILA_DARK := Color("917b57")
const PAPER := ArchivePaper.SHEET
const INK := ArchivePaper.INK
const INK_SOFT := ArchivePaper.MUTED
const STAMP := ArchivePaper.OXBLOOD
const CREAM := ArchivePaper.CARD
const STEEL := Color("312d29")
static var _last_path := ""
var _stage := Control.new()
var _packs: Array[CasePack]
var _saves := {}
var _layer_tabs := HBoxContainer.new()
var _rows := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _details := Panel.new()
var _top := HBoxContainer.new()
var _search := LineEdit.new()
var _filter := 0
var _sort := 0
var _chips: Array[Button] = []
var _visible: Array[CasePack] = []
var _spines := {}
var _selected: CasePack
var _dossier: Control
var _reject_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = DESK
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.42, 0.36, 0.30)
	add_child(bg)
	add_child(_stage)
	_stage.size = STAGE
	_stage.add_child(_top)
	_top.position = Vector2(42, 30)
	_top.add_theme_constant_override("separation", 12)
	_top.add_child(_line(tr("CABINET_TITLE"), 38, CREAM, UiTheme.serif_font()))
	for key: String in ["REEL_ALL", "REEL_OPEN", "REEL_SOLVED"]:
		var chip := _chip(tr(key), _set_filter.bind(_chips.size()))
		_chips.append(chip)
		_top.add_child(chip)
	var order := OptionButton.new()
	for key: String in ["REEL_NUMBER", "REEL_DURATION", "REEL_CAST"]:
		order.add_item(tr(key))
	order.add_theme_font_override("font", UiTheme.serif_font())
	order.add_theme_font_size_override("font_size", 19)
	order.add_theme_color_override("font_color", INK)
	order.add_theme_stylebox_override("normal", _box(Color("f2dfbb"), Color("8d3027"), 7, 2))
	order.add_theme_stylebox_override("hover", _box(Color("faedcf"), Color("8d3027"), 7, 2))
	order.item_selected.connect(
		func(i: int) -> void:
			_sort = i
			_rebuild()
	)
	_top.add_child(order)
	_search.placeholder_text = tr("REEL_SEARCH")
	_search.custom_minimum_size.x = 270
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_s: String) -> void: _rebuild())
	_top.add_child(_search)
	if AppSettings.current.developer():
		_top.add_child(_chip(tr("REEL_SCAN"), _scan.bind(true)))
	_reject_button = _chip("", _jump_reject)
	_top.add_child(_reject_button)
	var back := _chip(tr("BACK_MENU"), back_requested.emit)
	back.position = Vector2(1460, 32)
	_stage.add_child(back)
	var rack := Panel.new()
	rack.position = Vector2(40, 108)
	rack.size = Vector2(1000, 745)
	rack.add_theme_stylebox_override("panel", _box(Color("191817"), Color("605447"), 5, 8))
	_stage.add_child(rack)
	var index_scroll := ScrollContainer.new()
	index_scroll.position = Vector2(16, 681)
	index_scroll.size = Vector2(968, 54)
	index_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	index_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	rack.add_child(index_scroll)
	index_scroll.add_child(_layer_tabs)
	_scroll.position = Vector2(16, 12)
	_scroll.size = rack.size - Vector2(32, 88)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rack.add_child(_scroll)
	_scroll.add_child(_rows)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.get_v_scroll_bar().value_changed.connect(_redraw_spines)
	_stage.add_child(_details)
	_details.position = Vector2(1080, 110)
	_details.size = Vector2(468, 738)
	_details.add_theme_stylebox_override("panel", _box(PAPER, MANILA_DARK, 5, 3))
	_scan(false)
	resized.connect(_fit)
	_fit()


func _chip(label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	ArchivePaper.button(b)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action)
	return b


func _fit() -> void:
	var s := minf(size.x / STAGE.x, size.y / STAGE.y)
	_stage.scale = Vector2(s, s)
	_stage.position = (size - STAGE * s) * 0.5


func _scan(refresh: bool) -> void:
	_packs = CaseLibrary.list_packs(refresh)
	_saves.clear()
	for pack in _packs:
		if not pack.rejected() and FileAccess.file_exists(SaveGame.path_for(pack.summary.id)):
			_saves[pack] = SaveGame.load_for(pack.summary.id)
	var count := _packs.filter(func(p: CasePack) -> bool: return p.rejected()).size()
	_reject_button.visible = count > 0
	_reject_button.text = tr("REEL_RETURNS") % count
	_rebuild()


func _set_filter(i: int) -> void:
	_filter = i
	_rebuild()


func _clear(parent: Node) -> void:
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()


func _rebuild() -> void:
	_clear(_rows)
	_clear(_layer_tabs)
	_spines.clear()
	_visible.clear()
	for i in _chips.size():
		_chips[i].modulate = Color.WHITE
		var active := i == _filter
		var selected_style := _box(
			Color("8d3027") if active else Color("e6d4b0"),
			Color("f2d18b") if active else Color("a68d68"),
			9,
			3 if active else 1
		)
		_chips[i].add_theme_stylebox_override("normal", selected_style)
		_chips[i].add_theme_stylebox_override("hover", selected_style)
		_chips[i].add_theme_color_override("font_color", CREAM if active else INK)
	var layers := ReelIndex.layers(_packs, _saves, _filter, _sort, _search.text)
	var restore: CasePack
	for layer: String in layers:
		_add_layer(layer, layers[layer])
	for pack in _visible:
		if pack.source.root == _last_path:
			restore = pack
	if _visible.is_empty():
		_rows.add_child(_line(tr("REEL_EMPTY"), 22, CREAM, UiTheme.serif_font()))
	_select(restore if restore else (_visible[0] if _visible else null))


func _add_layer(layer: String, row: Array) -> void:
	var title := str(
		(
			{
				ReelIndex.COLLECTION: tr("REEL_COLLECTION"),
				ReelIndex.UNFILED: tr("REEL_UNFILED"),
				ReelIndex.REJECTED: tr("REEL_REJECT")
			}
			. get(layer, layer.substr(1))
		)
	)
	_layer_tabs.add_child(_chip(title, _select.bind(row[0])))
	var authors := PackedStringArray()
	var solved := 0
	for pack: CasePack in row:
		var author := str(pack.json.get("author", ""))
		if author and not pack.source.builtin() and author not in authors:
			authors.append(author)
		if _saves.has(pack) and _saves[pack].solved:
			solved += 1
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ArchivePaper.surface(Color("ad9064"), 6))
	_rows.add_child(bar)
	var head := HBoxContainer.new()
	bar.add_child(head)
	var author_text := "    " + " / ".join(authors) if not authors.is_empty() else ""
	var separator := "      ·      " if not authors.is_empty() else "      "
	var count_text := tr("REEL_COUNT") % [solved, row.size()]
	var plate := _line("  ●   %s%s%s%s" % [title, author_text, separator, count_text], 20, INK, UiTheme.serif_font())
	plate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(plate)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size.y = 246
	for sign_value: int in [-1, 1]:
		head.add_child(_chip("‹" if sign_value < 0 else "›", func() -> void: sc.scroll_horizontal += sign_value * 300))
	_rows.add_child(sc)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 1)
	sc.add_child(line)
	for pack: CasePack in row:
		var spine := ReelSpine.new()
		spine.pack = pack
		spine.save = _saves.get(pack)
		spine.fresh = not _saves.has(pack)
		spine.developer = AppSettings.current.developer()
		spine.pressed.connect(_select.bind(pack))
		line.add_child(spine)
		_visible.append(pack)
		_spines[pack] = spine
	sc.get_h_scroll_bar().value_changed.connect(_redraw_spines)


func _redraw_spines(_value: float) -> void:
	for spine: ReelSpine in _spines.values():
		if not spine._requested:
			spine.queue_redraw()


func _select(pack: CasePack) -> void:
	_selected = pack
	for p: CasePack in _spines:
		_spines[p].selected = p == pack
		_spines[p].queue_redraw()
	_clear(_details)
	_details.visible = pack != null
	if not pack:
		return
	_last_path = pack.source.root
	var spine: ReelSpine = _spines[pack]
	var sc: ScrollContainer = spine.get_parent().get_parent()
	sc.ensure_control_visible.call_deferred(spine)
	_scroll.ensure_control_visible.call_deferred(sc)
	_build_details(pack)


func _build_details(pack: CasePack) -> void:
	var data := pack.summary
	var serif := UiTheme.serif_font()
	var mono := UiTheme.mono_font()
	var x := 30
	_details.add_child(_text(ArchivePaper.file_label(data), Vector2(x, 22), 410, 19, INK_SOFT, mono, 1))
	var picture := _photo(_poster(data) if not pack.rejected() else null, Vector2(146, 193), 6)
	picture.position = Vector2(287, 75)
	picture.rotation_degrees = 3
	_details.add_child(picture)
	_details.add_child(_text(data.title, Vector2(x, 87), 245, 35, INK, serif, 3))
	if not pack.rejected():
		var status := tr("REEL_OPEN")
		if _saves.has(pack) and _saves[pack].solved:
			status = tr("CASE_SOLVED") + " · " + _saves[pack].grade_label()
		_details.add_child(_text(status, Vector2(x, 217), 235, 21, STAMP, serif))
		var meta := (
			"%s   ·   %s"
			% [tr("CASE_DURATION") % UiTheme.format_time(data.duration), tr("CASE_CHARACTERS") % data.characters.size()]
		)
		_details.add_child(_text(meta, Vector2(x, 298), 410, 20, INK, mono, 2))
	if not pack.source.builtin():
		_details.add_child(
			_text(
				"%s   %s   %s" % [tr("REEL_EXTERNAL"), pack.json.get("author", ""), pack.json.get("version", "")],
				Vector2(x, 340),
				410,
				20,
				STAMP,
				serif,
				2
			)
		)
	var info := ScrollContainer.new()
	info.position = Vector2(x, 405)
	info.size = Vector2(408, 230)
	info.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_details.add_child(info)
	var body := data.description if AppSettings.current.developer() else data.description.get_slice("\n", 0)
	if pack.rejected():
		var errors := PackedStringArray()
		for reason in pack.issues:
			if reason.begins_with("ERROR") and reason not in errors:
				errors.append(reason)
		body = "\n".join(errors)
	if AppSettings.current.developer():
		var diagnostics := PackedStringArray()
		for reason in pack.issues:
			if reason not in diagnostics and not body.contains(reason):
				diagnostics.append(reason)
		body += "\n\n" + pack.source.describe() + ("\n" + "\n".join(diagnostics) if not diagnostics.is_empty() else "")
	var label := _line(body, 21, INK, serif)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = info.size.x
	label.size = Vector2(info.size.x, 0)
	info.add_child(label)
	var take := _button(tr("CABINET_OPEN"), STAMP, CREAM)
	take.disabled = pack.rejected()
	take.position = Vector2(x, 660)
	take.pressed.connect(_open)
	_details.add_child(take)


func _jump_reject() -> void:
	_search.clear()
	_set_filter(0)
	for pack in _visible:
		if pack.rejected():
			_select(pack)
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _dossier:
			_close()
		else:
			back_requested.emit()
	elif event.is_action_pressed("ui_accept"):
		if _dossier:
			case_chosen.emit(_selected)
		else:
			_open()
	elif not _dossier and not _visible.is_empty():
		var step := 0
		if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
			step = 1
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
			step = -1
		if not step:
			return
		_select(_visible[clampi(_visible.find(_selected) + step, 0, _visible.size() - 1)])
	else:
		return
	get_viewport().set_input_as_handled()


func _open() -> void:
	if not _selected or _selected.rejected() or _dossier:
		return
	_dossier = _make_dossier(_packs.find(_selected))
	_dossier.scale = Vector2.ONE * 0.88
	_dossier.position = Vector2(96, 10)
	_stage.add_child(_dossier)


func _close() -> void:
	if _dossier:
		_dossier.queue_free()
		_dossier = null


func _make_dossier(index: int) -> Control:
	var data := _packs[index].summary
	var save := SaveGame.load_for(data.id)
	var serif := UiTheme.serif_font()
	var mono := UiTheme.mono_font()
	var root := Control.new()
	root.size = STAGE
	root.pivot_offset = STAGE * 0.5
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.position = -STAGE
	dim.size = STAGE * 3.0
	dim.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_close()
	)
	root.add_child(dim)

	var folder := Panel.new()
	folder.position = Vector2(110, 60)
	folder.size = Vector2(1380, 880)
	var folder_style := _box(MANILA, MANILA_DARK, 6, 2)
	folder_style.shadow_color = Color(0, 0, 0, 0.6)
	folder_style.shadow_size = 30
	folder_style.shadow_offset = Vector2(0, 10)
	folder.add_theme_stylebox_override("panel", folder_style)
	root.add_child(folder)
	var fold := ColorRect.new()
	fold.color = Color(MANILA_DARK, 0.7)
	fold.position = Vector2(folder.size.x * 0.5 - 1, 0)
	fold.size = Vector2(2, folder.size.y)
	fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	folder.add_child(fold)

	var poster := _photo(_poster(data), Vector2(468, 624), 12)
	poster.position = Vector2(110, 96)
	poster.rotation_degrees = -2.0
	folder.add_child(poster)

	var sheet := Panel.new()
	sheet.position = Vector2(730, 34)
	sheet.size = Vector2(610, 812)
	var sheet_style := _box(PAPER, Color(0.80, 0.74, 0.62), 2, 1)
	sheet_style.shadow_color = Color(0, 0, 0, 0.3)
	sheet_style.shadow_size = 8
	sheet_style.shadow_offset = Vector2(3, 4)
	sheet.add_theme_stylebox_override("panel", sheet_style)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	folder.add_child(sheet)
	var col := VBoxContainer.new()
	col.position = Vector2(46, 40)
	col.size = sheet.size - Vector2(92, 76)
	col.add_theme_constant_override("separation", 12)
	sheet.add_child(col)
	col.add_child(_line(ArchivePaper.file_label(data), 16, INK_SOFT, mono))
	var title := _line(data.title, 46, INK, serif)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(INK, 0.35)
	rule.custom_minimum_size = Vector2(0, 2)
	col.add_child(rule)
	var meta := (
		"%s   ·   %s"
		% [tr("CASE_DURATION") % UiTheme.format_time(data.duration), tr("CASE_CHARACTERS") % data.characters.size()]
	)
	if save.best_score > 0.0:
		meta += "   ·   " + tr("CASE_BEST") % int(round(save.best_score * 100.0))
	if save.solved:
		meta += "   ·   " + tr("CASE_GRADE") % save.grade_label()
	col.add_child(_line(meta, 16, INK_SOFT, mono))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var thumb := _box(Color("967c58"), INK_SOFT, 4)
	thumb.content_margin_left = 5
	thumb.content_margin_right = 5
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		scroll.get_v_scroll_bar().add_theme_stylebox_override(state, thumb)
	col.add_child(scroll)
	var desc := _line(data.description.strip_edges(), 20, INK, serif)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.add_theme_constant_override("line_spacing", 8)
	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", 12)
	scroll.add_child(contents)
	contents.add_child(desc)
	contents.add_child(_line(tr("DOSSIER_CAST"), 18, INK_SOFT, serif))
	contents.add_child(_cast(data))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 24)
	col.add_child(buttons)
	var start := _button(tr("DOSSIER_START"), STAMP, CREAM)
	start.pressed.connect(func() -> void: case_chosen.emit(_packs[index]))
	buttons.add_child(start)
	var put_back := _button(tr("DOSSIER_BACK"), Color(INK, 0.0), INK)
	put_back.pressed.connect(_close)
	buttons.add_child(put_back)
	if save.solved:
		var stamp := _stamp()
		stamp.position = Vector2(400, 54)
		sheet.add_child(stamp)
	return root


func _cast(data: CaseData) -> Control:
	var cards := VBoxContainer.new()
	for c in data.identity_roster():
		var card := PanelContainer.new()
		var style := _box(Color("e9e0ce"), Color("c6b699"), 4, 1)
		style.set_content_margin_all(9)
		card.add_theme_stylebox_override("panel", style)
		cards.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var portrait := CaseLibrary.portrait(data.id, c.id)
		if portrait:
			var pic := TextureRect.new()
			pic.texture = portrait
			pic.custom_minimum_size = Vector2(54, 60)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(pic)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		words.add_child(_line(c.display_name, 21, INK, UiTheme.serif_font()))
		var bio := _line(
			c.description if not c.description.is_empty() else tr("NO_BIO"), 17, INK_SOFT, UiTheme.serif_font()
		)
		bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(bio)
	return cards


## 海报；还没有海报的案件用 cover 指定的小照片。
func _poster(data: CaseData) -> Texture2D:
	var tex := CaseLibrary.poster(data.id)
	if tex == null and data.cover != "" and ResourceLoader.exists(PHOTO_DIR % data.cover):
		tex = load(PHOTO_DIR % data.cover)
	return tex


## 带白边和阴影的照片，左上角压一条胶带。
func _photo(texture: Texture2D, photo_size: Vector2, border: float) -> Control:
	var frame := Panel.new()
	frame.size = photo_size + Vector2(border, border) * 2.0
	frame.pivot_offset = frame.size * 0.5
	var style := _box(Color(0.97, 0.95, 0.90), Color(0.97, 0.95, 0.90), 2, 0)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 8
	style.shadow_offset = Vector2(3, 5)
	frame.add_theme_stylebox_override("panel", style)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if texture:
		var pic := TextureRect.new()
		pic.texture = texture
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(border, border)
		pic.size = photo_size
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic)
	else:
		var blank := ColorRect.new()
		blank.color = Color(0.16, 0.14, 0.12)
		blank.position = Vector2(border, border)
		blank.size = photo_size
		blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(blank)
	var tape := ColorRect.new()
	tape.color = Color(0.93, 0.90, 0.78, 0.6)
	tape.size = Vector2(photo_size.x * 0.3, 26)
	tape.position = Vector2(photo_size.x * 0.35, -12)
	tape.rotation_degrees = -3.0
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tape)
	return frame


func _button(text: String, fill: Color, font_color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UiTheme.serif_font())
	b.add_theme_font_size_override("font_size", 24)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, font_color)
	var states := {"normal": fill, "hover": fill.lightened(0.12), "pressed": fill.darkened(0.15)}
	if fill.a == 0.0:
		states = {"normal": fill, "hover": Color(INK, 0.08), "pressed": Color(INK, 0.15)}
	for state: String in states:
		var style := _box(states[state], Color(font_color, 0.6) if fill.a == 0.0 else states[state], 4, 2)
		style.content_margin_left = 30
		style.content_margin_right = 30
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		b.add_theme_stylebox_override(state, style)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _box(fill: Color, border: Color, radius: int, border_width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


func _text(text: String, at: Vector2, width: float, font_size: int, color: Color, font: Font, lines: int = 0) -> Label:
	var l := _line(text, font_size, color, font)
	if lines > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = lines
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.position = at
	l.size = Vector2(width, 0)
	return l


func _line(text: String, font_size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _stamp() -> Control:
	var box := PanelContainer.new()
	var style := _box(Color(STAMP, 0.06), Color(STAMP, 0.85), 4, 3)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_line(tr("CASE_STAMP"), 32, Color(STAMP, 0.9), UiTheme.serif_font()))
	box.rotation_degrees = -12.0
	return box
