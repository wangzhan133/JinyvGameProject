extends SceneTree
## M1 战斗自检（headless）：
##   godot --headless --path "F:\Game porject\whale_realm" --script res://tests/check_combat.gd
## 全部通过 -> 退出码 0；任一失败 -> 打印 [FAIL] 并退出码 1。

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	print("=== check_combat.gd | Godot %s | headless 自检 ===" % Engine.get_version_info()["string"])
	await process_frame

	_check(ProjectSettings.has_setting("autoload/Combat"), "Combat 自动加载已注册")
	_check(load("res://tools/combat/combat.gd") != null, "战斗反馈脚本可加载")
	_check(load("res://tools/combat/telegraph.gd") != null, "预警脚本可加载")

	var scene: Node = load("res://scenes/plain.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var player := scene.get_node_or_null("Player")
	var pet := scene.get_node_or_null("Pet")
	_check(player != null, "平原场景有 Player")
	_check(pet != null, "平原场景有 Pet")
	if player == null:
		_finish()
		return

	_check(player.has_method("try_dash"), "玩家有闪避方法")
	_check(player.has_method("_use_skill"), "玩家有战技方法")
	_check(player.has_method("add_tide"), "玩家有涨潮方法")
	_check(float(player.get("max_hp")) > 0.0, "玩家有生命值")
	_check(float(player.get("tide")) == 0.0, "初始潮汐为 0")

	var monsters := get_nodes_in_group("monsters")
	_check(monsters.size() > 0, "平原刷出了怪（实际 %d 只）" % monsters.size())
	if monsters.size() > 0:
		var m: Node = monsters[0]
		_check(m.has_method("take_hit"), "怪有受击方法")
		_check(m.has_method("_resolve_attack"), "怪有出手结算")
		var hp0 := float(m.get("hp"))
		m.call("take_hit", 5.0, player.position)
		_check(float(m.get("hp")) < hp0, "怪物受击后掉血")

	var pet_max := float(pet.get("max_hp")) if pet else 0.0
	_check(pet_max > 0.0, "宠物有生命值（实际 %.0f）" % pet_max)

	player.call("try_dash", Vector2.RIGHT)
	_check(float(player.get("_dash_t")) > 0.0, "闪避进入位移状态")
	_check(bool(player.call("is_dodging")), "闪避中带无敌判定")

	player.set("external_aim", Vector2.LEFT)
	_check(player.call("_aim_dir") == Vector2.LEFT, "攻击/技能方向读取瞄准方向")
	player.set("external_aim", Vector2.INF)

	player.call("add_tide", 60.0)
	_check(float(player.get("tide")) >= 60.0, "潮汐值可累积")
	player.call("add_tide", 60.0)
	_check(float(player.get("flood_t")) > 0.0, "潮汐满触发涨潮")

	var hud := scene.get_node_or_null("HUD")
	_check(hud != null, "场景挂上了 HUD")

	scene.queue_free()
	await process_frame
	Engine.time_scale = 1.0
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
		print("[check_combat] PASS：%d 项检查全部通过" % _checks)
		quit(0)
	else:
		printerr("[check_combat] FAIL：%d 项检查中 %d 项未通过" % [_checks, _failures.size()])
		quit(1)
