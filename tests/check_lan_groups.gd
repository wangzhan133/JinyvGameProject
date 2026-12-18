extends SceneTree
## 同时启动四个 Godot 进程，参数分别为 -- host、-- east、-- west、-- north，端口可选。

var lan: Node
var gs: Node
var music: Node
var role := ""
var failed := false
var need_party := false
var last_report := ""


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
	gs.world_seed=19527 if role=="host" else 771
	root.get_node("Combat").set_volume(0)
	music = root.get_node("Music")
	# 测试配置默认静音。单独打开配乐，校验实际播放通道。
	music.set_volume(30)
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	gs._restore({"caught": [], "pet_index": -1, "gold": 0, "balls": 5, "equipped_weapon": ""})
	if role == "east":
		gs.equipped_weapon = "tide_sword"
	elif role == "west":
		gs.equipped_weapon = "wood_bow"
	elif role == "north":
		gs.equipped_weapon = "twin_lance"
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
	music.set_volume(0)
	await create_timer(0.2, true, false, true).timeout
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
	while true:
		# 任意一端提前退出后，含有旧角色引用的等待条件不能再执行。
		var dropped: bool = need_party and (not lan.active or lan.roster.size()!=4)
		if dropped or Time.get_ticks_msec() > until:
			_check(false, ("队员离开 " if dropped else "超时 ") + label)
			quit(1)
			await process_frame
			return
		if test.call(): break
		await process_frame
	_check(true, label)


const FAR := Vector2(-26624, 41216)
const WAITING_TARGET := FAR+Vector2(120,0) # 标记完成前，先留在长枪普攻范围外。
const COAST := Vector2(-3072,5568)


## 用真实的队伍聊天对齐测试阶段。房主按现实时间限制同一队员每 500 ms 一条，
## 海边的 0.45 秒移动不能作为发言间隔。以收到上一条回显的时刻为准。
func _report(message: String) -> void:
	if not last_report.is_empty():
		await _wait("收到上一条回显并跨过发言间隔",func():
			for item in lan.chat.history:
				if item.sender==role and item.text==last_report:
					return Time.get_ticks_msec()-item.time>=550
			return false)
	lan.send_chat(message)
	last_report = message


func _host() -> void:
	await _wait("主城和后台旷野同时运行",func(): return lan.rooms.size()==2 and lan.rooms.has("wild") and lan.rooms.wild.heroes.size()==3)
	need_party = true
	var room = lan.rooms.wild
	var east: Node = room.heroes[lan.roster.find_key("east")]
	var west: Node = room.heroes[lan.roster.find_key("west")]
	var north: Node = room.heroes[lan.roster.find_key("north")]
	_check(lan.world.heroes.size()==1 and lan.members(current_scene,"monsters").is_empty(),"皇城不出现野外敌人")
	east.position = Vector2(80,80)
	west.position = Vector2(120,130)
	north.position = FAR
	room.scene._refresh(true)
	_check(room.scene.chunks.size()==50,"离得很远的两队各自生成25个区块")
	var target: Node
	var other: Node
	for m in lan.members(room.scene,"monsters"):
		m.set_physics_process(false)
		if m.family_id in ["sandcrab","jelly"]: continue
		if m.position.distance_to(north.position)<720. and not other:
			other = m
		elif m.position.distance_to(east.position)<620. and not target:
			target = m
	_check(target!=null and other!=null and target!=other,"两端均有独立生成的精灵")
	if not (target and other): return
	other.position = WAITING_TARGET
	target.position = east.position+Vector2(76,0)
	target.hp = 1
	var before: float = other.hp
	await _wait("三位客机定位完成",func(): return lan.chat.history.size()==3)
	await _wait("远方队员标记，超出旧地图的坐标依然有效",func(): return room.scene.marked_monster==other)
	_check(gs.marked_monster==null,"城市不共享旷野标记")
	_check(east.weapon_pose.weapon=="tide_sword" and west.weapon_pose.weapon=="wood_bow","短剑和木弓分属各自队员")
	_check(north.weapon_pose.weapon=="twin_lance","远处玩家保留双月长枪")
	target.position = east.position+Vector2(20,0)
	east._attack_at(Vector2.RIGHT)
	_check(target.hp==1,"起手时尚未结算挥砍")
	await _wait("接触后结算",func(): return room.scene.progress==1)
	_check(other.hp==before,"远方的精灵不受本地挥砍影响")
	_check(east.inventory.gold==2 and west.inventory.gold==2 and north.inventory.gold==2,"同世界共享掉落")
	_check(east.inventory.player_skills.xp==12 and west.inventory.player_skills.xp==12 and north.inventory.player_skills.xp==12 and gs.player_skills.xp==0,"野外共享经验，城内玩家无奖励")
	await _wait("客机按键触发箭雨",func(): return west.weapon_pose.action==2 and west.weapon_pose.aim==Vector2.LEFT)
	await _wait("房主只生成五支箭",func(): return lan.members(room.scene,"wave_effects").filter(func(n): return n.get("archer")==west).size()==5)
	_check(lan.members(current_scene,"wave_effects").is_empty(),"主城没有野外投射物")
	other.position = FAR+Vector2(75,0)
	other.hp = 15
	await _wait("远处的客机触发自动攻击并保护标记",func(): return north.locked_enemy==other and other.hp==1)
	_check(north.facing_vec.x>.99,"远方精灵朝向正确")
	await _wait("三人均完成战斗同步",func(): return lan.chat.history.size()==6)
	_check(music._song=="court" and music._voices.court.playing and not music._voices.breakers.playing,
		"房主在皇城不受后台旷野战斗影响")
	north.position = COAST
	room.scene._refresh(true)
	for m in lan.members(room.scene,"monsters"): m.set_physics_process(false)
	await _wait("房主收到客机的向海闪避",func(): return north._dash_cd>0. and north._dash_dir.dot(Vector2.ONE.normalized())<-.98)
	await _wait("岸边持续移动已同步",func(): return lan.chat.history.any(func(msg): return msg.text=="停在沙滩"))
	_check(north.position.distance_to(COAST)<36. and room.scene.land.can_stand(north.position+Vector2(0,8)),"后台房间拦住向海冲刺")
	east.take_damage(10000)
	_check(east.revive_time>0. and west.hp>0. and lan.locations[east.peer_id]=="wild","生存者在场时进入复起")
	west.take_damage(10000)
	await _wait("两人倒下，远端队员继续探索",func(): return lan.chat.history.any(func(msg): return msg.text=="远端存活"))
	north._invuln = 0.
	north.take_damage(10000)
	await _wait("全部力竭后回港并释放旷野",func(): return lan.world.heroes.size()==4 and not lan.rooms.has("wild"))
	await _wait("三个客机完成核对",func(): return lan.chat.history.size()==11)
	need_party = false
	lan.leave()
	_check(lan.rooms.is_empty() and lan.locations.is_empty(),"解散房间释放后台地图")


