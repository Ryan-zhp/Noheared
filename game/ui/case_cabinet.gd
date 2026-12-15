class_name CaseCabinet
extends Control
## 档案室：一面三层的片盒架，一层一个系列，系列多于三个时整层翻页；
## 选中的片盒打开放在右侧书桌上，旁边压一张卷宗卡。取出档案后进入卷宗页。

signal case_chosen(pack: CasePack)
signal back_requested

const DESK := preload("res://art/title/desk.jpg")
const ROOM := preload("res://art/archive/room.jpg")
const OPEN_CAN := preload("res://art/archive/open_can.png")
const PLATE := preload("res://art/archive/plate.png")
const TAG := preload("res://art/archive/tag_small.png")
const TAPE := preload("res://art/archive/tape.png")
const CARD := preload("res://art/archive/card.png")
const PHOTO_DIR := "res://art/title/photo_%s.png"
const STAGE := Vector2(1600, 900)
## 以下坐标量自 room.jpg（舞台 1600×900）：三层隔板上沿、架子内侧左右边。
const BAY_FLOORS: Array[float] = [359.0, 594.0, 821.0]
const BAY_HEIGHT := 206.0
const SHELF_LEFT := 66.0
const SHELF_RIGHT := 1004.0
const SPINE_GAP := 0.0
const DESK_CAN := Rect2(1036, 270, 390, 233)
const CARD_RECT := Rect2(1044, 492, 532, 392)
const MANILA := Color("cbb683")
const MANILA_DARK := Color("917b57")
const PAPER := ArchivePaper.SHEET
const INK := ArchivePaper.INK
const INK_SOFT := ArchivePaper.MUTED
const STAMP := ArchivePaper.OXBLOOD
const CREAM := ArchivePaper.CARD
const ENGRAVING := Color("1c1209")
static var _last_path := ""
var resume_latest := false
var _stage := Control.new()
var _packs: Array[CasePack]
var _saves := {}
var _search := LineEdit.new()
var _filter := 0
var _sort := 0
var _chips: Array[Button] = []
## 当前筛选下的全部片盒（按层、层内顺序），与是否翻到那一层无关。
var _visible: Array[CasePack] = []
## 每层：{"key", "title", "packs"}
var _layers: Array[Dictionary] = []
var _first := 0
var _offsets := {}
var _bays: Array[Control] = []
var _plates: Array[NinePatchRect] = []
var _arrows: Array[Array] = []
var _spines := {}
var _selected: CasePack
var _desk := Control.new()
var _empty: Label
var _page_up: Button
var _page_down: Button
var _dossier: Control
var _reject_button: Button
var _folder_button: Button
var _progress: CaseScanProgress


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = DESK
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.22, 0.19, 0.16)
	add_child(bg)
	add_child(_stage)
	_stage.size = STAGE
	var room := TextureRect.new()
	room.texture = ROOM
	room.size = STAGE
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(room)
	_build_top()
	_build_shelf()
	_desk.size = STAGE
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_desk)
	_scan(not CaseLibrary.ready_for_shelf())
	resized.connect(_fit)
	_fit()


