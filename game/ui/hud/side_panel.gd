class_name SidePanel
extends TabContainer
## 右侧面板：笔记（可回跳）、人物指认、案件问题。

signal annotation_edit_requested(index: int)
signal annotation_delete_requested(index: int)
signal seek_requested(t: float)
signal person_selected(character_id: StringName)
signal identity_changed(character_id: StringName, assigned: String)
signal recap_requested
signal answers_submitted

var case_data: CaseData
var transcript: Transcript
var save: SaveGame

var _map: CaseMap
var _who := OptionButton.new()
var _where := OptionButton.new()
var _search := LineEdit.new()
var _notes: VBoxContainer
var _notes_scroll: ScrollContainer
var _note_times: Array[float] = []
var _people_scroll: ScrollContainer
var _roster_toggle: Button
var _people_rows: Dictionary = {}
var _question_inputs: Dictionary = {}
var _stamp := InkStamp.new()
var _thump := WorkbenchSound.new()
var _question_labels: Dictionary = {}
var _recap_button: Button
var _result: Label
var _names: Callable


func setup(data: CaseData, notes: Transcript, save_game: SaveGame, names: Callable, case_map: CaseMap) -> void:
	_map = case_map
	case_data = data
	transcript = notes
	save = save_game
	_names = names
	add_theme_stylebox_override("panel", ArchivePaper.surface())
	add_theme_font_override("font", UiTheme.serif_font())
	add_theme_font_size_override("font_size", 19)
	for state: String in ["selected", "unselected", "hovered"]:
		var tab := ArchivePaper.surface(ArchivePaper.SHEET if state == "selected" else Color("c4ae8b"), 18)
		tab.border_width_top = 4
		tab.border_color = ArchivePaper.OXBLOOD if state == "selected" else ArchivePaper.RULE
		add_theme_stylebox_override("tab_" + state, tab)
		add_theme_color_override("font_" + state + "_color", ArchivePaper.INK)
	add_child(_build_notes())
	add_child(_build_people())
	add_child(_build_questions())
	set_tab_title(0, tr("TAB_NOTES"))
	set_tab_title(1, tr("TAB_PEOPLE"))
	set_tab_title(2, tr("TAB_QUESTIONS"))
	tab_changed.connect(_turn_page)
	transcript.changed.connect(refresh_notes)
	refresh_notes()


func _turn_page(index: int) -> void:
	var page := get_tab_control(index)
	ArchivePaper.tint_to(page, Color.WHITE, Color(0.87, 0.83, 0.75))


func _build_notes() -> Control:
	var col := VBoxContainer.new()
	var header := HBoxContainer.new()
	col.add_child(header)
	var heading := ArchivePaper.heading(tr("LISTENING_LOG"), 23)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var toggle := Button.new()
	toggle.name = "FilterTools"
	toggle.text = "⌕"
	toggle.tooltip_text = tr("FILTER_TOOLS")
	toggle.toggle_mode = true
	ArchivePaper.button(toggle)
	header.add_child(toggle)
	var tools := VBoxContainer.new()
	tools.hide()
	toggle.toggled.connect(tools.set_visible)
	col.add_child(tools)
	var filters := HBoxContainer.new()
	tools.add_child(filters)
	for option: OptionButton in [_who, _where]:
		ArchivePaper.button(option)
		option.fit_to_longest_item = false
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filters.add_child(option)
		option.item_selected.connect(func(_i: int) -> void: refresh_notes())
	_who.add_item(tr("NOTES_ALL_PEOPLE"))
	for c in case_data.characters:
		_who.add_item(tr("DOT_LABEL") % c.label)
		_who.set_item_metadata(_who.item_count - 1, c.id)
	_where.add_item(tr("NOTES_ALL_ROOMS"))
	for room in _map.get_rooms():
		_where.add_item(room.room_name)
		_where.set_item_metadata(_where.item_count - 1, room.room_name)
	_search.add_theme_stylebox_override("normal", ArchivePaper.surface(ArchivePaper.CARD))
	_search.add_theme_color_override("font_color", ArchivePaper.INK)
	_search.add_theme_color_override("font_placeholder_color", ArchivePaper.MUTED)
	_search.placeholder_text = tr("NOTES_SEARCH")
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_s: String) -> void: refresh_notes())
	_search.text_submitted.connect(func(_s: String) -> void: _search.release_focus())
	tools.add_child(_search)
	col.add_child(_hint(tr("NOTES_HINT")))
	_notes_scroll = ScrollContainer.new()
	_notes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_notes_scroll)
	_notes = VBoxContainer.new()
	_notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes.add_theme_constant_override("separation", 2)
	_notes_scroll.add_child(_notes)
	return col


