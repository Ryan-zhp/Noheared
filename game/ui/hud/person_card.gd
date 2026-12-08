class_name PersonCard
extends PanelContainer
## 左边始终是待辨认的编号；右边只取玩家选中的身份档案，不提示对错。

signal activated
signal assigned(identity: String)

var _pick := OptionButton.new()
var _portrait := TextureRect.new()
var _bio := Label.new()
var _roster: Array[CharacterData]
var _case_id: StringName


func setup(c: CharacterData, case_id: StringName, roster: Array[CharacterData], current: String) -> void:
	_roster = roster
	_case_id = case_id
	set_highlight(false)
	var row := HBoxContainer.new()
	add_child(row)
	var token := Control.new()
	token.custom_minimum_size = Vector2(54, 54)
	row.add_child(token)
	var dot := ActorDot.new()
	dot.character = c
	dot.position = Vector2(24, 25)
	token.add_child(dot)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(42, 42)
	header.add_child(_portrait)
	header.add_child(_pick)
	_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pick.add_item(tr("UNASSIGNED"))
	for person in roster:
		_pick.add_item(person.display_name)
		if current == person.display_name:
			_pick.select(_pick.item_count - 1)
	_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bio.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	col.add_child(_bio)
	for child: Control in [row, token, col, header, _portrait, _bio]:
		child.mouse_filter = Control.MOUSE_FILTER_PASS
	_pick.pressed.connect(func() -> void: activated.emit())
	_pick.item_selected.connect(_on_selected)
	_show_profile(_pick.selected)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		activated.emit()


func _on_selected(index: int) -> void:
	_show_profile(index)
	activated.emit()
	assigned.emit(_pick.get_item_text(index) if index > 0 else "")


func _show_profile(index: int) -> void:
	var person := _roster[index - 1] if index > 0 else null
	_portrait.texture = CaseLibrary.portrait(_case_id, person.id) if person else null
	_portrait.visible = _portrait.texture != null
	_bio.visible = person != null
	if person:
		_bio.text = person.description if not person.description.strip_edges().is_empty() else tr("NO_BIO")


func set_highlight(active: bool) -> void:
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, UiTheme.ACCENT if active else UiTheme.LINE))
