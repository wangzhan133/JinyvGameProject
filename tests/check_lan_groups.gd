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
	gs._restore({"caught": [], "pet_index": -1, "gold": 0, "balls": 5, "equipped_weapon": ""})
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	if role == "host":
		lan.host(role, port)
		await _host()
	else:
		lan.join(role, "127.0.0.1", port)
		await _guest()
	lan.leave()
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
	east._attack_at(Vector2.RIGHT)
	_check(other.hp == before and woods.scene.monsters_left == 6, "重叠坐标的树林目标免受平原近战")
	_check(coast.scene.monsters_left == 5 and east.inventory.gold == 2 and west.inventory.gold == 2,
		"同一后台地图共享掉落")
	_check(east.inventory.player_skills.xp == 12 and west.inventory.player_skills.xp == 12
		and north.inventory.player_skills.xp == 0 and gs.player_skills.xp == 0, "击败经验仅发给平原两位队员")
	_check(gs.gold == 0 and north.inventory.gold == 0, "港口和树林均未获得平原奖励")
	await _wait("同图双方都已收到奖励", func(): return lan.chat.history.size() == 5)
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
	if role != "west":
		lan.send_action("mark", get_nodes_in_group("monsters")[0].position)
	await _wait("本图标记可见", func(): return gs.marked_monster != null)
	lan.send_chat("已标记")
	if role != "north":
		await _wait("击败与奖励同步", func(): return gs.gold == 2 and current_scene.monsters_left == 5)
		await create_timer(0.6).timeout
		lan.send_chat("已收到")
	await _wait("仅平原队伍回港", func(): return lan.locations.values().count("city") == 3 and lan.world and lan.world.heroes.size() == (1 if role == "north" else 3))
	if role == "north":
		_check(lan.zone == "forest" and current_scene.monsters_left == 6 and gs.gold == 0 and gs.player_skills.xp == 0, "树林单独继续")
	else:
		_check(lan.at_port() and gs.gold == 2 and gs.player_skills.xp == 12 and gs.marked_monster == null, "平原已回港，保留奖励并清空标记")
	await create_timer(0.6).timeout
	lan.send_chat("核对完成")
	await _wait("异图解散后恢复单人港口", func(): return not lan.active and lan.at_port())
