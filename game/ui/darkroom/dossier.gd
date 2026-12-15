extends Node
## 调查卷宗的局部皮肤。页签、答案组、名牌、检索和判定仍由 SidePanel 持有。
const TEXT := Color("f1e6cc")
const PALE := Color("b6cac6")
const SIGNAL := Color("ff805d")
const BRASS := Color("e5bc82")
const BLACK := Color("10191d")
const CARD := Color("1a292d")
const EDGE := Color("415455")
const LIT := Color("344746")

var panel: SidePanel
var touch := false
var _progress := Label.new()
var _colors := RegEx.new()


func setup(side: SidePanel, mobile: bool) -> void:
	panel = side
	touch = mobile
	_colors.compile("\\[color=#[0-9a-fA-F]{6}\\]")
	panel.add_theme_stylebox_override("panel", _box(BLACK, EDGE, 18))
	panel.tabs_visible = false
	for i in 3:
		var page := panel.get_tab_control(i)
		_style(page)
		page.add_theme_constant_override("separation", 10)
	_add_guide()
	_ballot()
	panel.answers_submitted.connect(_result)
	panel._notes.child_entered_tree.connect(_style)
	panel.person_selected.connect(sync_cards.unbind(1))
	for card: PersonCard in panel._people_rows.values():
		card._choices.visibility_changed.connect(_highlight.bind(card))
	sync_cards()


func _add_guide() -> void:
	var steps := [
		"轻触「侦听」开始或暂停，拖动波形回听。" if touch else "空格播放或暂停，拖动波形回听。Q / E 前后跳五秒。",
		"点地面移动，双指缩放，放大后单指拖动。" if touch else "点地面移动耳机，穿过门洞听另一间房。暂停时也能走动。",
		"点人影或编号，再选名牌。隔壁只显示你已标记的人。",
		"点上一句、下一句，跳到当前房间能听清的台词。" if touch else "按 [ / ] 跳到能听清的前后句，R 切换倍速。",
		"点「批注」记录此刻，从笔记或波形小旗回听。" if touch else "按 N 写批注，从笔记或波形小旗回听。",
		"打开「问题」勾选答案，核对人物后提交。全部答对才能结案。"
	]
	if panel.case_data and panel._map.floor_count() > 1:
		steps.append("点楼层名预览其他楼层。预览不会移动耳机，点楼梯或目标房间才会走过去。")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	for i in steps.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		body.add_child(row)
		var num := Label.new()
		num.text = "%02d" % (i + 1)
		num.add_theme_font_override("font", UiTheme.mono_font())
		num.add_theme_color_override("font_color", SIGNAL)
		num.add_theme_font_size_override("font_size", 28 if touch else 21)
		row.add_child(num)
		var text := Label.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_color_override("font_color", TEXT)
		text.add_theme_font_size_override("font_size", 27 if touch else 20)
		text.text = steps[i]
		row.add_child(text)
		body.add_child(HSeparator.new())
	panel.add_child(scroll)
	panel.set_tab_title(3, "教学" if panel.case_data.is_tutorial() else "操作")


func sync_cards() -> void:
	for card: PersonCard in panel._people_rows.values():
		_highlight(card)


func _ballot() -> void:
	var questions := panel.get_tab_control(2)
	var title := questions.get_child(0) as Label
	var header := HBoxContainer.new()
	questions.add_child(header)
	questions.move_child(header, 0)
	title.reparent(header)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = "推断记录"
	title.add_theme_font_size_override("font_size", 30 if touch else 25)
	header.add_child(_progress)
	_progress.add_theme_font_override("font", UiTheme.mono_font())
	_progress.add_theme_color_override("font_color", BRASS)
	_progress.add_theme_font_size_override("font_size", 24 if touch else 20)
	var actions := panel._recap_button.get_parent() as HBoxContainer
	var submit := actions.get_child(0) as Button
	submit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	submit.add_theme_stylebox_override("normal", _box(Color("8d3829"), SIGNAL, 10))
	submit.add_theme_color_override("font_color", Color("fff3d7"))
	if panel._question_labels.is_empty():
		_count()
		return
	var column := panel._question_labels.values()[0].get_parent() as VBoxContainer
	column.add_theme_constant_override("separation", 7)
	for id: StringName in panel._question_inputs:
		var group: ButtonGroup = panel._question_inputs[id]
		var prompt: Label = panel._question_labels[id]
		prompt.add_theme_font_size_override("font_size", 28 if touch else 22)
		prompt.add_theme_color_override("font_color", BRASS)
		var choices := GridContainer.new()
		choices.columns = 3 if touch else 1
		choices.add_theme_constant_override("h_separation", 12)
		choices.add_theme_constant_override("v_separation", 5)
		column.add_child(choices)
		column.move_child(choices, prompt.get_index() + 1)
		for pick: Button in group.get_buttons():
			pick.reparent(choices)
			# 像档案分签一样用缺口和铜色脊线标明候选项，仍沿用原来的答题组。
			var slip := _box(Color("19282b"), Color("334344"), 8)
			slip.border_width_left = 4
			slip.border_width_bottom = 2
			slip.content_margin_left = 15
			pick.add_theme_stylebox_override("normal", slip)
			pick.add_theme_color_override("font_color", PALE)
			pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pick.toggled.connect(_count.unbind(1))
	_count()