func _guest() -> void:
	await _wait("加入四人队伍",func(): return lan.active and lan.roster.size()==4)
	need_party = true
	current_scene._do_action("wild",{})
	await _wait("同步三个野外玩家和远处队友",func(): return lan.zone=="wild" and lan.world and lan.world.heroes.size()==3 and lan.world.heroes[lan.roster.find_key("north")].position.distance_to(FAR)<2.)
	_check(not lan.world.heroes.has(1),"房主留在城内")
	_check(gs.sky.minutes>=1320 and gs._snapshot().sky_minutes<1200,"房主授时不覆盖本地时钟")
	_check(gs.world_seed==771 and current_scene.world_seed==19527 and current_scene.chunks.is_empty(),"房主种子生效，客机不重复生成野怪")
	var local: Node = lan.world.heroes[lan.local_id]
	var swordsman: Node = lan.world.heroes[lan.roster.find_key("east")]
	var archer: Node = lan.world.heroes[lan.roster.find_key("west")]
	# 首次收到位置时，旷野仍可能正在生成首屏。等到画面已经提交，且有新的
	# 完整快照到达才向房主报到，避免短暂挥砍落在初始区块生成期间。
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
	var first: int = lan._last_snapshot
	await _wait("首屏后继续收到完整快照",func(): return lan._last_snapshot>first)
	await _report("到达")
	if role=="north":
		var point := WAITING_TARGET
		await _wait("远端目标存在",func(): return get_nodes_in_group("monsters").any(func(m): return m.position.distance_to(point)<2.))
		lan.send_action("mark",point)
		await _wait("标记传回",func(): return gs.marked_monster!=null)
		await _wait("远处自动锁敌，朝向和长枪同步",func(): return local.locked_enemy==gs.marked_monster and local.weapon_pose.action==1 and local.facing_vec.x>.99)
	else:
		await _wait("两人都看见向右挥砍",func(): return swordsman.weapon_pose.action==1 and swordsman.weapon_pose.aim==Vector2.RIGHT)
		_check(swordsman.weapon_pose.weapon=="tide_sword" and archer.weapon_pose.weapon=="wood_bow","各自的武器正确")
		await _wait("奖励和进度同步",func(): return gs.gold==2 and current_scene.progress==1)
		if role=="west":
			archer.external_aim = Vector2.LEFT
			_key(KEY_E,true)
		await _wait("箭雨同步",func(): return archer.weapon_pose.action==2 and archer.weapon_pose.aim==Vector2.LEFT)
		if role=="west": _key(KEY_E,false)
		await _wait("两端收到五箭",func(): return lan.world._replicas._effects.size()==5)
		_check(lan.world._replicas._effects.values().all(func(n): return not n.is_physics_processing()),"客机只回放箭矢")
	await create_timer(.64).timeout
	_check(gs.gold==2 and gs.player_skills.xp==12,"同世界保留经验与金币")
	_check(music._song=="breakers" and music._voices.breakers.playing and music._voices.breakers.volume_linear > 0.,
		"客机收到同图结算后切入战斗曲")
	if role!="north":
		_check(swordsman.weapon_pose.action==0 and swordsman.anim.visible,"恢复持剑待机")
		_check(archer.weapon_pose.action==0 and archer.anim.visible,"恢复持弓待机")
	await _report("已收到")
	if role=="north":
		await _wait("抵达海边",func(): return local.position.distance_to(COAST)<2.)
		_key(KEY_W,true)
		_key(KEY_SPACE,true)
		await create_timer(.45).timeout
		_key(KEY_SPACE,false)
		_key(KEY_W,false)
		_check(local.position.distance_to(COAST)<36. and current_scene.land.can_stand(local.position+Vector2(0,8)),"客机的冲刺与步行停在岸上")
		await _report("停在沙滩")
		await _wait("队员力竭，最后一位探险者仍在远处",func(): return swordsman.revive_time>0. and archer.revive_time>0. and local.hp>0.)
		await _report("远端存活")
	await _wait("全员返回皇城",func(): return lan.at_port() and lan.world and lan.world.heroes.size()==4)
	await _wait("回城恢复皇城曲",func(): return music._song=="court" and music._voices.court.playing)
	_check(gs.marked_monster==null and gs.gold==2,"回港清除标记并保留奖励")
	need_party = false
	await _report("核对完成")
	await _wait("房主解散后回到单人",func(): return not lan.active and lan.at_port())


func _key(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
