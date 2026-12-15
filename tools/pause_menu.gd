extends CanvasLayer
## Esc 打开全局菜单，管理联机、分辨率、音乐、音效和控制键位。

const UI := preload("res://tools/harbor_ui.gd")

var _dim: ColorRect
var _main_panel: Panel
var _settings_panel: Panel
var _resolution_menu: Panel
var _resolution_button: Button
var _scale_label: Label
var _scale_slider: HSlider
var _scale_value: Label
var _scale_auto: Button
var _scale_apply: Button
var _draft_scale := 0.0
var _magnify: Button
var _lan_panel: Panel
var _title: Label
var _subtitle: Label
var _network_button: Button
var _network_notice: Label
var _network_timer: Timer
var _msg: Label
var _binding_buttons: Dictionary = {}
var _listening := ""
var _font: Font
var _save_notice: Label
var _notice_timer: Timer
var _music: HSlider
var _volume: HSlider
var _dragging_volume := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = _make_font()
	_build()
	_close_ui()
	get_window().size_changed.connect(_refresh_resolution)
	InputConfig.changed.connect(_refresh_bindings)
	_save_notice = _label("", Vector2(30, 325), Vector2(580, 26), 11, Color("ffd291"))
	_save_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_notice.add_theme_stylebox_override("normal", _btn_style(Color("422525"), Color("d67761")))
	_save_notice.hide()
	add_child(_save_notice)
	DisplayConfig.adapt(_save_notice, Vector2(0.5, 1))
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
	DisplayConfig.adapt(_network_notice)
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
		_network_button.text = "局域网联机 · 回城开启"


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
	DisplayConfig.adapt(_main_panel)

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
	DisplayConfig.adapt(_lan_panel)
	_lan_panel.back.connect(_on_back)
	_lan_panel.resume.connect(close_menu)

	_settings_panel = Panel.new()
	_settings_panel.position = Vector2(50, 10)
	_settings_panel.size = Vector2(540, 340)
	_panel_style(_settings_panel)
	add_child(_settings_panel)
	DisplayConfig.adapt(_settings_panel)
	_resolution_menu = preload("res://tools/resolution_menu.gd").new()
	add_child(_resolution_menu)
	_resolution_menu.back.connect(_return_to_settings)
	_magnify = UI.button(self, Rect2(246, 301, 148, 32), "临时放大菜单", _set_menu_scale.bind(true), true)
	_magnify.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_settings_panel.add_child(_label("设置", Vector2(16, 8), Vector2(64, 22), 16, Color(0.85, 0.97, 1.0)))
	_music = _volume_slider(90, true)
	_volume = _volume_slider(315, false)
	_settings_panel.add_child(_label("分辨率", Vector2(16, 40), Vector2(100, 22), 12, Color("ecf4ff")))
	_resolution_button = _button("", Vector2(120, 35), Vector2(140, 28), _on_resolution)
	_resolution_button.add_theme_color_override("font_color", Color("77e3cd"))
	_settings_panel.add_child(_resolution_button)
	_scale_label = _label("", Vector2(274, 41), Vector2(244, 20), 11, Color("a6c2cd"))
	_settings_panel.add_child(_scale_label)
	_build_scale_row()
	_refresh_resolution()

	var cols := HBoxContainer.new()
	cols.position = Vector2(16, 107)
	cols.size = Vector2(508, 180)
	cols.add_theme_constant_override("separation", 8)
	_settings_panel.add_child(cols)

	var actions := InputConfig.action_ids()
	var half := int(ceil(float(actions.size()) / 2.0))
	for col in 2:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(248, 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 2)
		cols.add_child(v)
		var start := col * half
		var stop := mini(start + half, actions.size())
		for i in range(start, stop):
			var id := str(actions[i])
			var row := HBoxContainer.new()
			row.custom_minimum_size = Vector2(248, 24)
			var name_label := _label(InputConfig.action_name(id), Vector2.ZERO, Vector2(100, 24), 10, Color(0.9, 0.94, 1.0))
			name_label.custom_minimum_size = Vector2(100, 24)
			name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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

	_msg = _label("", Vector2(16, 294), Vector2(285, 40), 10, Color(1.0, 0.85, 0.45))
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_panel.add_child(_msg)
	_settings_panel.add_child(_button("恢复键位", Vector2(307, 301), Vector2(100, 27), _on_reset))
	_settings_panel.add_child(_button("返 回", Vector2(417, 301), Vector2(100, 27), _on_back))


func _build_scale_row() -> void:
	UI.label(_settings_panel, Rect2(16, 69, 68, 28), "UI 缩放", 12)
	UI.label(_settings_panel, Rect2(83, 69, 34, 28), "0.25", 10, UI.MUTED)
	_scale_slider = HSlider.new()
	_scale_slider.position = Vector2(120, 70)
	_scale_slider.size = Vector2(155, 26)
	_scale_slider.min_value = InputConfig.MIN_UI_SCALE
	_scale_slider.max_value = InputConfig.MAX_UI_SCALE
	_scale_slider.step = InputConfig.SCALE_STEP
	_scale_slider.value_changed.connect(_select_scale)
	_settings_panel.add_child(_scale_slider)
	UI.label(_settings_panel, Rect2(281, 69, 31, 28), "1.00", 10, UI.MUTED)
	_scale_value = UI.label(_settings_panel, Rect2(310, 69, 57, 28), "", 12, UI.SEA, HORIZONTAL_ALIGNMENT_CENTER)
	_scale_auto = UI.button(_settings_panel, Rect2(372, 69, 66, 28), "自动", _select_scale.bind(InputConfig.AUTO_SCALE))
	_scale_apply = UI.button(_settings_panel, Rect2(445, 69, 72, 28), "应用", _apply_scale, true)
	UI.rect(_settings_panel, Rect2(16, 101, 501, 1), UI.EDGE)


