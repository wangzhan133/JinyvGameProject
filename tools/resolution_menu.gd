extends Panel
## 分辨率预览只改当前窗口，玩家确认后才写入本机设置。

signal back

const UI := preload("res://tools/harbor_ui.gd")
const PREVIEW_SECONDS := 15

var _buttons := {}
var _pending := Vector2i.ZERO
var _previous := Rect2i()
var _previous_mode := Window.MODE_WINDOWED
var _expires := 0
var _countdown: Label
var _current: Label
var _native := Vector2i.ZERO


func _ready() -> void:
	set_process(false)
	hide()
	add_theme_stylebox_override("panel", UI.box(UI.INK, Color("558497")))
	DisplayConfig.adapt(self)
	get_window().size_changed.connect(_refresh_options)


func open(notice := "") -> void:
	UI.clear(self)
	_buttons.clear()
	position = Vector2(50, 10)
	size = Vector2(540, 340)
	show()
	_native = DisplayConfig.screen_size()
	UI.label(self, Rect2(18, 10, 180, 26), "分辨率", 17)
	_current = UI.label(self, Rect2(188, 10, 334, 26), "", 12, UI.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.rect(self, Rect2(18, 44, 504, 1), UI.EDGE)
	if _native not in DisplayConfig.PRESETS and DisplayConfig.available(_native):
		_add_choice(_native, Rect2(18, 53, 186, 30))
	else:
		UI.label(self, Rect2(18, 53, 210, 30), "常用分辨率", 13)
	UI.label(self, Rect2(218, 53, 304, 30), "全屏使用显示器原生分辨率，其余为窗口模式。", 11, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in DisplayConfig.PRESETS.size():
		var pixels: Vector2i = DisplayConfig.PRESETS[i]
		var area := Rect2(18 + i % 4 * 128, 93 + floori(i / 4.0) * 36, 120, 30)
		_add_choice(pixels, area)
	_refresh_options()
	UI.rect(self, Rect2(18, 278, 504, 1), UI.EDGE)
	if notice.is_empty():
		notice = "选择后预览 %d 秒，未确认将自动还原。" % PREVIEW_SECONDS
	UI.label(self, Rect2(18, 285, 380, 20), notice, 11, UI.GOLD)
	var hint := "灰色选项超出屏幕可用范围。非 16:9 画面会居中留边。"
	if not DisplayConfig.can_resize():
		hint = "请在独立游戏窗口中更改分辨率。"
	UI.label(self, Rect2(18, 305, 390, 20), hint, 10, UI.MUTED)
	UI.button(self, Rect2(418, 291, 104, 31), "返回  Esc", escape)


func _add_choice(pixels: Vector2i, area: Rect2) -> void:
	var text := "%d × %d" % [pixels.x, pixels.y]
	if pixels == _native:
		text += "  全屏"
	var button := UI.button(self, area, text, _preview.bind(pixels), false, 11)
	button.focus_mode = Control.FOCUS_ALL
	_buttons[pixels] = button


func _refresh_options() -> void:
	if not visible or is_previewing() or not is_instance_valid(_current):
		return
	if _native != DisplayConfig.screen_size():
		open()
		return
	var pixels := DisplayConfig.current_size()
	_current.text = "当前  %d × %d     界面  %d%%" % [pixels.x, pixels.y, roundi(DisplayConfig.ui_scale * 100)]
	for option in _buttons:
		var button: Button = _buttons[option]
		button.disabled = not DisplayConfig.available(option)
		var selected: bool = option == pixels
		button.add_theme_color_override("font_color", UI.SEA if selected else UI.TEXT)
		button.add_theme_stylebox_override("normal", UI.box(Color("17494e"), UI.SEA) if selected else UI.box(UI.CARD, UI.EDGE))


func _preview(pixels: Vector2i) -> void:
	if is_previewing():
		return
	var window := get_window()
	_previous = Rect2i(window.position, window.size)
	_previous_mode = window.mode
	_pending = pixels
	if not DisplayConfig.apply_size(pixels):
		_pending = Vector2i.ZERO
		open("当前屏幕无法显示这一尺寸，请重新选择。")
		return
	_expires = Time.get_ticks_msec() + PREVIEW_SECONDS * 1000
	UI.clear(self)
	_buttons.clear()
	size = Vector2(356, 160)
	position = Vector2(142, 100)
	UI.label(self, Rect2(12, 12, 332, 30), "保留此分辨率？", 17, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(self, Rect2(12, 44, 332, 26), "%d × %d    ·    界面 %d%%" % [
		pixels.x, pixels.y, roundi(DisplayConfig.effective_scale(pixels) * 100)], 14, UI.SEA, HORIZONTAL_ALIGNMENT_CENTER)
	_countdown = UI.label(self, Rect2(12, 74, 332, 22), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(self, Rect2(18, 107, 155, 35), "保留设置  Enter", keep, true)
	UI.button(self, Rect2(183, 107, 155, 35), "还原  Esc", escape)
	set_process(true)
	_process(0.0)


func is_previewing() -> bool:
	return _pending != Vector2i.ZERO


func _process(_delta: float) -> void:
	var seconds := ceili((_expires - Time.get_ticks_msec()) / 1000.0)
	if seconds <= 0:
		cancel_preview()
		open("预览已超时，已还原之前的分辨率。")
	else:
		_countdown.text = "%d 秒后自动还原" % seconds


func keep() -> void:
	if not is_previewing():
		return
	if not DisplayConfig.confirm_size(_pending):
		cancel_preview()
		open("未能保存此分辨率，已还原之前的设置。")
		return
	_pending = Vector2i.ZERO
	set_process(false)
	hide()
	back.emit()


func cancel_preview() -> void:
	if not is_previewing():
		return
	set_process(false)
	_pending = Vector2i.ZERO
	var window := get_window()
	window.mode = _previous_mode
	if _previous_mode == Window.MODE_WINDOWED:
		window.size = _previous.size
		window.position = _previous.position


func escape() -> void:
	if is_previewing():
		cancel_preview()
		open("已还原之前的分辨率。")
	else:
		hide()
		back.emit()
