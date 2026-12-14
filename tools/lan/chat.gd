extends CanvasLayer
## 房间内的临时聊天。用纯文本写入富文本控件，昵称和颜色由队伍名册决定。

const UI := preload("res://tools/harbor_ui.gd")
const LIMIT := 80
const MAX_HISTORY := 60
const PREVIEW_MS := 7500

var editing := false
var history: Array[Dictionary] = []
var _editor: Panel
var _field: LineEdit
var _feed: RichTextLabel
var _open: Button
var _preview: Array[Label] = []
var _hint: Label
var _send_after := 0


func _ready() -> void:
	layer = 12
	var group := Control.new()
	group.size = Vector2(640, 360)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(group)
	DisplayConfig.adapt(group, Vector2(0, 1))
	_open = UI.button(group, Rect2(8, 301, 86, 23), "Enter  聊天", open_editor, false, 10)
	_open.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	for i in 3:
		var line := UI.label(group, Rect2(8, 279 - 21 * i, 278, 20), "", 11)
		line.add_theme_stylebox_override("normal", UI.box(Color("0a1c2ee6"), Color("17364a99"), 2))
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.hide()
		_preview.append(line)
	_editor = UI.card(group, Rect2(8, 148, 291, 176), Color("0d2132f5"), UI.EDGE)
	UI.label(_editor, Rect2(12, 5, 95, 22), "队伍聊天", 13, UI.SEA)
	_hint = UI.label(_editor, Rect2(76, 5, 203, 22), "", 10, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.rect(_editor, Rect2(10, 29, 271, 1), UI.EDGE)
	_feed = RichTextLabel.new()
	_feed.position = Vector2(12, 34)
	_feed.size = Vector2(267, 98)
	_feed.add_theme_font_override("normal_font", UI.font())
	_feed.add_theme_font_size_override("normal_font_size", 11)
	_feed.add_theme_constant_override("line_separation", 3)
	_feed.scroll_following = true
	_feed.bbcode_enabled = false
	_feed.selection_enabled = true
	_feed.focus_mode = Control.FOCUS_NONE
	_editor.add_child(_feed)
	_field = LineEdit.new()
	_field.position = Vector2(10, 138)
	_field.size = Vector2(207, 27)
	_field.placeholder_text = "发给全队，最多 %d 字" % LIMIT
	_field.max_length = LIMIT
	_field.add_theme_font_override("font", UI.font())
	_field.add_theme_font_size_override("font_size", 12)
	_field.add_theme_stylebox_override("normal", UI.box(Color("081a2a"), UI.EDGE))
	_field.add_theme_stylebox_override("focus", UI.box(Color("081a2a"), UI.SEA))
	_field.text_submitted.connect(_submit)
	_editor.add_child(_field)
	UI.button(_editor, Rect2(223, 138, 58, 27), "发送", _send_button, true, 11)
	_editor.hide()
	hide()


func clean(text: String) -> String:
	return text.left(LIMIT).strip_escapes().strip_edges()


func open_editor() -> void:
	if not _available():
		return
	editing = true
	show()
	_editor.show()
	_open.hide()
	_hint.text = "Enter 发送    Esc 关闭   ·   战斗继续"
	_field.grab_focus()
	_field.edit()
	_refresh_feed()


func close_editor() -> void:
	editing = false
	_field.release_focus()
	_field.clear()
	_editor.hide()


func clear_room() -> void:
	close_editor()
	history.clear()
	_feed.clear()
	_send_after = 0
	hide()


func _send_button() -> void:
	_submit(_field.text)


func _submit(text: String) -> void:
	var line := clean(text)
	if line.is_empty():
		close_editor()
		return
	if Time.get_ticks_msec() < _send_after:
		_hint.text = "发送太快，请稍后再试"
		_field.grab_focus()
		return
	_send_after = Time.get_ticks_msec() + 550
	Lan.send_chat(line)
	close_editor()


func receive(id: int, text: String) -> void:
	if text.is_empty():
		return
	var color := UI.SEA if id == Lan.local_id else UI.GOLD if id == 1 else Color("acd8ff")
	history.append({"sender": Lan.roster[id], "text": text, "color": color, "time": Time.get_ticks_msec()})
	if history.size() > MAX_HISTORY:
		history.pop_front()
	if editing:
		_refresh_feed()
	for i in mini(history.size(), _preview.size()):
		var msg := history[history.size() - i - 1]
		_preview[i].text = "  %s  ·  %s" % [msg.sender, msg.text]
		var width := UI.font().get_string_size(_preview[i].text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_preview[i].size.x = minf(278, width + 14)
		_preview[i].add_theme_color_override("font_color", msg.color)


func _refresh_feed() -> void:
	_feed.clear()
	if history.is_empty():
		_feed.push_color(UI.MUTED)
		_feed.add_text("房间内的队友都能看到消息。")
		_feed.pop()
	for msg in history:
		_feed.push_color(msg.color)
		_feed.add_text(msg.sender + "  ·  ")
		_feed.pop()
		_feed.add_text(msg.text + "\n")
	_feed.scroll_to_line(maxi(0, _feed.get_line_count() - 1))


func _available() -> bool:
	return Lan.active and Lan.world != null and not PauseMenu.is_open() and not GameState.bag_open


func _process(_delta: float) -> void:
	visible = _available()
	if not visible:
		return
	_open.visible = not editing
	var now := Time.get_ticks_msec()
	for i in _preview.size():
		var line := _preview[i]
		line.visible = false
		if editing or history.size() <= i:
			continue
		var left: int = history[history.size() - i - 1].time + PREVIEW_MS - now
		line.visible = left > 0
		line.modulate.a = clampf(left / 600.0, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if not _available() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode if event.keycode else event.physical_keycode
	if editing and key == KEY_ESCAPE:
		close_editor()
	elif editing and key == KEY_TAB:
		_field.grab_focus()
	elif key in [KEY_ENTER, KEY_KP_ENTER] and (not editing or not _field.has_focus()):
		open_editor()
	else:
		return
	get_viewport().set_input_as_handled()
