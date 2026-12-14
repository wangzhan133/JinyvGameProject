extends SceneTree
## 五族精灵战斗风格自检：
##   godot --headless --path "F:\Game porject\whale_realm" --script res://tests/check_pet_styles.gd

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	print("=== check_pet_styles.gd | Godot %s | headless 自检 ===" % Engine.get_version_info()["string"])
	await process_frame

	for id in ["water_bolt", "tide_surge", "claw", "flame_dash", "rock_wall", "taunt", "earth_spikes", "seed_shot", "spore_trap"]:
		_check(not SkillData.get_skill(id).is_empty(), "技能表有 %s" % id)

	var scene: Node = load("res://scenes/plain.tscn").instantiate()
	scene.encounter_seed = 101
	root.add_child(scene)
	await process_frame
	await physics_frame

	var gs := root.get_node_or_null("GameState")
	var player := scene.get_node_or_null("Player")
	var pet := scene.get_node_or_null("Pet")
	_check(gs != null and player != null and pet != null, "场景有 GameState / Player / Pet")
	if gs == null or player == null or pet == null:
		_finish()
		return
	gs.sandbox = true

	var cases := [
		["watercat", "kite", "风筝炮台"],
		["emberfox", "dive", "突进刺客"],
		["rock", "tank", "嘲讽坦克"],
		["treant", "siege", "阵地控制"],
		["grass", "trapper", "孢子陷阱"],
	]
	for c in cases:
		gs.pet_inst = PetData.make_instance(str(c[0]), 0, 5, "guzhi")
		await process_frame
		await physics_frame
		await physics_frame
		_check(str(pet.get("style")) == str(c[1]), "%s 风格 = %s" % [c[0], c[1]])
		_check(str(pet.get("role")) == str(c[2]), "%s 定位 = %s" % [c[0], c[2]])
		var ids: Array = pet.get("skill_ids")
		_check(ids.size() > 0, "%s 有技能" % c[0])

	var monsters := get_nodes_in_group("monsters")
	_check(monsters.size() > 0, "场景有怪")
	if monsters.size() > 0:
		var m: Node = monsters[0]
		m.apply_status("wet", 5.0)
		_check(bool(m.has_status("wet")), "湿润状态可施加")
		m.apply_status("armor_break", 5.0)
		var hp0 := float(m.hp)
		m.take_hit(10.0, player.position)
		_check(hp0 - float(m.hp) >= 11.0, "破甲后伤害提高（实际 %.1f）" % (hp0 - float(m.hp)))

		m.set_taunt(pet, 3.0)
		_check(float(m.taunt_t) > 0.0, "嘲讽计时生效")
		_check(m.call("_get_target") == pet, "嘲讽后目标变成宠物")

	gs.pet_inst = PetData.make_instance("watercat", 0, 5, "guzhi")
	await process_frame
	await physics_frame
	_check(str(pet.get("style")) == "kite", "切回水滴猫是风筝风格")

	# 随机遭遇中的野怪会分散火力，单体伤害检查只保留测试目标。
	for other in monsters:
		if is_instance_valid(other):
			other.queue_free()
	await process_frame
	player.set("pet_cmd", 1)
	for c in cases:
		await _style_damage(scene, player, pet, str(c[0]), str(c[2]))

	var hp_before := float(player.hp)
	player.set("_invuln", 0.0)
	player.add_shield(20.0, 5.0)
	player.take_damage(10.0)
	_check(float(player.hp) == hp_before, "护盾吸收伤害，血量不变")
	_check(float(player.shield) < 20.0, "护盾被消耗")

	_check(load("res://tools/skills/water_bolt.gd") != null, "水弹脚本可加载")

	scene.queue_free()
	await process_frame
	Engine.time_scale = 1.0
	if gs:
		gs.sandbox = false
	_finish()


func _style_damage(scene: Node, player: Node, pet: Node, family: String, label: String) -> void:
	var gs := root.get_node_or_null("GameState")
	if gs:
		gs.pet_inst = PetData.make_instance(family, 0, 5, "guzhi")
	await process_frame
	await physics_frame
	await physics_frame
	var m: Node = scene.call("_make_monster", pet.position + Vector2(55, 0), 4)
	scene.add_child(m)
	m.set("speed", 0.0)
	m.set("atk", 0.0)
	m.set("hp", m.get("max_hp"))
	pet.set("position", m.position + Vector2(-55, 0))
	pet.set("_skill_cd", 0.0)
	pet.set("_atk_cd", 0.0)
	player.set("position", pet.position + Vector2(-40, 0))
	player.set("pet_cmd", 1)
	var hp0 := float(m.get("hp"))
	for i in 150:
		await physics_frame
		if not is_instance_valid(m):
			break
	var hp1 := float(m.get("hp")) if is_instance_valid(m) else 0.0
	_check(hp1 < hp0 - 1.0, "%s 风格能造成伤害（%.0f）" % [label, hp0 - hp1])
	if is_instance_valid(m):
		m.queue_free()
	await process_frame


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
		print("[check_pet_styles] PASS：%d 项检查全部通过" % _checks)
		quit(0)
	else:
		printerr("[check_pet_styles] FAIL：%d 项检查中 %d 项未通过" % [_checks, _failures.size()])
		quit(1)
