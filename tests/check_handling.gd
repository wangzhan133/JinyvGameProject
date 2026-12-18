extends SceneTree
## 在实际旷野场景里分别验证速度曲线、战斗朝向和自动出手。测试不读取玩家进度。
const DT := 1./60.
var hero: Node
var gear: Node
var pose: Node
var a: Node
var b: Node
var count := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	gear = root.get_node("GameState")
	gear.guest_inventory = true
	gear.sandbox = true
	gear._restore({"caught":[], "balls":4, "equipped_weapon":"twin_lance"})
	var keys := root.get_node("InputConfig")
	keys.sandbox = true
	keys.reset_defaults()
	keys.sound_level = 0
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	hero = current_scene.get_node("Player")
	hero.set_physics_process(false)
	hero.collision_mask = 0
	pose = hero.weapon_pose
	for m in get_nodes_in_group("monsters"):
		m.set_physics_process(false)
		m.hide()
	# 首个随机遭遇可能是沙蟹或灯水母。它们的栖息地约束会阻止在草地上击退，
	# 仅改 family_id 也不会更换已经初始化的移动规则。
	a = current_scene._make_monster(Vector2(100,100),0)
	b = current_scene._make_monster(Vector2(150,100),0)
	for m in [a,b]:
		current_scene.add_child(m)
		m.set_physics_process(false)
		m.hp = 1000.
		m.max_hp = 1000.
		m.hit_radius = 14.
	# move_and_slide 使用引擎当前帧的步长，切场景时的渲染帧可能比物理帧长数倍。
	await physics_frame
	_motion()
	_tracking()
	_projected_facing()
	_auto()
	_overrides()
	_input_guards()
	_release_target()
	await process_frame
	print("[check_handling] %d / %d %s" % [count-failures,count,"FAIL" if failures else "PASS"])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ",label)


func _motion() -> void:
	_check(hero.speed==128. and is_equal_approx(hero.Art.Stride.RUN_STEP,38.4),"基础奔跑速度与每步路程")
	for hz in [30,60,120]:
		for input in [Vector2.RIGHT, Vector2(1,1), Vector2.LEFT*.5]:
			hero.velocity = Vector2.ZERO
			var goal: float = hero.speed * minf(input.length(),1.)
			var previous := 0.
			var valid := true
			for i in ceili(.25*hz):
				hero._steer(input,1./hz)
				var v: float = hero.velocity.length()
				valid = valid and v >= previous and v <= goal+.001 and absf(v-minf(goal,hero.speed*4.*(i+1)/hz)) < .001
				previous = v
			_check(valid and is_equal_approx(previous,goal),"%s Hz 加速、斜移限速与半推输入 %s" % [hz,input])
			hero._steer(Vector2.ZERO,1./hz)
			_check(hero.velocity.length() < goal and not hero.velocity.is_zero_approx(),"松键平滑减速")
			hero._steer(Vector2.ZERO,.14)
			_check(hero.velocity == Vector2.ZERO,"停步无漂移")
	hero.velocity = Vector2.RIGHT*hero.speed
	hero._steer(Vector2.LEFT,DT)
	_check(hero.velocity.x > 0. and hero.velocity.x < hero.speed,"急转时先减速")
	hero.velocity = Vector2.ZERO
	hero.try_dash(Vector2.LEFT)
	hero._physics_process(DT)
	_check(hero.velocity.x == -hero.dash_speed,"闪避不受加速曲线影响")
	hero._physics_process(.18)
	_check(hero.velocity.is_zero_approx(),"闪避结束不遗留高速")
	hero._dash_cd = 0.
	hero._invuln = 0.


