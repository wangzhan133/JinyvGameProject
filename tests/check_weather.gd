extends SceneTree
## 验证天时、跨图、存档与皇城休息。在图形模式额外检查实际昼夜亮度。
const Clock := preload("res://tools/sky_clock.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var sky: RefCounted = gs.sky
	var visual := root.get_node("Weather")
	gs.guest_inventory = true
	gs._restore({"caught": [], "gold": 25, "home_buildings": [{"id": "farm", "gx": 3, "gy": 4, "crop": "growing"}]})
	_check(sky.minutes == 540 and Clock.time_text(sky.minutes) == "09:00", "旧档平滑起步")
	sky.advance(480)
	_check(sky.minutes == 1260 and Clock.time_text(sky.minutes) == "21:00", "八分钟只过去半天")
	sky.advance(480)
	_check(sky.minutes == 1980 and Clock.time_text(sky.minutes) == "09:00", "十六分钟走完一天")
	sky.remote_minutes = 540.0
	sky.advance(40)
	_check(sky.minutes == 600 and sky.local_minutes == 1980, "联机四十秒走一小时，单机时钟不变")
	sky.remote_minutes = -1.0
	for i in 4:
		var at: float = sky.next_hour(Clock.HOURS[i])
		_check(Clock.period(at) == i, "休息目标时段 %d" % i)
	for slot in Clock.FORECAST.size():
		var start := slot * 180.0 - 30.0
		var a := Clock.conditions(start - 0.001)
		var b := Clock.conditions(start + 0.001)
		_check(a.distance_to(b) < 0.001, "天气连续过渡 %d" % slot)
	_check(Clock.conditions(900).y == 1 and Clock.conditions(540).x == 0, "晴雨分明")
	_check(Clock.sheen(960.,1.)==1. and Clock.sheen(1080.,0.)>0. and Clock.sheen(1140.,0.)==0.,
		"雨停后石面有余光，随后干燥")
	sky.local_minutes = Clock.CYCLE - 3
	sky.advance(2)
	_check(sky.minutes == 0 and sky.next_hour(6) == 360, "跨日循环")
	sky.restore("bad")
	_check(sky.minutes == Clock.START, "异常时间使用默认值")
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	await process_frame
	var guide := current_scene.get_node("PortGuide")
	guide.open("guide")
	await process_frame
	for item in guide._items.get_children():
		if item is Button and item.text == "天时":
			item.pressed.emit()
			break
	var frozen: float = sky.minutes
	for i in 6:
		await process_frame
	_check(paused and guide._page == "sky" and sky.minutes == frozen, "指南打开时暂停")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_4
	event.keycode = KEY_4
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	_check(not paused and sky.minutes == 1320, "按 4 等到夜晚")
	_check(gs.gold == 25 and gs.home_buildings[0].crop == "growing", "没有花费或催熟")
	gs._restore(JSON.parse_string(JSON.stringify(gs._snapshot())))
	_check(sky.minutes == 1320, "存档往返")
	await process_frame
	_check(visual.visible and visual._night > 0.99 and visual._rain > 0.99, "皇城雨夜")
	if DisplayServer.get_name() != "headless":
		var stage := root.get_node("PixelStage")
		var before: Vector3 = stage._scenery.sunlight
		_check(before.z<.2 and visual.sheen>.99, "休息和读档后立即显示雨夜的弱月影")
		sky.remote_minutes = 540.
		await process_frame
		await process_frame
		_check(stage._scenery.sunlight.z>.99 and visual.sheen==0. and visual._night==0.,
			"客机使用房主晴天九点的光影")
		sky.remote_minutes = -1.
		await process_frame
		await process_frame
		_check(stage._scenery.sunlight.distance_to(before)<.01 and visual.sheen>.99,
			"退出房间恢复本地天时和湿地")
		var night := await _brightness()
		sky.local_minutes = 540
		var day := await _brightness()
		_check(day > night + 0.10 and night > 0.07, "实机夜景变暗且仍可辨识")
		sky.local_minutes = 1320
	for zone in ["wild", "home", "arena", "city"]:
		change_scene_to_file("res://scenes/" + zone + ".tscn")
		await scene_changed
		await process_frame
		await process_frame
		_check(sky.minutes >= 1320 and sky.minutes < 1400, "切换场景保留时钟 " + zone)
		_check(visual.visible == (zone != "arena"), "竞技场保留照明 " + zone)
	print("[check_weather] %d / %d %s" % [checks - failures, checks, "PASS" if not failures else "FAIL"])
	quit(1 if failures else 0)


func _brightness() -> float:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var sum := 0.0
	for i in 16:
		for j in 10:
			sum += image.get_pixel(int(image.get_width() * (i + 0.5) / 16.0),
				int(image.get_height() * (j + 0.5) / 10.0)).get_luminance()
	return sum / 160.0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", label)
