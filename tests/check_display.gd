extends SceneTree
## godot --path . --script res://tests/check_display.gd
## 使用内存配置。无窗口运行时跳过真实的显示模式切换。

var display: Node
var prefs: Node
var menu: Node
var picker: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	display = root.get_node("DisplayConfig")
	prefs = root.get_node("InputConfig")
	menu = root.get_node("PauseMenu")
	picker = menu._resolution_menu
	prefs.sandbox = true
	root.get_node("GameState").guest_inventory = true
	display.apply_ui_scale(prefs.AUTO_SCALE)
	_check(root.content_scale_size == Vector2i(640, 360) and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP,
		"画面保持 16:9 逻辑坐标")
	_check(root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL, "非整数倍分辨率填满有效画面")
	for pair in [[Vector2i(1280, 720), 0.85], [Vector2i(1920, 1080), 0.80],
			[Vector2i(2560, 1440), 0.75], [Vector2i(3840, 2160), 0.70]]:
		_check(pair[0] in display.PRESETS and is_equal_approx(display.scale_for(pair[0]), pair[1]),
			"常用分辨率自动比例 " + str(pair[0]))
	_check(is_equal_approx(display.scale_for(Vector2i(1280, 960)), display.scale_for(Vector2i(1280, 720))),
		"上下留边不影响大小")
	_check(is_equal_approx(display.scale_for(Vector2i(3440, 1440)), display.scale_for(Vector2i(2560, 1440))),
		"左右留边不影响大小")
	_check(not display.apply_size(Vector2i(-1, 0)) and not display.apply_ui_scale(0.24)
		and not display.apply_ui_scale(1.01), "拒绝无效尺寸和缩放值")
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	await process_frame
	var bag := current_scene.get_node("Bag")
	menu.open_menu()
	menu._on_settings()
	_check(menu._scale_slider.min_value == 0.25 and menu._scale_slider.max_value == 1.0
		and is_equal_approx(menu._scale_slider.step, 0.01), "滑条范围和步长")
	var previous: float = display.ui_scale
	menu._scale_slider.value = 0.53
	_check(is_equal_approx(display.ui_scale, previous) and prefs.ui_scale_override == prefs.AUTO_SCALE
		and not menu._scale_apply.disabled, "滑动仅修改待选比例")
	menu._handle_escape()
	menu._on_settings()
	_check(menu._scale_apply.disabled and is_equal_approx(menu._scale_slider.value, snappedf(previous, 0.01)),
		"返回放弃草稿")
	menu._scale_slider.value = 0.25
	menu._scale_apply.pressed.emit()
	_check(display.ui_scale == 0.25 and prefs.ui_scale_override == 0.25, "应用最小值")
	_check(menu._settings_panel.scale == Vector2(0.25, 0.25) and bag._panel.scale == menu._settings_panel.scale,
		"已有控件同步等比缩小")
	_check(bag._panel.get_global_rect().get_center().is_equal_approx(Vector2(320, 180)), "行囊居中")
	_check(menu._dim.scale == Vector2.ONE and menu._dim.size == Vector2(640, 360), "遮罩仍覆盖游戏画面")
	menu._magnify.pressed.emit()
	_check(menu._settings_panel.scale.x > 0.25 and bag._panel.scale.x == 0.25 and prefs.ui_scale_override == 0.25,
		"临时放大不会覆盖玩家设置")
	menu._scale_slider.value = 1.0
	menu._scale_apply.pressed.emit()
	menu._on_reset()
	_check(prefs.ui_scale_override == 1.0 and bag._panel.scale == Vector2.ONE, "最大值及恢复键位互不干扰")
	menu._scale_auto.pressed.emit()
	_check(display.ui_scale == 1.0 and prefs.ui_scale_override == 1.0, "自动模式也需要应用")
	menu._scale_apply.pressed.emit()
	_check(is_equal_approx(display.ui_scale, previous) and prefs.ui_scale_override == prefs.AUTO_SCALE, "恢复自动比例")
	menu._resolution_button.pressed.emit()
	_check(picker.visible and not menu._settings_panel.visible and picker._buttons.has(Vector2i(1920, 1080)),
		"通过设置进入分辨率列表")
	if display.can_resize():
		await _window_tests()
	else:
		_check(picker._buttons[Vector2i(1280, 720)].disabled, "无独立窗口时禁止更改尺寸")
	menu.close_menu()
	_check(not paused and not picker.visible and not picker.is_previewing(), "关闭菜单时没有未完成的预览")
	print("[check_display] %d / %d %s" % [checks - failures, checks, "PASS" if failures == 0 else "FAIL"])
	quit(1 if failures else 0)


func _window_tests() -> void:
	var old := Rect2i(root.position, root.size)
	var mode := root.mode
	var saved: String = prefs.resolution
	for pixels in [Vector2i(1024, 768), Vector2i(1366, 768), display.screen_size()]:
		if not display.available(pixels):
			continue
		picker._buttons[pixels].pressed.emit()
		await process_frame
		await process_frame
		_check(root.size == pixels and picker.is_previewing() and prefs.resolution == saved,
			"预览未保存 " + str(pixels))
		_check(is_equal_approx(display.ui_scale, display.scale_for(pixels)), "预览自动缩放 " + str(pixels))
		menu._handle_escape()
		await process_frame
		_check(not picker.is_previewing() and root.size == old.size and root.mode == mode,
			"取消后恢复原窗口 " + str(pixels))
	picker._preview(display.screen_size())
	picker._expires = Time.get_ticks_msec() - 1
	await process_frame
	await process_frame
	_check(not picker.is_previewing() and prefs.resolution == saved and root.size == old.size, "预览超时回退")
	menu._handle_escape()
	menu._scale_slider.value = 0.63
	menu._scale_apply.pressed.emit()
	menu._on_resolution()
	picker._preview(display.screen_size())
	await process_frame
	picker.keep()
	_check(prefs.resolution == "native" and menu._settings_panel.visible and is_equal_approx(display.ui_scale, 0.63),
		"确认全屏保留手动比例")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", label)