func _build_top() -> void:
	var top := HBoxContainer.new()
	top.position = Vector2(40, 22)
	top.add_theme_constant_override("separation", 10)
	_stage.add_child(top)
	var title := _line(tr("CABINET_TITLE"), 34, CREAM, UiTheme.serif_font())
	title.custom_minimum_size.x = 150
	top.add_child(title)
	for key: String in ["REEL_ALL", "REEL_OPEN", "REEL_SOLVED"]:
		var chip := _chip(tr(key), _set_filter.bind(_chips.size()))
		_chips.append(chip)
		top.add_child(chip)
	var order := OptionButton.new()
	for key: String in ["REEL_NUMBER", "REEL_DURATION", "REEL_CAST"]:
		order.add_item(tr(key))
	_tag_button(order)
	order.item_selected.connect(
		func(i: int) -> void:
			_sort = i
			_rebuild()
	)
	top.add_child(order)
	_search.placeholder_text = tr("REEL_SEARCH")
	_search.custom_minimum_size = Vector2(300, 44)
	_search.clear_button_enabled = true
	_search.add_theme_font_override("font", UiTheme.serif_font())
	_search.add_theme_font_size_override("font_size", 18)
	_search.add_theme_color_override("font_color", INK)
	_search.add_theme_color_override("font_placeholder_color", Color(INK_SOFT, 0.8))
	_search.add_theme_color_override("caret_color", INK)
	var field := _box(Color("d6c39d"), Color("8a7354"), 3, 1)
	field.content_margin_left = 12
	field.content_margin_right = 8
	_search.add_theme_stylebox_override("normal", field)
	_search.add_theme_stylebox_override("focus", _box(Color("e2d0aa"), STAMP, 3, 1))
	_search.text_changed.connect(func(_s: String) -> void: _rebuild())
	top.add_child(_search)
	_folder_button = _chip("", _manage_directory)
	top.add_child(_folder_button)
	if OS.has_feature("android"):
		_search.custom_minimum_size.x = 220
		top.add_child(_chip(tr("REEL_IMPORT_ZIP"), _pick_zip))
	if AppSettings.current.developer():
		top.add_child(_chip(tr("REEL_SCAN"), _scan.bind(true)))
	_reject_button = _chip("", _jump_reject)
	top.add_child(_reject_button)
	var back := _chip(tr("BACK_MENU"), back_requested.emit)
	top.add_child(back)
	top.minimum_size_changed.connect(
		func() -> void: top.scale = Vector2.ONE * minf(1., 1520. / maxf(1., top.get_combined_minimum_size().x))
	)


func _build_shelf() -> void:
	for i in BAY_FLOORS.size():
		var bay := Control.new()
		bay.position = Vector2(SHELF_LEFT, BAY_FLOORS[i] - BAY_HEIGHT)
		bay.size = Vector2(SHELF_RIGHT - SHELF_LEFT, BAY_HEIGHT)
		bay.clip_contents = true
		bay.gui_input.connect(_bay_input.bind(i))
		_stage.add_child(bay)
		_bays.append(bay)
		var arrows: Array[Button] = []
		for step: int in [-1, 1]:
			var arrow := _round_button("‹" if step < 0 else "›", _slide.bind(i, step))
			arrow.position = Vector2(
				SHELF_LEFT + 4 if step < 0 else SHELF_RIGHT - 38, BAY_FLOORS[i] - BAY_HEIGHT * 0.55
			)
			_stage.add_child(arrow)
			arrows.append(arrow)
		_arrows.append(arrows)
		var plate := NinePatchRect.new()
		plate.texture = PLATE
		plate.patch_margin_left = 32
		plate.patch_margin_right = 32
		plate.size = Vector2(380, 48)
		plate.position = Vector2((SHELF_LEFT + SHELF_RIGHT - plate.size.x) * 0.5, BAY_FLOORS[i] - 4)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var words := _line("", 19, ENGRAVING, UiTheme.serif_font())
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		words.position = Vector2(34, 1)
		words.size = plate.size - Vector2(68, 0)
		words.clip_text = true
		words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		plate.add_child(words)
		_stage.add_child(plate)
		_plates.append(plate)
	_page_up = _round_button("▲", _page.bind(-1))
	_page_up.position = Vector2(SHELF_RIGHT + 2, 150)
	_stage.add_child(_page_up)
	_page_down = _round_button("▼", _page.bind(1))
	_page_down.position = Vector2(SHELF_RIGHT + 2, 780)
	_stage.add_child(_page_down)
	_empty = _line(tr("REEL_EMPTY"), 24, CREAM, UiTheme.serif_font())
	_empty.position = Vector2(SHELF_LEFT, BAY_FLOORS[1] - 120)
	_empty.size = Vector2(SHELF_RIGHT - SHELF_LEFT, 40)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(_empty)