func _tracking() -> void:
	gear.equipped_weapon = "wood_bow"
	a.position = hero.position + Vector2(110,0)
	a._spotted = false
	hero._physics_process(DT)
	_check(hero.locked_enemy == null,"尚未接敌，保持自由朝向")
	a._spot_check()
	hero.external_move = Vector2.LEFT
	for i in 14:
		hero._physics_process(DT)
	_check(hero.velocity.x < 0. and hero.locked_enemy == a and hero.facing_vec.x > .99 and hero._last_dir == 2,"后撤仍面对敌人")
	_check(hero.anim.animation == &"walk_E" and is_equal_approx(hero.anim.speed_scale,-hero.velocity.length()/75.), "后退时反放步幅")
	hero.external_move = Vector2.DOWN
	hero._physics_process(DT)
	_check(hero.velocity.y > 0. and hero.facing_vec.dot(hero.position.direction_to(a.position)) > .9999,"侧移时瞄准与移动独立")
	hero.external_move = Vector2.ZERO
	hero._physics_process(.2)
	b._spotted = true
	b.position = hero.position - Vector2(71,0)
	hero._physics_process(DT)
	_check(hero.locked_enemy == b,"明显靠近的新威胁切换锁定")
	a.position = hero.position + Vector2(70,0)
	hero._physics_process(DT)
	_check(hero.locked_enemy == b,"相近距离不连续掉头")
	gear.marked_monster = a
	hero._physics_process(DT)
	_check(hero.locked_enemy == a,"同等范围优先手动标记")
	gear.marked_monster = null
	a.hide()
	hero._physics_process(DT)
	_check(hero.locked_enemy == b,"隐藏目标立即解除")
	a.show()
	b.position = hero.position + Vector2(250,0)
	a.position = hero.position + Vector2(24,0)
	hero._physics_process(.3)
	_check(hero.locked_enemy == a and pose.action == pose.IDLE and get_nodes_in_group("wave_effects").is_empty(),"木弓锁定但不会自动开弓")
	gear.equipped_weapon = "none"
	hero._physics_process(.3)
	_check(pose.action == pose.IDLE,"徒手仍由玩家控制")


func _projected_facing() -> void:
	# 目标在世界里的方位和它在屏幕上的方位不同，尤其在旋转的中途。
	gear.equipped_weapon = "wood_bow"
	a.position = hero.position + Vector2(72,36)
	hero._physics_process(DT)
	hero.show_motion("walk", 3.25)
	var consistent := true
	var hands := true
	for i in 72:
		var angle := TAU*i/72.
		hero.update_bearing(angle)
		var expected: Vector2 = (hero.facing_vec.rotated(angle)*Vector2(1.,.5)).normalized()
		var index: int = pose.display_dir
		consistent = consistent and hero._dir_vec(index).dot(expected) > cos(deg_to_rad(25.1))
		var sprite: AnimatedSprite2D = hero.anim
		var cell := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
		hands = hands and sprite.flip_h == (index>4) and is_equal_approx(sprite.frame_progress,.25) \
			and cell == hero.Art.hero_frame(mini(index,8-index),3) and pose._column == 3
	_check(consistent,"锁定斜向目标时按屏幕方位选择八向，整圈旋转不过度偏转")
	_check(hands,"旋转和侧移时持械握点、身体和步幅保持同步")
	hero.update_bearing(root.get_node("PixelStage").lens.bearing)