func _select_scale(value: float) -> void:
	_draft_scale = value
	_refresh_scale_row()
	if _scale_apply.disabled:
		_msg.text = "当前已使用此比例。"
	elif value == InputConfig.AUTO_SCALE:
		_msg.text = "点击「应用」后，界面将随分辨率自动缩放。"
	else:
		_msg.text = "点击「应用」后生效，返回将放弃调整。"


func _refresh_scale_row() -> void:
	var automatic := _draft_scale == InputConfig.AUTO_SCALE
	var factor := DisplayConfig.scale_for(DisplayConfig.current_size()) if automatic else _draft_scale
	_scale_slider.set_value_no_signal(factor)
	_scale_value.text = "%.2f×" % _scale_slider.value
	_scale_auto.disabled = automatic
	_scale_apply.disabled = is_equal_approx(_draft_scale, InputConfig.ui_scale_override)


func _apply_scale() -> void:
	if not DisplayConfig.apply_ui_scale(_draft_scale):
		_msg.text = "未能保存缩放设置，已保留原来的比例。"
		return
	_set_menu_scale()
	_refresh_resolution()
	_msg.text = "已恢复自动缩放。" if _draft_scale == InputConfig.AUTO_SCALE else "已应用 %.2f× 界面缩放。" % _draft_scale


## 极小的手动比例下保留一个可读的入口，只放大本次暂停菜单。
func _set_menu_scale(enlarge := false) -> void:
	var factor := 0.85 if enlarge else DisplayConfig.ui_scale
	for panel in [_main_panel, _settings_panel, _lan_panel, _resolution_menu]:
		panel.scale = Vector2.ONE * factor
	_magnify.visible = _dim.visible and factor < 0.65


func _refresh_resolution() -> void:
	var window := get_window()
	var pixels := DisplayConfig.current_size()
	var mode := "全屏" if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else "窗口"
	_resolution_button.text = "%d × %d   ›" % [pixels.x, pixels.y]
	var scaling := "自动" if InputConfig.ui_scale_override == InputConfig.AUTO_SCALE else "手动"
	_scale_label.text = "%s   ·   当前界面  %d%%  (%s)" % [mode, roundi(DisplayConfig.ui_scale * 100), scaling]
	_refresh_scale_row()


func _on_resolution() -> void:
	_settings_panel.hide()
	_resolution_menu.open()


func _volume_slider(x: int, music: bool) -> HSlider:
	var title := "音乐" if music else "音效"
	var value := InputConfig.music_level if music else InputConfig.sound_level
	var label := _label("%s  %d%%" % [title, value], Vector2(x, 10), Vector2(64, 22), 11, Color("9be8d8"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_settings_panel.add_child(label)
	var slider := HSlider.new()
	slider.position = Vector2(x + 64, 9)
	slider.size = Vector2(138, 22)
	slider.step = 5
	slider.value = value
	slider.value_changed.connect(func(level: float):
		if music:
			Music.set_volume(int(level))
		else:
			Combat.set_volume(int(level))
		label.text = "%s  %d%%" % [title, level]
		if not _dragging_volume:
			_save_volume(true, music)
	)
	slider.drag_started.connect(func(): _dragging_volume = true)
	slider.drag_ended.connect(_save_volume.bind(music))
	_settings_panel.add_child(slider)
	return slider


func _save_volume(changed: bool, music: bool) -> void:
	_dragging_volume = false
	if changed:
		if not InputConfig.save():
			_msg.text = "未能保存音量，本次调整仅在当前游戏中生效。"
		if not music:
			Combat.cue("boon")


func _close_ui() -> void:
	_resolution_menu.cancel_preview()
	_resolution_menu.hide()
	_dim.visible = false
	_set_menu_scale()
	_lan_panel.hide()
	_main_panel.visible = false
	_settings_panel.visible = false
	_listening = ""


func open_menu() -> void:
	if _dim.visible or GameState.bag_open:
		return
	_dim.visible = true
	_set_menu_scale()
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
	GameState.save()
	get_tree().quit()


func _on_settings() -> void:
	_draft_scale = InputConfig.ui_scale_override
	_return_to_settings()


func _return_to_settings() -> void:
	_main_panel.visible = false
	_settings_panel.visible = true
	_listening = ""
	_msg.text = "点击操作后按新键  ·  Esc 返回\n1–6 精灵槽  ·  B 建造"
	_refresh_resolution()
	if not _scale_apply.disabled:
		_msg.text = "界面缩放尚未应用。"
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
	if _resolution_menu.visible:
		_resolution_menu.escape()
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
		if _resolution_menu.is_previewing() and ke.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_resolution_menu.keep()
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
