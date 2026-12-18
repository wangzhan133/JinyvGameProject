extends SceneTree
## 使用实际身体缓存、镜头和攻击时钟，核对静态帧、步态、连段和中断。
const Art := preload("res://tools/tide_art.gd")
const Stride := Art.Stride
var passed := 0
var failed := 0
var player: Node
var gear: Node


func _check(value: bool, name: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", name)


func _initialize() -> void:
	await process_frame
	gear = root.get_node("GameState")
	gear.guest_inventory = true
	gear.sandbox = true
	gear._restore({"caught": [], "equipped_weapon": "tide_sword"})
	root.get_node("InputConfig").sound_level = 0
	_art()
	_transitions()
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	player = current_scene.get_node("Player")
	player.set_physics_process(false)
	for enemy in get_nodes_in_group("monsters"):
		enemy.set_physics_process(false)
		enemy.position += Vector2(1200, 0)
	_body()
	_lance()
	_combo()
	_reactions()
	await process_frame
	print("[check_traveler] %d / %d %s" % [passed, passed + failed, "PASS" if failed == 0 else "FAIL"])
	quit(0 if failed == 0 else 1)


func _art() -> void:
	var bank := Art.hero_frames()
	for i in 8:
		var dir: String = Art.DIRECTIONS[i]
		for clip in Stride.CLIPS:
			var name: String = clip + "_" + dir
			_check(bank.get_frame_count(name) == Stride.CLIPS[clip].size(), "帧数 " + name)
			_check(bank.get_animation_loop(name) == (clip in Stride.LOOP), "循环 " + name)
			var linked := true
			for f in bank.get_frame_count(name):
				var col := Stride.column(name, f)
				var row := mini(i, 8 - i)
				linked = linked and bank.get_frame_texture(name, f) == Art.hero_frame(row, col)
				linked = linked and not is_zero_approx(Art.Traveler.hand(row, col).x)
			_check(linked, "动作和握点同帧 " + name)
		var still := bank.get_frame_texture("idle_" + dir, 0).get_image()
		var box := still.get_used_rect()
		_check(still.get_size() == Art.Traveler.SIZE and box.size.y >= 78 and abs(box.end.y - 104) <= 2,
			"站姿比例、脚底锚点 " + dir)
		_check(still.get_data() != bank.get_frame_texture("idle_" + dir, 8).get_image().get_data(),
			"呼吸画格 " + dir)


func _transitions() -> void:
	var gait := Stride.new()
	gait.step(.01, Vector2.RIGHT, false)
	gait.step(.2, Vector2.RIGHT, false)
	_check(gait.step(.7, Vector2.RIGHT, false) == "launch", "步行加速进入低重心起跑")
	_check(gait.step(.14, Vector2.RIGHT, false) == "run", "起跑衔接六帧跑步")
	gait = Stride.new()
	_check(gait.step(.01, Vector2.RIGHT, false) == "start", "两帧起步")
	_check(gait.step(.18, Vector2.RIGHT, false) == "walk", "起步后步行")
	_check(gait.step(.01, Vector2.ZERO, false) == "stop", "松键收步")
	_check(gait.step(.25, Vector2.ZERO, false) == "idle", "收步后呼吸")
	gait.step(.01, Vector2.RIGHT, false)
	_check(gait.step(.92, Vector2.RIGHT, false) == "run", "持续移动进入奔跑")
	_check(gait.step(.01, Vector2.LEFT, false) == "turn", "反向先转身")
	_check(gait.step(.32, Vector2.LEFT, false) == "run", "转身后继续奔跑")
	_check(gait.step(.01, Vector2.ZERO, false) == "brake", "奔跑松键急停")
	_check(gait.step(.05, Vector2.DOWN, false) == "start", "新方向可打断急停")


func _body() -> void:
	player._last_dir = 1
	player.show_motion("walk", 6.43)
	for step in 8:
		player.update_bearing(step * PI / 4.)
		_check(player.anim.frame == 6 and absf(player.anim.frame_progress - .43) < .001,
			"换机位保留帧和进度 %d" % step)
		_check(player.weapon_pose._column == 6 and player.weapon_pose.display_dir == posmod(1 - step, 8),
			"换机位保留握点 %d" % step)
	player.show_motion("idle", 0.)
	_check(player.weapon_pose._column == Stride.STILL, "收势回到站姿")


func _lance() -> void:
	gear.equipped_weapon = "twin_lance"
	var pose: Node = player.weapon_pose
	var foes := get_nodes_in_group("monsters")
	var victim: Node2D = foes[0]
	var behind: Node2D = foes[1]
	for enemy in [victim, behind]:
		enemy.hp = 1500.
		enemy.max_hp = 1500.
		enemy.family_id = "emberfox"
	victim.position = player.position + Vector2(64,0)
	behind.position = player.position - Vector2(30,0)
	player.update_bearing(0.)
	for i in 8:
		var dir: String = Art.DIRECTIONS[i]
		var sheet: Texture2D = player.anim.sprite_frames.get_frame_texture("idle_" + dir, 0)
		var area := sheet.get_image().get_used_rect()
		_check(sheet == Art.hero_frame(mini(i, 8-i), Stride.STILL, Art.Traveler.LANCE)
			and area.size.x > 46 and area.size.y >= 78, "完整持枪站姿 " + dir)
	for i in 4:
		player._attack_at(Vector2.RIGHT)
		var hp: float = victim.hp
		var contact: float = pose.contact_time()
		_check(pose.cut == i and pose.weapon == "twin_lance", "长枪连击 %d" % i)
		player._advance_attack(contact - .001)
		_check(victim.hp == hp, "枪光前不命中 %d" % i)
		player._advance_attack(.002)
		_check(victim.hp < hp and behind.hp == 1500., "长枪只击中前方 %d" % i)
		var after: float = victim.hp
		player._advance_attack(.4 - contact)
		_check(pose.can_link(), "命中后可跳过收招 %d" % i)
		player._advance_attack(pose.duration())
		_check(victim.hp == after and player.anim.visible, "长枪收势 %d" % i)
	victim.position = player.position + Vector2(122,0)
	var before_quick: float = victim.hp
	player._use_skill(Vector2.RIGHT)
	_check(pose.cut == 1 and pose.lance_shot()[1] == 11, "连段后接速击")
	player._advance_attack(1.)
	_check(victim.hp < before_quick and behind.hp == 1500., "速击破晓也能击中远处目标")
	var before: float = victim.hp
	player._use_skill(Vector2.RIGHT)
	_check(pose.cut == 0 and pose.lance_shot()[1] == 14, "独立战技保留蓄力")
	player._advance_attack(1.)
	_check(victim.hp < before and behind.hp == 1500., "破晓向前突刺而非全向伤害")
	gear.equipped_weapon = "tide_sword"
	player._skill_cd = 0.


func _combo() -> void:
	var pose: Node = player.weapon_pose
	var enemy := get_first_node_in_group("monsters")
	enemy.position = player.position + Vector2(22, 0)
	enemy.hp = 2000
	enemy.max_hp = 2000
	enemy.family_id = "emberfox"
	for i in 4:
		player._attack_at(Vector2.RIGHT)
		_check(pose.cut == i, "四段动作顺序 %d" % i)
		var contact: float = pose.contact_time()
		var before: float = enemy.hp
		player._advance_attack(contact - .001)
		_check(enemy.hp == before, "蓄力不提前命中 %d" % i)
		player._advance_attack(.002)
		_check(enemy.hp < before, "命中一次 %d" % i)
		var after: float = enemy.hp
		player._advance_attack(.4 - contact)
		_check(enemy.hp == after and pose.action == 0, "收招不重复扣血 %d" % i)
	player._use_skill(Vector2.LEFT)
	_check(pose.action == pose.SPECIAL and pose.cut == 1, "上挑衔接回旋")
	player.cancel_attack()
	_check(player._skill_cd == 0., "未出手的衔接技可取消")
	player._attack_at(Vector2.RIGHT)
	player._advance_attack(.41)
	player._physics_process(.65)
	player._attack_at(Vector2.RIGHT)
	_check(pose.cut == 0, "停顿后从横斩重启")
	gear.equipped_weapon = "wood_bow"
	_check(player._chain_time == 0. and pose.action == 0, "换装取消连段")
	player._attack_at(Vector2.RIGHT)
	player._advance_attack(.1)
	_check(pose.action == pose.BASIC and pose.cut == 0, "弓独立蓄力")
	player.try_dash(Vector2.RIGHT)
	_check(player.anim.animation == &"dash_E" and not pose.action, "闪避取消未松弦的弓")


func _reactions() -> void:
	player._dash_t = 0.
	player._invuln = 0.
	player.take_damage(10.)
	_check(player.anim.animation == &"hurt_E", "受击姿态")
	player.show_motion(player.stride.play("down"))
	player.revive_time = .02
	player.hp = 0.
	player._physics_process(.01)
	_check(player.anim.animation == &"down_E" and player.hp == 0., "等待复起时保持倒地")
	player._physics_process(.02)
	_check(player.anim.animation == &"rise_E" and player.hp > 0., "恢复时起身")