func refresh_notes() -> void:
	if _notes == null:
		return
	var bar := _notes_scroll.get_v_scroll_bar()
	var scroll_to_end := bar.value >= bar.max_value - _notes_scroll.size.y - 4
	for child in _notes.get_children():
		_notes.remove_child(child)
		child.queue_free()
	_note_times.clear()
	var entries := transcript.entries(case_data, save.annotations)
	if entries.is_empty():
		_notes.add_child(_hint(tr("NOTES_EMPTY")))
		return
	for e in entries:
		if not _matches_filters(e):
			continue
		var stamp := (
			"[code][color=#%s]%s[/color][/code]  " % [ArchivePaper.OXBLOOD.to_html(false), UiTheme.format_time(e.time)]
		)
		var accent := UiTheme.ACCENT
		var body: String
		if e.kind == "line":
			var line := case_data.voice_lines[e.index]
			var c := case_data.get_character(line.speaker)
			accent = c.color if c else UiTheme.TEXT
			body = (
				"[color=#%s][b]%s[/b][/color]\n%s"
				% [ArchivePaper.INK.to_html(false), _names.call(line.speaker), line.text.replace("[", "[lb]")]
			)
		elif e.kind == "note":
			body = "[b]%s[/b]  %s" % [tr("ANNOTATION"), str(save.annotations[e.index].text).replace("[", "[lb]")]
		else:
			var ev := case_data.sfx_events[e.index]
			body = "[color=#%s]%s%s[/color]" % [ArchivePaper.OXBLOOD.to_html(false), tr("SFX_PREFIX"), ev.label]
		var entry := _note_entry(stamp + body, accent, e.time)
		if e.kind == "note":
			var col := VBoxContainer.new()
			col.add_child(entry)
			var actions := HBoxContainer.new()
			actions.alignment = BoxContainer.ALIGNMENT_END
			col.add_child(actions)
			for key: String in ["ANNOTATION_EDIT", "ANNOTATION_DELETE"]:
				var button := Button.new()
				ArchivePaper.button(button)
				button.text = tr(key)
				var handler := annotation_edit_requested if key == "ANNOTATION_EDIT" else annotation_delete_requested
				button.pressed.connect(handler.emit.bind(e.index))
				actions.add_child(button)
			_notes.add_child(col)
		else:
			_notes.add_child(entry)
		_note_times.append(e.time)
	if _note_times.is_empty():
		_notes.add_child(_hint(tr("NOTES_NO_MATCH")))
	if scroll_to_end:
		bar.set_deferred("value", bar.max_value)


func _matches_filters(entry: Dictionary) -> bool:
	var who: StringName
	var room: Room
	var text: String
	if entry.kind == "line":
		var line := case_data.voice_lines[entry.index]
		who = line.speaker
		text = line.text
	elif entry.kind == "note":
		text = save.annotations[entry.index].text
	else:
		var ev := case_data.sfx_events[entry.index]
		who = ev.attach_to
		text = ev.label
		if who == &"":
			room = _map.room_at(ev.position)
	if who != &"":
		room = Transcript.room_at(_map, case_data.get_character(who), entry.time)
		text += " " + str(_names.call(who))
	if _who.selected > 0 and who != _who.get_selected_metadata():
		return false
	if _where.selected > 0 and (not room or room.room_name != _where.get_selected_metadata()):
		return false
	if room:
		text += " " + room.room_name
	var query := _search.text.strip_edges()
	return query.is_empty() or text.containsn(query)


func _note_entry(bbcode: String, accent: Color, t: float) -> Control:
	var panel := PanelContainer.new()
	var normal := ArchivePaper.surface(ArchivePaper.CARD, 11)
	normal.border_color = Color(accent, 0.8)
	normal.border_width_left = 3
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("fff7df")
	panel.add_theme_stylebox_override("panel", normal)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.tooltip_text = tr("NOTES_HINT")
	panel.mouse_entered.connect(func() -> void: panel.add_theme_stylebox_override("panel", hover))
	panel.mouse_exited.connect(func() -> void: panel.add_theme_stylebox_override("panel", normal))
	panel.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				seek_requested.emit(t)
	)
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("default_color", ArchivePaper.INK)
	label.add_theme_font_override("normal_font", UiTheme.mono_font())
	label.add_theme_font_override("bold_font", UiTheme.serif_font())
	label.add_theme_font_size_override("mono_font_size", 16)
	label.add_theme_font_size_override("normal_font_size", 17)
	label.add_theme_font_size_override("bold_font_size", 17)
	label.add_theme_font_override("mono_font", UiTheme.mono_font())
	label.text = bbcode
	panel.add_child(label)
	return panel


