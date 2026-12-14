extends SceneTree
## 验证实际角色、行囊与攻击命中帧，测试进度只在内存中保存。

var gs: Node
var hero: Node
var pose: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.guest_inventory = true
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	_save_compatibility()
	await _outfit()
	change_scene_to_file("res://scenes/forest.tscn")
	await scene_changed
	hero = current_scene.get_node("Player")
	pose = hero.weapon_pose
	hero.set_physics_process(false)
	for m in get_nodes_in_group("monsters"):
		m.set_physics_process(false)
		m.position = hero.position + Vector2(250, 250)
	_melee()
	_bow()
	_interruptions()
	_controls()
	await process_frame
	print("[check_weapons] %d / %d %s" % [checks - failures, checks, "PASS" if failures == 0 else "FAIL"])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] " + label)


func _save_compatibility() -> void:
	gs._restore({"caught": []})
	_check(gs.equipped_weapon == "wood_bow", "旧档缺少字段时默认木弓")
	for w in ["", "none", "obsolete"]:
		gs._restore({"caught": [], "equipped_weapon": w})
		_check(gs.equipped_weapon == "none", "徒手或未知武器不会显示木弓")
	_check(not gs.toggle_weapon("reef_helm"), "拒绝将其他装备当作武器")
	_check(not gs._valid_save({"caught": [], "equipped_weapon": []}), "拒绝损坏的武器字段")
	for w in ["none", "tide_sword", "wood_bow"]:
		gs.equipped_weapon = w
		var snapshot: Dictionary = JSON.parse_string(JSON.stringify(gs._snapshot()))
		gs.equipped_weapon = "none"
		gs._restore(snapshot)
		_check(gs._valid_save(snapshot) and gs.equipped_weapon == w, "武器存档往返 " + w)


func _outfit() -> void:
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	hero = current_scene.get_node("Player")
	pose = hero.weapon_pose
	hero._attack_at(Vector2.UP)
	_check(pose.action == pose.IDLE, "港内只展示武器")
	for direction in 8:
		hero._last_dir = direction
		hero.anim.play("walk_" + hero.DIR_NAMES[direction])
		for col in 4:
			hero.anim.frame = col
			hero._face_direction()
			var hand: Vector2 = pose._hand(direction, col)
			var forward := Vector2.from_angle(pose._rest_angle(hand))
			_check(pose._dir == direction and pose._column == col and hand.x * forward.x > 0,
				"步行握点与内侧弓弦 %d/%d" % [direction, col])
	var bag := current_scene.get_node("Bag")
	_key(KEY_TAB, true)
	_key(KEY_TAB, false)
	await process_frame
	_check(bag._cells.has("wood_bow") and bag._cells.has("tide_sword") and not bag._cells.has("reef_mail"),
		"两把初始武器均可切换，未获得的护甲依然隐藏")
	for w in ["tide_sword", "none", "wood_bow"]:
		if w != "none":
			bag._cells[w].pressed.emit()
		bag._equip_button.pressed.emit()
		await process_frame
		var previews: Array = bag._profile.get_children().filter(func(item):
			return item.visible and item.get_script() == pose.get_script())
		_check(gs.equipped_weapon == w and pose.weapon == w and previews.size() == 1 and previews[0].weapon == w,
			"行囊穿戴、角色与预览一致 " + w)
	gs._save_blocked = true
	gs.guest_inventory = false
	_check(not gs.toggle_weapon("tide_sword") and pose.weapon == "wood_bow", "保存失败后模型回滚")
	gs.guest_inventory = true
	gs._save_blocked = false
	bag._escape()


