extends SceneTree
## 同时启动四个 Godot 进程，参数分别为 -- host、-- east、-- west、-- north，端口可选。

var lan: Node
var gs: Node
var role := ""
var failed := false


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["host", "east", "west", "north"]:
		quit(2)
		return
	role = args[0]
	var port := int(args[1]) if args.size() > 1 else 24981
	lan = root.get_node("Lan")
	gs = root.get_node("GameState")
	gs.guest_inventory = true
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	gs._restore({"caught": [], "pet_index": -1, "gold": 0, "balls": 5, "equipped_weapon": ""})
	if role == "east":
		gs.equipped_weapon = "tide_sword"
	elif role == "west":
		gs.equipped_weapon = "wood_bow"
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	if role == "host":
		gs.sky.local_minutes = 1320.0
		lan.host(role, port)
		await _host()
	else:
		lan.join(role, "127.0.0.1", port)
		await _guest()
	lan.leave()
	if role != "host":
		_check(gs.sky.remote_minutes < 0 and gs.sky.minutes < 1200, "离开房间恢复单机时钟")
	await process_frame
	await process_frame
	print("[check_lan_groups %s] %s" % [role, "FAIL" if failed else "PASS"])
	quit(1 if failed else 0)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("[OK][%s] %s" % [role, label])
	else:
		failed = true
		printerr("[FAIL][%s] %s" % [role, label])


func _wait(label: String, test: Callable) -> void:
	var until := Time.get_ticks_msec() + 12000
	while not test.call():
		if Time.get_ticks_msec() > until:
			_check(false, "超时 " + label)
			quit(1)
			await process_frame
			return
		await process_frame
	_check(true, label)


func _host() -> void:
	await _wait("三张图同时活动", func(): return lan.rooms.size() == 3 and lan.rooms.plain.heroes.size() == 2 and lan.rooms.forest.heroes.size() == 1)
	var coast = lan.rooms.plain
	var woods = lan.rooms.forest
	var east: Node = coast.heroes[lan.roster.find_key("east")]
	var west: Node = coast.heroes[lan.roster.find_key("west")]
	var north: Node = woods.heroes.values().front()
	for monster in get_nodes_in_group("monsters"):
		monster.set_physics_process(false)
	_check(lan.world.heroes.size() == 1 and lan.members(current_scene, "monsters").is_empty(), "港口看不到野外敌人")
	await _wait("平原两位队员同步标记，树林独立标记", func(): return coast.scene.marked_monster != null and woods.scene.marked_monster != null and lan.chat.history.size() == 3)
	var target: Node = coast.scene.marked_monster
	var other: Node = woods.scene.marked_monster
	_check(target != other and gs.marked_monster == null, "分图共享标记")
	var before: float = other.hp
	north.position = east.position
	other.position = east.position + Vector2(20, 0)
	target.position = other.position
	target.hp = 1
	_check(east.weapon_pose.weapon == "tide_sword" and west.weapon_pose.weapon == "wood_bow", "后台地图分别持有短剑和木弓")
	east._attack_at(Vector2.RIGHT)
	_check(target.hp == 1, "起手时尚未结算挥砍")
	await _wait("剑刃接触目标后结算", func(): return coast.scene.monsters_left == 5)
	_check(other.hp == before and woods.scene.monsters_left == 6, "重叠坐标的树林目标免受平原近战")
	_check(coast.scene.monsters_left == 5 and east.inventory.gold == 2 and west.inventory.gold == 2,
		"同一后台地图共享掉落")
	_check(east.inventory.player_skills.xp == 12 and west.inventory.player_skills.xp == 12
		and north.inventory.player_skills.xp == 0 and gs.player_skills.xp == 0, "击败经验仅发给平原两位队员")
	_check(gs.gold == 0 and north.inventory.gold == 0, "港口和树林均未获得平原奖励")
	await _wait("客机按键触发箭雨", func(): return west.weapon_pose.action == 2 and west.weapon_pose.aim == Vector2.LEFT)
	await _wait("房主只生成五支箭", func(): return lan.members(coast.scene, "wave_effects").filter(func(n): return n.get("archer") == west).size() == 5)
	_check(lan.members(woods.scene, "wave_effects").is_empty(), "箭雨不进入另一张地图")
	await _wait("同图双方都已收到奖励", func(): return lan.chat.history.size() == 5)
	_check(root.get_node("Music")._song == "court", "房主在皇城听不到后台地图的战斗曲")
	east.take_damage(10000)
	_check(east.revive_time > 0 and west.hp > 0 and lan.locations[east.peer_id] == "plain", "同图仍有存活队友时开始复起计时")
	west.take_damage(10000)
	await _wait("平原全员力竭单独回港", func(): return lan.world.heroes.size() == 3 and not lan.rooms.has("plain"))
	_check(lan.rooms.forest == woods and woods.scene.marked_monster == other and north.hp == north.max_hp, "异图团灭不重置树林")
	await _wait("三个客机完成核对", func(): return lan.chat.history.size() == 8)
	lan.leave()
	_check(lan.rooms.is_empty() and lan.locations.is_empty(), "解散房间释放后台地图")


