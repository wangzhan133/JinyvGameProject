extends CanvasLayer
## 全局暂停菜单：Esc 打开，继续 / 设置（控制）/ 退出。
## 设置里的控制页可以逐个改键，写入 InputConfig。

var _dim: ColorRect
var _main_panel: Panel
var _settings_panel: Panel
var _lan_panel: Panel
var _title: Label
var _subtitle: Label
var _network_button: Button
var _network_notice: Label
var _network_timer: Timer
var _rows_box: VBoxContainer
var _msg: Label
var _binding_buttons: Dictionary = {}
var _listening := ""
var _font: Font
var _save_notice: Label
var _notice_timer: Timer
var _volume_label: Label
var _volume: HSlider
var _dragging_volume := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = _make_font()
	_build()
	_close_ui()
	InputConfig.changed.connect(_refresh_bindings)
	_save_notice = _label("", Vector2(30, 325), Vector2(580, 26), 11, Color("ffd291"))
	_save_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_notice.add_theme_stylebox_override("normal", _btn_style(Color("422525"), Color("d67761")))
	_save_notice.hide()
	add_child(_save_notice)
	_notice_timer = Timer.new()
	_notice_timer.one_shot = true
	_notice_timer.ignore_time_scale = true
	_notice_timer.timeout.connect(_save_notice.hide)
	add_child(_notice_timer)
	GameState.save_failed.connect(_show_save_error)
	Lan.changed.connect(_update_network)
	Lan.message.connect(_network_message)
	_network_notice = _label("", Vector2(60, 247), Vector2(520, 25), 11, Color("a4f3e0"))
	_network_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_network_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_network_notice.add_theme_stylebox_override("normal", _btn_style(Color("102335f5"), Color("478e90")))
	_network_notice.hide()
	add_child(_network_notice)
	_network_timer = Timer.new()
	_network_timer.one_shot = true
	_network_timer.ignore_time_scale = true
	_network_timer.timeout.connect(_network_notice.hide)
	add_child(_network_timer)


func is_open() -> bool:
	return _dim.visible


func _update_network() -> void:
	_title.text = "队伍菜单" if Lan.active else "暂 停"
	_subtitle.text = "联机中 · 菜单不会暂停游戏" if Lan.active else "游戏已暂停"
	_network_button.text = "局域网联机  %d / %d" % [Lan.roster.size(), Lan.CAPACITY] if Lan.active else "局域网联机"
	_network_button.disabled = not Lan.active and not Lan.at_port()
	if _network_button.disabled:
		_network_button.text = "局域网联机 · 回港开启"


func _network_message(text: String) -> void:
	if _lan_panel.visible:
		_lan_panel.show_notice(text)
	elif not is_open():
		_network_notice.position.y = 111 if Lan.active else 247
		_network_notice.position.x = 196 if Lan.active else 60
		_network_notice.size.x = 436 if Lan.active else 520
		_network_notice.text = text
		_network_notice.show()
		_network_timer.start(3.5)


func _on_network() -> void:
	_main_panel.hide()
	_lan_panel.open()


func _show_save_error(message: String) -> void:
	_save_notice.text = message
	_save_notice.show()
	_notice_timer.start(6.0)


func _make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"
	])
	f.font_weight = 600
	return f


