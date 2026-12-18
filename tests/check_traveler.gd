extends SceneTree
## 使用实际身体缓存、镜头和攻击时钟，核对静态帧、步态、连段和中断。
const Art := preload("res://tools/tide_art.gd")
const Stride := Art.Stride
const Rig := Art.Traveler
const Pose := Rig.Pose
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
	_gaits()
	_transitions()
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	player = current_scene.get_node("Player")
	player.set_physics_process(false)
	for enemy in get_nodes_in_group("monsters"):
		enemy.set_physics_process(false)
		enemy.position += Vector2(1200, 0)
	_body()
	_moving_guard()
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


func _gaits() -> void:
	var atlas: Image = load("res://assets/pixel/traveler.png").get_image()
	var bounds := Rect2i(Vector2i.ZERO, Rig.SIZE).grow(-1)
	for index in Rig.NPC_START + 2:
		var used := atlas.get_region(Rig.area(index)).get_used_rect()
		_check(used.has_area() and bounds.encloses(used), "图集非空且无串格 %d" % index)
	for clip in ["walk", "run"]:
		var frames: Array = Stride.CLIPS[clip]
		var half := frames.size() / 2
		for row in Rig.ROWS:
			for i in frames.size():
				var phase: int = frames[i]
				var p := Rig.stance(row,phase)
				var opposite := Rig.stance(row,frames[(i+half) % frames.size()])
				var in_battle := Rig.stance(row,Pose.body_index(phase),true)
				var context := "%s %d/%d" % [clip,row,i]
				_check(p.boots[0].y == opposite.boots[1].y, "前后半周期轮换落足 "+context)
				_check(p.boots == in_battle.boots and p.knees == in_battle.knees, "攻击时保持双脚与膝盖 "+context)
				var cell := atlas.get_region(Rig.area(Rig.cell(row,phase,Rig.UNARMED)))
				_check(cell.get_pixelv(Rig.FEET + p.right).a > .9, "实心握点 "+context)
		# 水平移动能直接按投影后的每帧路程核对承重脚是否在地上打滑。
		var pace := Stride.WALK_STEP if clip == "walk" else Stride.RUN_STEP
		for i in (7 if clip == "walk" else 3):
			var step := Rig.stance(2,frames[i]).boots[0] - Rig.stance(2,frames[i+1]).boots[0]
			_check(step.y == 0 and absf(step.x - pace * sqrt(2.) / half) < 1., "支撑脚落地 "+clip+str(i))
	_check(Stride.CLIPS.walk.size()==16 and Stride.CLIPS.run.size()==12, "左右脚完整周期")
	_check(is_equal_approx(Stride.CLIPS.dash.size()/float(Stride.FPS.dash),.16), "闪避时长保持 0.16 秒")


func _transitions() -> void:
	var net = load("res://tools/lan/world.gd")
	var legacy := {"walk":8, "run":6, "dash":5, "idle":11}
	for clip in legacy:
		var scale: float = net._frame_scale(clip)
		var local := float(Stride.CLIPS[clip].size()) * .8125
		var wire: float = legacy[clip] * .8125
		_check(is_equal_approx(local / scale, wire) and is_equal_approx(wire * scale, local),
			"联机新旧步幅换算 "+clip)
	var gait := Stride.new()
	gait.step(.02, Vector2.RIGHT*.5, false)
	_check(gait.step(1., Vector2.RIGHT*.5, false) == "walk", "持续小幅输入保持步行")
	_check(gait.step(.1, Vector2.ZERO, false) == "stop", "低速松键自然收步")
	gait = Stride.new()
	gait.step(.05, Vector2.RIGHT, false)
	_check(gait.step(.52, Vector2.RIGHT, false, false, 67.) == "walk", "沿墙低速滑动不原地奔跑")
	_check(gait.step(.1, Vector2.RIGHT, false, false, 88.) == "launch", "恢复速度再起跑")
	_check(gait.step(.18, Vector2.RIGHT, false, false, 80.) == "run", "保持当前跑姿避免反复切换")
	_check(gait.step(.12, Vector2.RIGHT, false, false, 64.) == "walk", "速度回落收回跑姿")
	gait = Stride.new()
	gait.step(.01, Vector2.RIGHT, false)
	gait.step(.2, Vector2.RIGHT, false)
	_check(gait.step(.7, Vector2.RIGHT, false) == "launch", "步行加速进入低重心起跑")
	_check(gait.step(.14, Vector2.RIGHT, false) == "run", "起跑衔接十二帧跑步")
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