func _build_people() -> Control:
	var col := VBoxContainer.new()
	var header := HBoxContainer.new()
	col.add_child(header)
	var hint := _hint(tr("PEOPLE_HINT"))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hint)
	_roster_toggle = Button.new()
	_roster_toggle.text = tr("ROSTER")
	ArchivePaper.button(_roster_toggle)
	_roster_toggle.toggle_mode = true
	header.add_child(_roster_toggle)
	_people_scroll = ScrollContainer.new()
	_people_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_people_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_people_scroll)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_people_scroll.add_child(cards)
	var records := VBoxContainer.new()
	records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_people_scroll.add_child(records)
	records.hide()
	_roster_toggle.toggled.connect(
		func(on: bool) -> void:
			cards.visible = not on
			records.visible = on
			_people_scroll.scroll_vertical = 0
			hint.text = tr("ROSTER_HINT") if on else tr("PEOPLE_HINT")
			_roster_toggle.text = tr("BACK_TO_CARDS") if on else tr("ROSTER")
	)
	var roster := case_data.identity_roster()
	for person in roster:
		records.add_child(PersonCard.record(case_data.id, person))
	for c in case_data.characters:
		var card := PersonCard.new()
		card.setup(c, case_data.id, roster, save.identities.get(String(c.id), ""))
		card.activated.connect(func() -> void: person_selected.emit(c.id))
		card.assigned.connect(func(identity: String) -> void: identity_changed.emit(c.id, identity))
		cards.add_child(card)
		_people_rows[c.id] = card
	return col


func highlight_person(character_id: StringName) -> void:
	current_tab = 1
	_roster_toggle.button_pressed = false
	for id: StringName in _people_rows:
		var card: PersonCard = _people_rows[id]
		card.set_highlight(id == character_id)
	# Flipping the tab and unfolding the names both invalidate container geometry.
	await get_tree().process_frame
	if is_inside_tree() and current_tab == 1:
		var card: PersonCard = _people_rows[character_id]
		if card._choices.visible:
			_people_scroll.ensure_control_visible(card)


func _build_questions() -> Control:
	var page := VBoxContainer.new()
	page.add_child(ArchivePaper.heading(tr("CASE_BALLOT"), 23))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	for i in case_data.questions.size():
		var q := case_data.questions[i]
		col.add_child(HSeparator.new())
		var prompt := ArchivePaper.heading("%02d   %s" % [i + 1, q.prompt], 18)
		prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(prompt)
		_question_labels[q.id] = prompt
		var group := ButtonGroup.new()
		group.allow_unpress = true
		_question_inputs[q.id] = group
		var saved := String(save.answers.get(String(q.id), ""))
		for answer in case_data.options_for(q):
			var pick := Button.new()
			pick.toggle_mode = true
			pick.button_group = group
			pick.set_meta("answer", answer)
			pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
			pick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ArchivePaper.button(pick)
			pick.toggled.connect(func(on: bool) -> void: pick.text = ("☑  " if on else "□  ") + answer)
			pick.text = "□  " + answer
			pick.button_pressed = saved == answer
			col.add_child(pick)
	page.add_child(_stamp)
	_stamp.hide()
	if save.solved:
		_stamp.imprint(tr("STAMP_CLOSED") + "   /   " + tr("CASE_GRADE") % save.grade_label(), false)
	_thump.prepare(true)
	page.add_child(_thump)
	_result = Label.new()
	_result.add_theme_color_override("font_color", ArchivePaper.INK)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.hide()
	page.add_child(_result)
	var actions := HBoxContainer.new()
	page.add_child(actions)
	var submit := Button.new()
	submit.text = tr("SUBMIT")
	ArchivePaper.button(submit)
	submit.pressed.connect(_on_submit)
	actions.add_child(submit)
	_recap_button = Button.new()
	_recap_button.text = tr("RECAP")
	ArchivePaper.button(_recap_button)
	_recap_button.visible = save.solved
	_recap_button.pressed.connect(func() -> void: recap_requested.emit())
	actions.add_child(_recap_button)
	return page


func _on_submit() -> void:
	for id: StringName in _question_inputs:
		var group: ButtonGroup = _question_inputs[id]
		var selected := group.get_pressed_button()
		save.answers[String(id)] = selected.get_meta("answer") if selected else ""
	answers_submitted.emit()


func show_result(r: Scoring.Result) -> void:
	_recap_button.visible = save.solved
	_thump.strike()
	_stamp.imprint(
		tr("STAMP_CLOSED") + "   /   " + tr("CASE_GRADE") % save.grade_label() if r.solved() else tr("STAMP_OPEN"), true
	)
	_result.show()
	_result.text = tr("RESULT") % [r.questions_correct, r.questions_total, r.identities_correct, r.identities_total]
	_result.text += "\n" + tr("ATTEMPTS") % save.submissions
	for id: StringName in _question_labels:
		var prompt: Label = _question_labels[id]
		var base := prompt.text.trim_prefix("×  ").trim_prefix("✓  ")
		prompt.text = ("×  " if r.wrong_questions.has(id) else "✓  ") + base
		prompt.add_theme_color_override(
			"font_color", ArchivePaper.OXBLOOD if r.wrong_questions.has(id) else Color("365334")
		)


func _hint(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", ArchivePaper.MUTED)
	l.add_theme_font_size_override("font_size", 16)
	return l