func _tag_style(tint: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = TAG
	style.texture_margin_left = 30
	style.texture_margin_right = 10
	style.texture_margin_top = 12
	style.texture_margin_bottom = 12
	style.content_margin_left = 30
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	style.modulate_color = tint
	return style


func _tag_button(b: Button, active := false) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 46
	b.add_theme_font_override("font", UiTheme.serif_font())
	b.add_theme_font_size_override("font_size", 19)
	var rest := Color.WHITE if active else Color(0.66, 0.60, 0.53)
	b.add_theme_stylebox_override("normal", _tag_style(rest))
	b.add_theme_stylebox_override("hover", _tag_style(Color.WHITE if active else Color(0.86, 0.80, 0.72)))
	b.add_theme_stylebox_override("pressed", _tag_style(Color.WHITE))
	b.add_theme_stylebox_override("disabled", _tag_style(Color(0.45, 0.42, 0.38)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, STAMP if active else INK)


func _chip(label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	_tag_button(b)
	b.pressed.connect(action)
	return b


func _round_button(label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(32, 32)
	b.size = b.custom_minimum_size
	b.add_theme_font_size_override("font_size", 16)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var fill := Color("2a221b") if state != "hover" else Color("4a3a2a")
		b.add_theme_stylebox_override(state, _box(Color(fill, 0.92), Color("a4875a"), 16, 1))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, Color("e2c58e"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(action)
	return b


func _fit() -> void:
	var s := minf(size.x / STAGE.x, size.y / STAGE.y)
	_stage.scale = Vector2(s, s)
	_stage.position = (size - STAGE * s) * 0.5


func _scan(refresh: bool, selected: Variant = null) -> void:
	if _progress:
		return
	if refresh:
		_progress = CaseScanProgress.new()
		add_child(_progress)
		await _progress.start()
		if selected != null:
			if selected and not CaseLibrary.readable(selected):
				_finish_progress()
				_directory_status(true)
				return
			_use_directory(selected)
		_packs = await _progress.scan()
		CaseLibrary.publish(_packs)
		if OS.has_feature("android"):
			ShelfCache.save(_packs, AppSettings.current.case_directory())
	else:
		_packs = CaseLibrary.list_packs()
	var folder := AppSettings.current.case_directory()
	_folder_button.text = tr("REEL_CHOOSE_DIR") if not folder else tr("REEL_DIRECTORY")
	_folder_button.tooltip_text = CaseLibrary.folder_label(folder)
	_tag_button(_folder_button, not folder.is_empty())
	_saves.clear()
	for pack in _packs:
		if not pack.rejected() and FileAccess.file_exists(SaveGame.path_for(pack.summary.id)):
			_saves[pack] = SaveGame.load_for(pack.summary.id)
	var count := _packs.filter(func(p: CasePack) -> bool: return p.rejected()).size()
	_reject_button.visible = count > 0
	_reject_button.text = tr("REEL_RETURNS") % count
	_rebuild()
	if refresh:
		_finish_progress()
		if selected:
			_directory_status()
	if resume_latest:
		resume_latest = false
		var ids := PackedStringArray()
		for pack in _saves:
			ids.append(pack.summary.id)
		var latest := SaveGame.latest_case_id(ids)
		if latest:
			case_chosen.emit.call_deferred(CaseLibrary.by_id(latest))


func _finish_progress() -> void:
	_progress.hide()
	_progress.queue_free()
	_progress = null


func _set_filter(i: int) -> void:
	_filter = i
	_rebuild()


func _clear(parent: Node) -> void:
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()


func _rebuild() -> void:
	for i in _chips.size():
		_tag_button(_chips[i], i == _filter)
	var rows := ReelIndex.layers(_packs, _saves, _filter, _sort, _search.text)
	_layers.clear()
	_visible.clear()
	for key: String in rows:
		var row: Array = rows[key]
		_layers.append({"key": key, "title": _layer_title(key), "packs": row})
		for pack: CasePack in row:
			_visible.append(pack)
	_first = clampi(_first, 0, maxi(0, _layers.size() - _bays.size()))
	var restore: CasePack
	for pack in _visible:
		if pack.source.root == _last_path:
			restore = pack
	_empty.visible = _visible.is_empty()
	_show_layers()
	_select(restore if restore else (_visible[0] if _visible else null))


func _layer_title(key: String) -> String:
	var names := {
		ReelIndex.COLLECTION: tr("REEL_COLLECTION"),
		ReelIndex.UNFILED: tr("REEL_UNFILED"),
		ReelIndex.REJECTED: tr("REEL_REJECT")
	}
	return str(names.get(key, key.substr(1)))


## 铭牌：系列名 · 作者 · 已结 x / 共 y；退件层只写份数。
func _plate_text(layer: Dictionary) -> String:
	var row: Array = layer.packs
	var parts := PackedStringArray([layer.title])
	if layer.key == ReelIndex.REJECTED:
		parts.append(tr("REEL_REJECT_COUNT") % row.size())
		return "  ·  ".join(parts)
	var authors := PackedStringArray()
	var solved := 0
	for pack: CasePack in row:
		var author := str(pack.json.get("author", "")).strip_edges()
		if author and not pack.source.builtin() and author not in authors and author != layer.title:
			authors.append(author)
		if _saves.has(pack) and _saves[pack].solved:
			solved += 1
	if not authors.is_empty():
		parts.append(" / ".join(authors))
	parts.append(tr("REEL_COUNT") % [solved, row.size()])
	return "  ·  ".join(parts)


func _show_layers() -> void:
	_spines.clear()
	for i in _bays.size():
		var bay := _bays[i]
		_clear(bay)
		var index := _first + i
		var has_layer := index < _layers.size()
		_plates[i].visible = has_layer
		for arrow: Button in _arrows[i]:
			arrow.visible = false
		if not has_layer:
			continue
		var layer := _layers[index]
		(_plates[i].get_child(0) as Label).text = _plate_text(layer)
		for pack: CasePack in layer.packs:
			var spine := ReelSpine.new()
			spine.pack = pack
			spine.save = _saves.get(pack)
			spine.fresh = not _saves.has(pack)
			spine.developer = AppSettings.current.developer()
			spine.selected = pack == _selected
			spine.pressed.connect(_select.bind(pack))
			bay.add_child(spine)
			_spines[pack] = spine
		_place(i)
	_page_up.visible = _layers.size() > _bays.size()
	_page_down.visible = _page_up.visible
	_page_up.disabled = _first == 0
	_page_down.disabled = _first + _bays.size() >= _layers.size()


func _overflow(bay_index: int) -> float:
	var count := _bays[bay_index].get_child_count()
	return maxf(0.0, count * (ReelSpine.SIZE.x + SPINE_GAP) + 12.0 - _bays[bay_index].size.x)


## 按横向偏移摆好一层片盒；滑出架子的片盒隐藏，不画也不读海报。
func _place(bay_index: int) -> void:
	var bay := _bays[bay_index]
	var key: String = _layers[_first + bay_index].key
	var limit := _overflow(bay_index)
	var offset := clampf(_offsets.get(key, 0.0), 0.0, limit)
	_offsets[key] = offset
	var x := 6.0 - offset
	for spine: ReelSpine in bay.get_children():
		spine.position = Vector2(x, BAY_HEIGHT - ReelSpine.SIZE.y)
		spine.visible = x + ReelSpine.SIZE.x > 0 and x < bay.size.x
		x += ReelSpine.SIZE.x + SPINE_GAP
	_arrows[bay_index][0].visible = offset > 0.5
	_arrows[bay_index][1].visible = offset < limit - 0.5


func _slide(bay_index: int, step: int) -> void:
	if _first + bay_index >= _layers.size():
		return
	var key: String = _layers[_first + bay_index].key
	_offsets[key] = _offsets.get(key, 0.0) + step * (ReelSpine.SIZE.x + SPINE_GAP) * 4
	_place(bay_index)


func _page(step: int) -> void:
	var first := clampi(_first + step, 0, maxi(0, _layers.size() - _bays.size()))
	if first == _first:
		return
	_first = first
	_show_layers()


func _bay_input(event: InputEvent, bay_index: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var button := (event as InputEventMouseButton).button_index
	var sideways := (event as InputEventMouseButton).shift_pressed
	if (
		button in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
		or (sideways and button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN])
	):
		_slide(bay_index, -1 if button in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_UP] else 1)
	elif button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_page(-1 if button == MOUSE_BUTTON_WHEEL_UP else 1)
	else:
		return
	accept_event()


func _layer_of(pack: CasePack) -> int:
	for i in _layers.size():
		if pack in _layers[i].packs:
			return i
	return -1


func _select(pack: CasePack) -> void:
	_selected = pack
	_clear(_desk)
	if not pack:
		for spine: ReelSpine in _spines.values():
			spine.selected = false
		return
	_last_path = pack.source.root
	var layer := _layer_of(pack)
	if layer < _first or layer >= _first + _bays.size():
		_first = clampi(layer - (_bays.size() - 1 if layer > _first else 0), 0, maxi(0, _layers.size() - _bays.size()))
		_show_layers()
	var bay_index := layer - _first
	var key: String = _layers[layer].key
	var column: int = _layers[layer].packs.find(pack)
	var left := column * (ReelSpine.SIZE.x + SPINE_GAP)
	var width := _bays[bay_index].size.x - 12.0
	var offset: float = _offsets.get(key, 0.0)
	if left < offset:
		_offsets[key] = left
	elif left + ReelSpine.SIZE.x > offset + width:
		_offsets[key] = left + ReelSpine.SIZE.x - width
	_place(bay_index)
	for p: CasePack in _spines:
		_spines[p].selected = p == pack
		_spines[p].queue_redraw()
	_build_desk(pack)


## 书桌：打开的片盒（盒里立着海报），旁边压一张卷宗卡。
func _build_desk(pack: CasePack) -> void:
	var data := pack.summary
	var serif := UiTheme.serif_font()
	var mono := UiTheme.mono_font()
	var can := TextureRect.new()
	can.texture = OPEN_CAN
	can.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	can.position = DESK_CAN.position
	can.size = DESK_CAN.size
	can.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.add_child(can)
	if pack.rejected():
		var tape := TextureRect.new()
		tape.texture = TAPE
		tape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tape.size = Vector2(300, 74)
		tape.pivot_offset = tape.size * 0.5
		tape.position = DESK_CAN.position + DESK_CAN.size * 0.5 - tape.size * 0.5
		tape.rotation_degrees = -14
		tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_desk.add_child(tape)
	else:
		var poster := _photo(_poster(data), Vector2(112, 150), 5)
		poster.position = DESK_CAN.position + Vector2(52, -52)
		poster.rotation_degrees = -6
		_desk.add_child(poster)

	var card := NinePatchRect.new()
	card.texture = CARD
	for side: String in ["patch_margin_left", "patch_margin_right", "patch_margin_top", "patch_margin_bottom"]:
		card.set(side, 46)
	card.position = CARD_RECT.position
	card.size = CARD_RECT.size
	card.pivot_offset = card.size * 0.5
	card.rotation_degrees = -1.2
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.add_child(card)
	var x := 40.0
	var inner := card.size.x - 2 * x
	card.add_child(_text(ArchivePaper.file_label(data), Vector2(x, 30), inner, 16, INK_SOFT, mono, 1))
	card.add_child(_text(data.title, Vector2(x, 54), inner - 90, 30, INK, serif, 2))
	var y := 136.0
	if pack.rejected():
		card.add_child(_text(tr("REEL_REJECT"), Vector2(x, y), inner, 21, STAMP, serif, 1))
	else:
		var status := tr("REEL_OPEN")
		if _saves.has(pack) and _saves[pack].solved:
			status = tr("CASE_SOLVED") + " · " + _saves[pack].grade_label()
			var stamp := _stamp()
			stamp.scale = Vector2.ONE * 0.62
			stamp.position = Vector2(card.size.x - 150, 44)
			card.add_child(stamp)
		var meta := (
			"%s   ·   %s"
			% [tr("CASE_DURATION") % UiTheme.format_time(data.duration), tr("CASE_CHARACTERS") % data.characters.size()]
		)
		card.add_child(_text(status, Vector2(x, y), inner, 20, STAMP, serif, 1))
		card.add_child(_text(meta, Vector2(x, y + 30), inner, 17, INK, mono, 1))
	y += 60.0
	if not pack.source.builtin():
		var guest := PackedStringArray([tr("REEL_EXTERNAL")])
		for field: String in ["author", "version"]:
			var value := str(pack.json.get(field, "")).strip_edges()
			if value:
				guest.append(value)
		card.add_child(_text("   ·   ".join(guest), Vector2(x, y), inner, 17, STAMP, serif, 1))
		y += 28.0
	var info := ScrollContainer.new()
	info.position = Vector2(x, y + 4)
	info.size = Vector2(inner, card.size.y - y - 82)
	info.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(info)
	var label := _line(_card_body(pack), 18, INK, serif)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = inner - 14
	label.add_theme_constant_override("line_spacing", 4)
	info.add_child(label)
	if not pack.rejected():
		var take := _button(tr("CABINET_OPEN"), STAMP, CREAM)
		take.position = Vector2(x, card.size.y - 70)
		take.pressed.connect(_open)
		card.add_child(take)


## 卷宗卡正文：简介首段；退件写去重后的 ERROR；开发者模式再加包路径和全部校验信息。
func _card_body(pack: CasePack) -> String:
	var lines := PackedStringArray()
	if pack.rejected():
		for reason in pack.issues:
			if reason.begins_with("ERROR") and reason not in lines:
				lines.append(reason)
	else:
		var description := pack.summary.description.strip_edges()
		lines.append(description if AppSettings.current.developer() else description.get_slice("\n", 0))
	if AppSettings.current.developer():
		lines.append("")
		lines.append(pack.source.describe())
		for reason in pack.issues:
			if reason not in lines:
				lines.append(reason)
	return "\n".join(lines)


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
		if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left"):
			var step := 1 if event.is_action_pressed("ui_right") else -1
			_select(_visible[clampi(_visible.find(_selected) + step, 0, _visible.size() - 1)])
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
			var layer := clampi(
				_layer_of(_selected) + (1 if event.is_action_pressed("ui_down") else -1), 0, _layers.size() - 1
			)
			_select(_layers[layer].packs[0])
		else:
			return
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


func _pick_zip() -> void:
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.use_native_dialog = true
	picker.filters = PackedStringArray(["*.zip ; ZIP ; application/zip,application/x-zip-compressed"])
	add_child(picker)
	picker.canceled.connect(picker.queue_free)
	picker.file_selected.connect(
		func(path: String) -> void:
			picker.queue_free()
			var error := CaseZipImport.install(path)
			if error.is_empty():
				await _scan(true)
			var notice := AcceptDialog.new()
			notice.dialog_text = tr("REEL_IMPORTED") if error.is_empty() else error
			add_child(notice)
			notice.confirmed.connect(notice.queue_free)
			notice.canceled.connect(notice.queue_free)
			notice.popup_centered()
	)
	picker.popup_centered_ratio()


func _manage_directory() -> void:
	if AppSettings.current.case_directory():
		_directory_status()
	else:
		_pick_directory()


func _pick_directory() -> void:
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	picker.use_native_dialog = true
	picker.title = tr("REEL_CHOOSE_DIR")
	var previous := AppSettings.current.case_directory()
	if previous and not OS.has_feature("android") and CaseLibrary.readable(previous):
		picker.current_dir = previous
	add_child(picker)
	picker.canceled.connect(picker.queue_free)
	picker.dir_selected.connect(picker.queue_free.unbind(1))
	picker.dir_selected.connect(_set_directory)
	picker.popup_centered_ratio()


func _set_directory(path: String) -> void:
	await _scan(true, path)


func _use_directory(path: String) -> void:
	var old := AppSettings.current.case_directory()
	AndroidCaseTree.permission(path, true)
	if path != old:
		AppSettings.current.put("case_directory", path)
		AndroidCaseTree.permission(old, false)
	_search.clear()
	_filter = 0


func _directory_status(failed := false) -> void:
	var path := AppSettings.current.case_directory()
	var dialog := AcceptDialog.new()
	var body := DialogChrome.setup(dialog, tr("REEL_DIRECTORY"))
	var status := Label.new()
	status.custom_minimum_size.x = 510
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var good := 0
	var bad := 0
	for pack in _packs:
		var location := pack.source.describe()
		if path and (location == path or location.get_base_dir() == path):
			if pack.rejected():
				bad += 1
			else:
				good += 1
	var message := tr("REEL_DIR_SUMMARY") % [good, bad] if good + bad else tr("REEL_DIR_EMPTY")
	if failed or not CaseLibrary.readable(path):
		message = tr("REEL_DIR_MISSING")
	status.text = message + "\n" + CaseLibrary.folder_label(path) + "\n\n" + tr("REEL_DIR_HINT")
	body.add_child(status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	body.add_child(actions)
	var change := _chip(tr("REEL_CHANGE_DIR"), _pick_directory.call_deferred)
	change.pressed.connect(dialog.hide)
	actions.add_child(change)
	if path:
		var scan := _chip(tr("REEL_SCAN"), _set_directory.call_deferred.bind(path))
		scan.pressed.connect(dialog.hide)
		actions.add_child(scan)
		var remove := _chip(tr("REEL_REMOVE_DIR"), _set_directory.call_deferred.bind(""))
		remove.pressed.connect(dialog.hide)
		actions.add_child(remove)
	add_child(dialog)
	dialog.visibility_changed.connect(
		func() -> void:
			if not dialog.visible:
				dialog.queue_free()
	)
	dialog.popup_centered()