func _auto() -> void:
	for w in ["tide_sword","twin_lance"]:
		gear.equipped_weapon = w
		hero._attack_cd = 0.
		var limit := (36. if w == "tide_sword" else 80.) + float(a.hit_radius)
		a.position = hero.position + Vector2(limit+.1,0)
		hero._physics_process(DT)
		_check(pose.action == pose.IDLE,"范围外不空挥 "+w)
		a.position.x -= .2
		var old: float = a.hp
		hero._physics_process(DT)
		_check(pose.action == pose.BASIC and pose.aim == Vector2.RIGHT and hero._automatic,"进入实际判定范围主动起手 "+w)
		var contact: float = pose.contact_time()
		hero._physics_process(contact-.001)
		_check(a.hp == old,"未到命中帧不扣血 "+w)
		hero._physics_process(.002)
		_check(a.hp == old-hero.atk,"命中帧伤害正确 "+w)
		_check(a.position.distance_to(hero.position)>limit,"击退确实超出近战范围 "+w)
		hero._physics_process(1.)
		_check(pose.action == pose.IDLE and a.hp == old-hero.atk,"击退离开范围自动停止 "+w)
		a.position = hero.position + Vector2(23,0)
		hero._physics_process(DT)
		hero._physics_process(.41)
		_check(pose.action == pose.BASIC and pose.cut == 1,"沿用原有连段节奏 "+w)
		hero.cancel_attack()
	gear.marked_monster = a
	a.hp = 3.
	hero._attack_cd = 0.
	hero._physics_process(DT)
	hero._physics_process(1.)
	_check(a.hp == 1. and pose.action == pose.IDLE,"标记目标自动留血并停手")
	gear.marked_monster = null
	a.hp = 1000.
	hero._physics_process(DT)
	hero.try_dash(Vector2.UP)
	hero._physics_process(.18)
	_check(pose.action == pose.IDLE and a.hp == 1000.,"闪避打断自动普攻前摇")
	hero._attack_cd = 0.


func _overrides() -> void:
	a.position = hero.position + Vector2(25,0)
	hero._physics_process(DT)
	_check(hero._automatic,"没有手动输入时可连续自动出手")
	hero.external_aim = Vector2.UP
	hero.perform_action("catch",a.position)
	_check(pose.action == pose.IDLE and hero._catch_cd > 0.,"投球打断自动攻击")
	hero._physics_process(.6)
	_check(pose.action == pose.IDLE,"捕捉窗口内不补刀")
	hero._catch_cd = 0.
	hero.external_aim = Vector2.INF
	_key(KEY_E,true)
	hero._physics_process(DT)
	_key(KEY_E,false)
	_check(pose.action == pose.SPECIAL and pose.aim == Vector2.RIGHT,"战技优先并朝锁定目标释放")
	hero.cancel_attack()
	hero.external_aim = Vector2.UP
	_key(KEY_J,true)
	hero._physics_process(DT)
	_key(KEY_J,false)
	_check(pose.action == pose.BASIC and not hero._automatic and pose.aim == Vector2.UP,"主动瞄准覆盖自动目标")
	hero.cancel_attack()
	hero.external_aim = Vector2.INF
	hero._attack_cd = 0.


func _input_guards() -> void:
	hero.peaceful = true
	hero._physics_process(DT)
	_check(hero.locked_enemy == null and pose.action == pose.IDLE,"安全区不锁定")
	hero.peaceful = false
	gear.active_panel = current_scene
	hero._physics_process(DT)
	_check(hero.locked_enemy == null and pose.action == pose.IDLE,"行囊开启时禁止自动攻击")
	gear.active_panel = null
	hero.peer_id = 3
	hero.net_input_time = Time.get_ticks_msec()
	hero.net_buttons = hero.INPUT_BLOCKED
	hero._physics_process(DT)
	_check(pose.action == pose.IDLE,"远端聊天与菜单阻止出手")
	hero.net_buttons = 0
	hero.net_input_time -= 500
	hero._physics_process(DT)
	_check(pose.action == pose.IDLE,"过期输入不继续代打")
	hero.net_input_time = Time.get_ticks_msec()
	hero._physics_process(DT)
	_check(pose.action == pose.BASIC and hero.locked_enemy == a,"远端恢复输入后自动接敌")
	hero.peer_id = 1
	hero.cancel_attack()


func _release_target() -> void:
	a.retire()
	hero._physics_process(DT)
	_check(hero.locked_enemy == null,"退场释放锁定")
	b.position = hero.position + Vector2(60,0)
	hero._physics_process(DT)
	_check(hero.locked_enemy == b,"可锁定下一个目标")
	b.free()
	_check(hero.locked_enemy == null and hero._lock_direction().is_zero_approx(),"物理帧之间删除也能安全读取锁定")
	hero._physics_process(DT)
	_check(not is_instance_valid(hero.locked_enemy),"删除时不保留无效引用")


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
