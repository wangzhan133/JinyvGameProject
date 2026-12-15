extends SceneTree
## 用编辑器的 --main-pack 加载实际交付的 Windows 程序。测试脚本从工程目录外部指定。

var _gs: Node
var _failures := 0
var _checks := 0


func _initialize() -> void:
	await process_frame
	if not FileAccess.file_exists("res://project.binary") or FileAccess.file_exists("res://project.godot"):
		printerr("[FAIL] 请在独立的构建目录通过 --main-pack 加载导出程序，详见 README。")
		quit(1)
		return
	create_timer(45.0, true, false, true).timeout.connect(_timeout)
	_gs = root.get_node("GameState")
	_gs.guest_inventory = true
	_gs.sandbox = true
	var controls := root.get_node("InputConfig")
	controls.sandbox = true
	controls.reset_defaults()
	_gs._restore({"caught": [], "gold": 100, "trial_records": {"calm": {"wins": 1}},
		"hunts_unlocked": true, "reef_materials": {"jelly": 1, "sandcrab": 1}})
	_check(not FileAccess.file_exists("res://tests/check_release.gd"), "测试脚本位于导出包外")
	for source in ["pets", "skills", "natures"]:
		var path := "res://data/%s.json" % source
		_check(JSON.parse_string(FileAccess.get_file_as_string(path)) is Dictionary, "读取数据表 " + source)
	for family in PetData.families():
		var sheet := "res://assets/companion_walk/%s.png" % family.id
		_check(load(sheet) is Texture2D, "行走图集 " + family.id)
	for id in ["court", "bridges", "ginkgo", "kites", "breakers", "triumph"]:
		var music := load("res://assets/music/%s.ogg" % id) as AudioStreamOggVorbis
		_check(music != null and music.get_length() > 7.0, "配乐 " + id)
	for resource in ["assets/palace/capital.png", "assets/tide/reef.png", "assets/tide/riverbank.png", "tools/riverbank.gdshader",
			"assets/tide/wood_bow.png", "assets/tide/tide_sword.png", "tools/combat/weapon_pose.gd",
			"assets/tide/whale_spirit.png", "assets/sound/whale.wav",
			"assets/tide/satchel.png", "assets/tide/harbor_dawn.png"]:
		_check(load("res://" + resource) != null, "加载 " + resource)
	for area in ["city", "plain", "forest", "home", "arena"]:
		if change_scene_to_file("res://scenes/%s.tscn" % area) != OK:
			_check(false, "加载场景 " + area)
			continue
		await scene_changed
		await physics_frame
		_check(current_scene.has_node("Player"), "进入 " + area)
		match area:
			"city":
				_check_harbor()
			"plain", "forest":
				_check_field(area)
			"home":
				_check_farm()
			"arena":
				current_scene._start_wave()
				current_scene.hero.take_damage(2000)
				current_scene.ui._report()
				_check(current_scene.wave_log.size() == 1 and paused, "竞技场结算与战报")
				_press(KEY_ESCAPE)
				_press(KEY_M)
				await scene_changed
				_check(not paused and current_scene.name == "City", "回港恢复操作")
	print("[check_release] %d / %d %s" % [_checks - _failures, _checks, "PASS" if not _failures else "FAIL"])
	quit(1 if _failures else 0)


func _check_harbor() -> void:
	_press(KEY_M)
	var guide := current_scene.get_node("PortGuide")
	_check(_gs.active_panel == guide, "港口指南")
	guide.open("smith", true)
	guide._forge_mail()
	guide._wear_mail()
	_check(_gs.equipped_armor == "reef_mail" and _gs.material_count("jelly") == 0
		and _gs.material_count("sandcrab") == 0, "潮鳞甲材料消耗与穿戴")
	guide.open("charms", true)
	guide._forge("calm")
	guide._wear("calm")
	_check(_gs.equipped_charm == "calm" and _gs.gold == 40, "饰品打造与穿戴")
	_press(KEY_M)
	_gs.player_skills.gain(36)
	_press(KEY_TAB)
	var bag := current_scene.get_node("Bag")
	_check(_gs.active_panel == bag and bag._cells.has("reef_mail") and not bag._cells.has("reef_helm")
		and not bag._cells.has("jelly"), "物品栏仅显示已获得的物品")
	bag._skills.pressed.emit()
	var tree = bag._tree_page
	tree._nodes.guard[0].pressed.emit()
	tree._learn_button.pressed.emit()
	_check(_gs.player_skills.points == 0 and current_scene.get_node("Player").max_hp == 103, "技能树学习磐礁")
	_press(KEY_ESCAPE)


func _check_field(area: String) -> void:
	_check(current_scene.get_node("Player").max_hp == 103, "切图保留玩家技能 " + area)
	var families := {}
	for monster in get_nodes_in_group("monsters"):
		families[monster.family_id] = true
		monster.retire()
	for family in ["jelly", "sandcrab"]:
		_check(families.has(family) == (area == "plain"), "河滩栖息地 %s / %s" % [area, family])
	_press(KEY_F)
	_check(current_scene.hunt_started and current_scene.monsters_left == 1, "精英追猎 " + area)


func _check_farm() -> void:
	current_scene._select(4)
	current_scene._place(Vector2i(5, 5))
	_press(KEY_B)
	_press(KEY_TAB)
	_check(_gs.active_panel == current_scene.get_node("Bag"), "家园行囊")
	_press(KEY_TAB)
	current_scene._manage.pressed.emit()
	var menu := current_scene.get_node("FarmMenu")
	menu._sow()
	_gs.complete_outing(0, 0, "")
	menu._harvest()
	_check(_gs.gold == 32 and _gs.dewfruit == 1, "家园播种与收获")
	_press(KEY_ESCAPE)


func _press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] ", label)


func _timeout() -> void:
	printerr("[FAIL] 导出包测试超时")
	quit(1)