func _guest() -> void:
	await _wait("加入四人队伍", func(): return lan.active and lan.roster.size() == 4)
	var area := "forest" if role == "north" else "plain"
	current_scene._do_action(area, {})
	var count := 1 if role == "north" else 2
	await _wait("仅加载同图队员和野怪", func(): return lan.zone == area and lan.world and lan.world.heroes.size() == count and get_nodes_in_group("monsters").size() == 6)
	_check(not lan.world.heroes.has(1), "房主在港内不出现在野外")
	_check(gs.sky.minutes >= 1320 and gs._snapshot().sky_minutes < 1200, "异图同步房主夜晚且不覆盖单机时钟")
	if role != "west":
		lan.send_action("mark", get_nodes_in_group("monsters")[0].position)
	await _wait("本图标记可见", func(): return gs.marked_monster != null)
	lan.send_chat("已标记")
	if role != "north":
		var swordsman = lan.world.heroes[lan.roster.find_key("east")]
		var archer = lan.world.heroes[lan.roster.find_key("west")]
		await _wait("平原两端都看见向右挥砍", func(): return swordsman.weapon_pose.action == 1 and swordsman.weapon_pose.aim == Vector2.RIGHT)
		_check(swordsman.weapon_pose.weapon == "tide_sword" and archer.weapon_pose.weapon == "wood_bow", "两位队员各自的武器和外观正确")
		await _wait("击败与奖励同步", func(): return gs.gold == 2 and current_scene.monsters_left == 5)
		if role == "west":
			archer.external_aim = Vector2.LEFT
			_skill_key(true)
		await _wait("两端都看到队友向左拉弓", func(): return archer.weapon_pose.action == 2 and archer.weapon_pose.aim == Vector2.LEFT)
		if role == "west":
			_skill_key(false)
		await _wait("两端收到箭雨", func(): return lan.world._replicas._effects.size() == 5)
		_check(lan.world._replicas._effects.values().all(func(n): return not n.is_physics_processing()), "客机箭矢只播放动画")
		await create_timer(0.5).timeout
		_check(root.get_node("Music")._song == "breakers", "同图队员一击击败目标，客机也切入战斗曲")
		_check(swordsman.weapon_pose.action == 0 and swordsman.anim.visible, "收招恢复持剑待机")
		_check(archer.weapon_pose.action == 0 and archer.anim.visible, "松弦恢复持弓待机")
		lan.send_chat("已收到")
	await _wait("仅平原队伍回港", func(): return lan.locations.values().count("city") == 3 and lan.world and lan.world.heroes.size() == (1 if role == "north" else 3))
	if role == "north":
		_check(lan.zone == "forest" and current_scene.monsters_left == 6 and gs.gold == 0 and gs.player_skills.xp == 0, "树林单独继续")
	else:
		_check(lan.at_port() and gs.gold == 2 and gs.player_skills.xp == 12 and gs.marked_monster == null, "平原已回港，保留奖励并清空标记")
	await create_timer(0.6).timeout
	if role != "north":
		_check(root.get_node("Music")._song == "court", "队伍回城恢复皇城曲")
	lan.send_chat("核对完成")
	await _wait("异图解散后恢复单人港口", func(): return not lan.active and lan.at_port())


func _skill_key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.physical_keycode = KEY_E
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