func _count() -> void:
	var count := 0
	for group: ButtonGroup in panel._question_inputs.values():
		if group.get_pressed_button():
			count += 1
	_progress.text = "%02d / %02d" % [count, panel._question_inputs.size()]


func _result() -> void:
	for label: Label in panel._question_labels.values():
		label.add_theme_color_override("font_color", SIGNAL if label.text.begins_with("×") else Color("96d3b8"))
	_seal(panel._stamp)


func _seal(label: Label) -> void:
	label.add_theme_color_override("font_color", SIGNAL)
	var stamp := _box(Color("241e1c"), SIGNAL, 7)
	stamp.set_border_width_all(2)
	label.add_theme_stylebox_override("normal", stamp)


func _highlight(card: PersonCard) -> void:
	var bg := _box(CARD, SIGNAL if card._choices.visible else EDGE, 12)
	bg.border_width_left = 4 if card._choices.visible else 1
	card.call_deferred("add_theme_stylebox_override", "panel", bg)


func _box(color: Color, edge: Color, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_content_margin_all(padding)
	return box


func _button(b: Button) -> void:
	var px := 26 if touch else 20
	b.custom_minimum_size.y = 78 if touch else 47
	if touch:
		b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, 138.)
	b.add_theme_font_override("font", UiTheme.serif_font())
	b.add_theme_font_size_override("font_size", px)
	var selected := _box(Color("433128"), BRASS, 9)
	selected.border_width_left = 4
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var on: bool = state in ["pressed", "hover_pressed"]
		var style := selected if on else _box(LIT if state == "hover" else CARD, EDGE, 9)
		b.add_theme_stylebox_override(state, style)
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		b.add_theme_color_override(key, BRASS if on else TEXT)
	var focus := _box(Color.TRANSPARENT, BRASS, 0)
	b.add_theme_stylebox_override("focus", focus)
	if b.name == "FilterTools":
		b.text = "筛选"


func _note(n: PanelContainer) -> void:
	var normal := _box(CARD, EDGE, 12)
	var hover := _box(LIT, BRASS, 12)
	n.add_theme_stylebox_override("panel", normal)
	n.mouse_entered.connect(n.add_theme_stylebox_override.bind("panel", hover))
	n.mouse_exited.connect(n.add_theme_stylebox_override.bind("panel", normal))


func style_dialog(dialog: Window) -> void:
	if dialog is AcceptDialog:
		dialog.add_theme_stylebox_override("panel", _box(BLACK, EDGE, 22))
		_button(dialog.get_ok_button())
		if dialog is ConfirmationDialog:
			_button(dialog.get_cancel_button())
	for child in dialog.get_children():
		_style(child)
	if touch and dialog is AcceptDialog:
		dialog.min_size = Vector2i(840, 275)


func _style(n: Node) -> void:
	if n is Button:
		_button(n)
	elif n is InkStamp:
		_seal(n)
	elif n is Label:
		n.add_theme_color_override("font_color", TEXT)
		n.add_theme_font_size_override("font_size", maxi(n.get_theme_font_size("font_size"), 24 if touch else 18))
	elif n is LineEdit:
		n.custom_minimum_size.y = 74 if touch else 46
		n.add_theme_stylebox_override("normal", _box(CARD, EDGE, 10))
		n.add_theme_color_override("font_color", TEXT)
		n.add_theme_color_override("font_placeholder_color", PALE)
		n.add_theme_color_override("caret_color", BRASS)
		n.add_theme_font_size_override("font_size", 26 if touch else 19)
	elif n is RichTextLabel:
		n.text = _colors.sub(n.text, "[color=#e5bc82]", true)
		n.add_theme_color_override("default_color", TEXT)
		for kind in ["normal", "mono", "bold"]:
			n.add_theme_font_size_override(kind + "_font_size", 25 if touch else 18)
	elif n is PanelContainer:
		if n.get_child_count() > 0 and n.get_child(0) is RichTextLabel:
			_note(n)
		else:
			n.add_theme_stylebox_override("panel", _box(CARD, EDGE, 9))
	elif n is ScrollContainer:
		n.scroll_deadzone = 16 if touch else 0
	elif n is HSeparator:
		n.add_theme_stylebox_override("separator", _box(EDGE, EDGE, 0))
	for child in n.get_children():
		_style(child)