func _label(text: String, pos: Vector2, size: Vector2, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	return l


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(3)
	return sb


func _button(text: String, pos: Vector2, size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", _btn_style(Color(0.12, 0.16, 0.22, 0.98), Color(0.35, 0.55, 0.72, 0.8)))
	b.add_theme_stylebox_override("hover", _btn_style(Color(0.18, 0.25, 0.34, 0.98), Color(0.55, 0.78, 0.95, 0.95)))
	b.add_theme_stylebox_override("pressed", _btn_style(Color(0.08, 0.11, 0.16, 0.98), Color(0.55, 0.78, 0.95, 0.95)))
	b.add_theme_stylebox_override("focus", _btn_style(Color(0.12, 0.16, 0.22, 0.98), Color(0.55, 0.78, 0.95, 0.95)))
	b.pressed.connect(cb)
	return b


func _panel_style(panel: Panel) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.09, 0.13, 0.97)
	sb.border_color = Color(0.35, 0.55, 0.72, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", sb)


func _build() -> void:
	_dim = ColorRect.new()
	_dim.position = Vector2.ZERO
	_dim.size = Vector2(640, 360)
	_dim.color = Color(0, 0, 0, 0.62)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)

	_main_panel = Panel.new()
	_main_panel.position = Vector2(200, 70)
	_main_panel.size = Vector2(240, 220)
	_panel_style(_main_panel)
	add_child(_main_panel)

	_title = _label("暂 停", Vector2(20, 14), Vector2(200, 28), 20, Color(0.85, 0.97, 1.0))
	_subtitle = _label("游戏已暂停", Vector2(20, 42), Vector2(200, 14), 10, Color(0.65, 0.75, 0.85))
	_main_panel.add_child(_title)
	_main_panel.add_child(_subtitle)
	_main_panel.add_child(_button("继续游戏", Vector2(30, 66), Vector2(180, 28), _on_resume))
	_network_button = _button("局域网联机", Vector2(30, 102), Vector2(180, 28), _on_network)
	_network_button.add_theme_color_override("font_color", Color("77e3cd"))
	_main_panel.add_child(_network_button)
	_main_panel.add_child(_button("设 置", Vector2(30, 138), Vector2(180, 28), _on_settings))
	_main_panel.add_child(_button("退出游戏", Vector2(30, 174), Vector2(180, 28), _on_quit))
	_lan_panel = preload("res://tools/lan/menu.gd").new()
	add_child(_lan_panel)
	_lan_panel.back.connect(_on_back)
	_lan_panel.resume.connect(close_menu)

	_settings_panel = Panel.new()
	_settings_panel.position = Vector2(50, 10)
	_settings_panel.size = Vector2(540, 340)
	_panel_style(_settings_panel)
	add_child(_settings_panel)

	_settings_panel.add_child(_label("设置 · 控制与音效", Vector2(16, 8), Vector2(210, 22), 16, Color(0.85, 0.97, 1.0)))
	_volume_label = _label("", Vector2(268, 12), Vector2(90, 20), 11, Color("9be8d8"))
	_settings_panel.add_child(_volume_label)
	_volume = HSlider.new()
	_volume.position = Vector2(350, 9)
	_volume.size = Vector2(167, 22)
	_volume.step = 5
	_volume.value = InputConfig.sound_level
	_volume.value_changed.connect(_change_volume)
	_volume.drag_started.connect(func(): _dragging_volume = true)
	_volume.drag_ended.connect(_save_volume)
	_settings_panel.add_child(_volume)
	_volume_label.text = "音效  %d%%" % InputConfig.sound_level
	_settings_panel.add_child(_label("Esc 返回  ·  1–6 精灵槽  ·  B 建造  ·  选择操作后按下新键", Vector2(16, 32), Vector2(508, 14), 9, Color(0.62, 0.72, 0.82)))

	var cols := HBoxContainer.new()
	cols.position = Vector2(16, 52)
	cols.size = Vector2(508, 230)
	cols.add_theme_constant_override("separation", 8)
	_settings_panel.add_child(cols)

	var actions := InputConfig.action_ids()
	var half := int(ceil(float(actions.size()) / 2.0))
	for col in 2:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(248, 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 3)
		cols.add_child(v)
		var start := col * half
		var stop := mini(start + half, actions.size())
		for i in range(start, stop):
			var id := str(actions[i])
			var row := HBoxContainer.new()
			row.custom_minimum_size = Vector2(248, 26)
			var name_label := _label(InputConfig.action_name(id), Vector2.ZERO, Vector2(100, 24), 10, Color(0.9, 0.94, 1.0))
			name_label.custom_minimum_size = Vector2(100, 24)
			var bind_btn := Button.new()
			bind_btn.text = InputConfig.action_text(id)
			bind_btn.custom_minimum_size = Vector2(140, 24)
			bind_btn.add_theme_font_override("font", _font)
			bind_btn.add_theme_font_size_override("font_size", 10)
			bind_btn.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
			bind_btn.add_theme_stylebox_override("normal", _btn_style(Color(0.13, 0.18, 0.25, 0.98), Color(0.30, 0.48, 0.62, 0.8)))
			bind_btn.add_theme_stylebox_override("hover", _btn_style(Color(0.20, 0.28, 0.38, 0.98), Color(0.55, 0.78, 0.95, 0.95)))
			bind_btn.add_theme_stylebox_override("pressed", _btn_style(Color(0.08, 0.11, 0.16, 0.98), Color(0.55, 0.78, 0.95, 0.95)))
			bind_btn.add_theme_stylebox_override("focus", _btn_style(Color(0.13, 0.18, 0.25, 0.98), Color(0.55, 0.78, 0.95, 0.95)))
			bind_btn.pressed.connect(_on_rebind.bind(id))
			_binding_buttons[id] = bind_btn
			row.add_child(name_label)
			row.add_child(bind_btn)
			v.add_child(row)

	_msg = _label("", Vector2(16, 286), Vector2(360, 16), 10, Color(1.0, 0.85, 0.45))
	_settings_panel.add_child(_msg)
	_settings_panel.add_child(_button("恢复键位", Vector2(300, 306), Vector2(100, 24), _on_reset))
	_settings_panel.add_child(_button("返 回", Vector2(410, 306), Vector2(100, 24), _on_back))


func _change_volume(value: float) -> void:
	Combat.set_volume(int(value))
	_volume_label.text = "音效  %d%%" % InputConfig.sound_level
	if not _dragging_volume:
		_save_volume(true)


func _save_volume(changed: bool) -> void:
	_dragging_volume = false
	if changed:
		InputConfig.save()
		Combat.cue("boon")


func _close_ui() -> void:
	_dim.visible = false
	_lan_panel.hide()
	_main_panel.visible = false
	_settings_panel.visible = false
	_listening = ""


func open_menu() -> void:
	if _dim.visible or GameState.bag_open:
		return
	_dim.visible = true
	_network_notice.hide()
	_update_network()
	_main_panel.visible = true
	_settings_panel.visible = false
	_msg.text = ""
	_listening = ""
	get_tree().paused = not Lan.active


func close_menu() -> void:
	get_tree().paused = false
	_close_ui()


func _on_resume() -> void:
	close_menu()


func _on_quit() -> void:
	Lan.leave()
	get_tree().quit()


func _on_settings() -> void:
	_main_panel.visible = false
	_settings_panel.visible = true
	_listening = ""
	_msg.text = ""
	_refresh_bindings()


func _on_back() -> void:
	if Lan.connecting:
		Lan.leave("已取消连接。")
	_lan_panel.hide()
	_settings_panel.visible = false
	_main_panel.visible = true
	_listening = ""
	_msg.text = ""


func _on_rebind(id: String) -> void:
	_listening = id
	_msg.text = "按下新的按键或鼠标键；Esc 取消"
	_refresh_bindings()


func _on_reset() -> void:
	InputConfig.reset_defaults()
	_listening = ""
	_msg.text = "已恢复默认键位"
	_refresh_bindings()


func _apply_capture(key: int, mouse: int) -> void:
	var id := _listening
	if id == "":
		return
	var err := InputConfig.rebind(id, key, mouse)
	if err == "":
		_msg.text = "已设置：%s = %s" % [InputConfig.action_name(id), InputConfig.action_text(id)]
	else:
		_msg.text = err
	_listening = ""
	_refresh_bindings()


func _refresh_bindings() -> void:
	for id in _binding_buttons.keys():
		var b: Button = _binding_buttons[id]
		if id == _listening:
			b.text = "按新键…"
		else:
			b.text = InputConfig.action_text(str(id))


func _handle_escape() -> void:
	if GameState.bag_open:
		GameState.active_panel.call("_escape")
		return
	if not _dim.visible:
		open_menu()
		return
	if _listening != "":
		_listening = ""
		_msg.text = "已取消改键"
		_refresh_bindings()
		return
	if _settings_panel.visible or _lan_panel.visible:
		_on_back()
		return
	close_menu()


func _input(event: InputEvent) -> void:
	if Lan.typing():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var k := ke.physical_keycode
		if k == KEY_ESCAPE or ke.keycode == KEY_ESCAPE:
			_handle_escape()
			get_viewport().set_input_as_handled()
			return
		if _listening != "" and _dim.visible:
			if k == 0:
				k = ke.keycode
			_apply_capture(k, -1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and _listening != "" and _dim.visible:
			_apply_capture(-1, mb.button_index)
			get_viewport().set_input_as_handled()
