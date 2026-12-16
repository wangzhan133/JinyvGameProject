extends SceneTree
## 键位配置与暂停菜单自检：
##   godot --headless --path "F:\Game porject\whale_realm" --script res://tests/check_controls.gd

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	print("=== check_controls.gd | Godot %s | headless 自检 ===" % Engine.get_version_info()["string"])
	await process_frame

	var ic := root.get_node_or_null("InputConfig")
	var pm := root.get_node_or_null("PauseMenu")
	_check(ic != null, "InputConfig 自动加载已注册")
	_check(pm != null, "PauseMenu 自动加载已注册")
	if ic == null or pm == null:
		_finish()
		return

	_check(ic.call("action_ids").size() >= 13, "操作键位数量足够（%d）" % ic.call("action_ids").size())
	_check(str(ic.call("action_text", "attack")).contains("左键"), "普攻默认绑定鼠标左键")
	_check(str(ic.call("short_hint")).contains("Esc"), "底部提示包含 Esc 菜单")
	_check(pm.has_method("open_menu") and pm.has_method("close_menu"), "暂停菜单有打开/关闭接口")

	ic.set("sandbox", true)
	var err := str(ic.call("rebind", "skill", KEY_T, -1))
	_check(err == "", "战技改到 T 成功")
	_check(str(ic.call("primary_text", "skill")) == "T", "改键后显示 T")
	var err2 := str(ic.call("rebind", "skill", KEY_SPACE, -1))
	_check(err2 != "", "冲突键被拒绝（%s）" % err2)
	var err3 := str(ic.call("rebind", "skill", KEY_ESCAPE, -1))
	_check(err3 != "", "Esc 被保留给菜单")
	_check(ic.rebind("mark", KEY_G, -1) == "" and ic.primary_text("mark") == "G", "标记改为 G 后提示同步")
	_check(ic.rebind("skill", -1, MOUSE_BUTTON_RIGHT) == "" and ic.primary_text("skill") == "右键", "原鼠标键释放")
	_check(ic.rebind("skill",-1,MOUSE_BUTTON_WHEEL_UP) != "" and ic.rebind("bag",-1,MOUSE_BUTTON_WHEEL_DOWN) != "", "滚轮保留给视野缩放")
	_check(ic.rebind("bag", KEY_2, -1) != "" and ic.rebind("dash", KEY_B, -1) != "", "固定建造和精灵键保留")
	ic.call("reset_defaults")
	_check(str(ic.call("primary_text", "skill")) == "E", "恢复默认后战技回到 E")

	pm.call("open_menu")
	_check(bool(paused), "打开菜单会暂停游戏")
	pm.call("_on_settings")
	pm._volume.value = 0
	_check(ic.sound_level == 0, "音量滑块可静音")
	pm._volume.value = 35
	pm.call("_on_rebind", "skill")
	pm.call("_apply_capture", KEY_T, -1)
	_check(str(ic.call("primary_text", "skill")) == "T", "菜单改键路径生效")
	pm.call("_on_reset")
	_check(str(ic.call("primary_text", "skill")) == "E", "菜单恢复默认路径生效")
	_check(ic.sound_level == 35, "恢复键位保留音量设置")
	pm.call("close_menu")
	_check(not bool(paused), "关闭菜单会恢复游戏")
	# 音量试听在当前帧才开始，等播放通道真正结束，避免同一帧启停遗留播放对象。
	var preview: AudioStreamPlayer = root.get_node("Combat")._voices.get("boon")
	if preview and preview.playing:
		await preview.finished
	ic.set("sandbox", false)

	_finish()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("[ OK ] " + msg)
	else:
		_failures.append(msg)
		printerr("[FAIL] " + msg)


func _finish() -> void:
	print("")
	if _failures.is_empty():
		print("[check_controls] PASS：%d 项检查全部通过" % _checks)
		quit(0)
	else:
		printerr("[check_controls] FAIL：%d 项检查中 %d 项未通过" % [_checks, _failures.size()])
		quit(1)