func _melee() -> void:
	gs.equipped_weapon = "tide_sword"
	var front := get_nodes_in_group("monsters")[0]
	var rear := get_nodes_in_group("monsters")[1]
	front.position = hero.position + Vector2(22, 0)
	rear.position = hero.position - Vector2(22, 0)
	for m in [front, rear]:
		m.hp = 1000
		m.max_hp = 1000
	hero._attack_at(Vector2.RIGHT)
	_check(not hero.anim.visible and pose.action == pose.BASIC and hero._last_dir == 2,
		"挥剑转向攻击方向，原待机图层隐藏")
	hero.external_aim = Vector2.LEFT
	hero._advance_attack(pose.contact_time() - 0.001)
	_check(front.hp == 1000 and rear.hp == 1000, "抬剑前摇不扣血")
	hero._advance_attack(0.002)
	_check(front.hp == 975 and rear.hp == 1000, "命中帧按起手方向结算")
	hero._advance_attack(0.5)
	_check(front.hp == 975 and hero.anim.visible and pose.action == pose.IDLE, "收剑恢复待机且不重复命中")
	hero._use_skill()
	hero._advance_attack(1)
	_check(front.hp == 945 and rear.hp == 970, "跨过整段回旋斩仍只命中每个目标一次")
	gs.equipped_weapon = "none"
	hero._attack_at(Vector2.RIGHT)
	hero._advance_attack(1)
	_check(front.hp == 920 and pose.weapon == "none" and _arrows().is_empty(), "徒手保留原近战判定")


func _arrows() -> Array:
	return get_nodes_in_group("wave_effects").filter(func(n): return n.get("archer") == hero)


func _bow() -> void:
	gs.equipped_weapon = "wood_bow"
	hero._attack_at(Vector2.UP)
	hero._advance_attack(pose.contact_time() - 0.001)
	_check(_arrows().is_empty() and pose.aim == Vector2.UP, "拉弓期间没有提前发射")
	hero._advance_attack(0.002)
	var arrows := _arrows()
	_check(arrows.size() == 1 and arrows[0].dir == Vector2.UP and arrows[0].damage == 18,
		"松弦时发射一支箭")
	hero._advance_attack(1)
	hero._use_skill(Vector2.DOWN)
	hero._advance_attack(0.17)
	_check(_arrows().size() == 1 and pose.action == pose.SPECIAL, "箭雨有独立蓄力动作")
	hero._advance_attack(0.6)
	arrows = _arrows()
	_check(arrows.size() == 6 and arrows[3].dir == Vector2.DOWN and arrows[5].damage == 12,
		"五箭分别飞向锁定方向两侧")
	for arrow in arrows:
		arrow.free()


func _interruptions() -> void:
	hero._use_skill()
	hero._advance_attack(0.06)
	hero.try_dash(Vector2.UP)
	hero._advance_attack(1)
	_check(hero._skill_cd == 0 and hero.anim.visible and _arrows().is_empty(), "闪避取消未释放的战技并退还冷却")
	hero._dash_t = 0
	hero._attack_at(Vector2.UP)
	hero.peaceful = true
	hero._advance_attack(1)
	_check(pose.action == pose.IDLE and _arrows().is_empty(), "波次结束时清除未发射的箭")
	hero.peaceful = false
	hero._attack_at(Vector2.UP)
	gs.equipped_weapon = "tide_sword"
	hero._advance_attack(1)
	_check(pose.action == pose.IDLE and pose.weapon == "tide_sword" and _arrows().is_empty(), "切换武器不遗留旧动作")


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _controls() -> void:
	hero._attack_cd = 0
	hero._skill_cd = 0
	hero.external_aim = Vector2.UP
	_key(KEY_J, true)
	hero._physics_process(0.01)
	_check(pose.action == pose.BASIC and hero._attack_cd == 0.4, "按住普攻按原间隔挥剑")
	_key(KEY_E, true)
	hero._physics_process(0.02)
	_key(KEY_E, false)
	hero.external_aim = Vector2.DOWN
	hero._physics_process(0.34)
	_check(pose.action == pose.SPECIAL and pose.aim == Vector2.UP, "普攻中按战技会保留按下时的瞄准方向")
	_key(KEY_J, false)
	hero._advance_attack(1)
	_check(pose.action == pose.IDLE and hero._skill_cd > 0, "战技结束进入冷却")