func _moving_guard() -> void:
	var pose: Node = player.weapon_pose
	var old := player._last_dir as int
	player._last_dir = 2
	player.facing_vec = Vector2.RIGHT
	player.show_motion("idle",0.)
	for i in 24:
		var angle := TAU*i/24.
		player.update_bearing(angle,.5)
		var aim := (Vector2.RIGHT.rotated(angle)*Vector2(1.,.5)).normalized()
		_check(player._dir_vec(pose.display_dir).dot(aim) > cos(deg_to_rad(25.1)), "原地旋转朝向 "+str(i))
	player.show_motion("launch", 1.9)
	player.show_motion("run")
	_check(player.anim.frame == 6, "起跑结束后右脚落地")
	for i in Stride.CLIPS.turn.size():
		player.show_motion("turn", i)
		player.update_bearing(0.,1.)
		_check(pose.display_dir == [6,5,4,3,2,2][i], "调头逐格换向 "+str(i))
	player.show_motion("walk", 12.75)
	player.update_bearing(0.,1.)
	for angle in [0., PI/4., PI/2., PI]:
		pose.set_bearing(angle, .5)
		pose.travel = Vector2.DOWN
		var upper: int = pose.facing_index(pose.screen_direction(Vector2.RIGHT))
		var feet: int = pose.facing_index(pose.screen_direction(Vector2.DOWN))
		for gear_id in ["none","twin_lance","wood_bow","tide_sword"]:
			pose.carry(gear_id,upper,Stride.CLIPS.walk[12],true)
			_check(pose._side_step and not player.anim.visible and pose._foot_direction()==feet, "锁敌横移 "+gear_id)
			pose.pose_at(pose.BASIC,Vector2.RIGHT,.1)
			_check(pose._body_index()==12 and pose._foot_direction()==feet, "攻击不重置后半周期 "+gear_id)
			pose.stop()
			_check(not player.anim.visible and pose._side_step, "收招接横移 "+gear_id)
	pose.travel = Vector2.RIGHT
	pose.set_bearing(0.,1.)
	pose.carry("wood_bow",2,Stride.CLIPS.run[6])
	pose.pose_at(pose.BASIC,Vector2.LEFT,.12)
	_check(pose._turn_to(6,0.)==2 and pose._turn_to(6,.5)==0 and pose._turn_to(6,1.)==6,
		"回身时肩部按弧线转动")
	for index in Pose.IDLE:
		var a: Vector2i = pose._legs(6,index)
		var b: Vector2i = pose._legs(2,index)
		_check(a.x==6 and b==Vector2i(2,index) and pose._legs(6,a.y).y==index, "后撤保持步幅 "+str(index))
	pose.stop()
	pose.travel = Vector2.ZERO
	player._last_dir = old
	player.show_motion("idle",0.)
	_check(player.anim.visible and not pose._side_step, "解除横移恢复原画")
	for item in ["wood_bow","twin_lance","tide_sword"]:
		pose.carry(item,2,Stride.STILL)
		pose.pose_at(pose.BASIC,Vector2.RIGHT,0.)
		var hit: float = pose.contact_time()
		var stages := []
		for t in [hit*.5,hit,hit+.10]:
			pose.pose_at(pose.BASIC,Vector2.RIGHT,t)
			stages.append(pose._body_index())
		_check(stages[0] >= Pose.PLACE and stages[1]==stages[0]+1 and stages[2]==stages[1]+1, "起势、发力与收势 "+item)
		pose.stop()
	player._face_direction()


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
