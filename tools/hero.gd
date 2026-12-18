extends CharacterBody2D
## M1：8 向移动 + 普攻 + 闪避 + E 战技 + 潮汐 + 宠物指令

signal defeated
signal flooded

const ATTACK := 1
const DASH := 2
const SKILL := 4
const MANUAL_AIM := 8
const INPUT_BLOCKED := 16
const BUTTON_MASK := ATTACK | DASH | SKILL | MANUAL_AIM | INPUT_BLOCKED
const Targeting := preload("res://tools/combat/targeting.gd")
const Shot := preload("res://tools/combat/shot.gd")
const ACCEL_SECONDS := .25
const BRAKE_SECONDS := .14

var inventory: Node
var peer_id := 1
var net_move := Vector2.ZERO
var net_buttons := 0
var net_input_time := 0
var net_flight := Vector2.ZERO
var _bow_tracking := false
var _bow_pointer := false
var _pointer_tap := false
var bow_click_id := 0
var _last_bow_click := 0
var _bow_cursor := Vector2.INF
var _manual_link := false
var revive_time := 0.0
var display_balls := 0
var _gear_health := 0
var _gear_speed := 0
var speed_scale := 1.0
var _sound_take := 0
var _dodge_healed := false

@export var peaceful := false:
	set(value):
		peaceful = value
		if value and is_node_ready():
			locked_enemy = null
			cancel_attack()
@export var speed: float = preload("res://tools/pixel/stride.gd").BASE_SPEED
@export var max_hp: float = 100.0
@export var atk: float = 25.0
@export var dash_speed: float = 320.0
@export var dash_time: float = 0.16
@export var dash_cd_max: float = 0.7

var hp: float = 100.0
var facing_vec := Vector2.DOWN
var locked_enemy: Node2D:
	get:
		# 命中、抓捕或联机快照可能在两次物理步之间移除目标。
		return locked_enemy if is_instance_valid(locked_enemy) and not locked_enemy.is_queued_for_deletion() else null
var _automatic := false
var _previous_position := Vector2.ZERO
var _motion_end := Vector2.ZERO
var _draw_position := Vector2.INF
var _last_dir: int = 0
var _attack_cd: float = 0.0
var _queued_skill := Vector2.ZERO
var _queued_tap := Vector2.ZERO
var _was_attacking := false
var _chain_time := 0.0
var _next_cut := 0
var stride := preload("res://tools/pixel/stride.gd").new()
var _catch_cd: float = 0.0
var _invuln: float = 0.0
var _dash_t: float = 0.0
var _dash_cd: float = 0.0
var _dash_dir := Vector2.ZERO
var _skill_cd: float = 0.0
var _combat_t: float = 0.0
var _returning := false
var in_trial := false
var damage_taken := 0.0
var used_fruit := false
var attack_scale := 1.0
var tide_scale := 1.0
var skill_interval := 5.5
var flood_shield := 0.0

var tide: float = 0.0
var flood_t: float = 0.0
var pet_cmd: int = 0
var shield: float = 0.0
var shield_t: float = 0.0

## 给演示脚本用的外部输入；正常游玩一直是零 / INF。
var external_move := Vector2.ZERO
var external_aim := Vector2.INF

const Art := preload("res://tools/tide_art.gd")
const WeaponPose := preload("res://tools/combat/weapon_pose.gd")
const DIR_NAMES := Art.DIRECTIONS
const PET_CMDS := ["跟随", "进攻", "驻守"]

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon_pose := WeaponPose.new()
@onready var strike_area := preload("res://tools/combat/strike_area.gd").new()


func _ready() -> void:
	if inventory == null:
		inventory = GameState
	inventory.skills_changed.connect(refresh_gear)
	refresh_gear()
	hp = max_hp
	add_to_group("player")
	_set_player_sprite()
	var detail := ShaderMaterial.new()
	detail.shader = preload("res://tools/pixel/traveler.gdshader")
	anim.material = detail
	weapon_pose.material = detail
	weapon_pose.name = "WeaponPose"
	weapon_pose.actor = anim
	weapon_pose.scale = Vector2.ONE * Art.Traveler.WORLD_SCALE
	weapon_pose.position = Art.Traveler.WORLD_OFFSET
	add_child(weapon_pose)
	var visuals := PixelStage.mount(self, [anim,weapon_pose])
	strike_area.attach(self,weapon_pose)
	visuals.draw.connect(_draw_shadow.bind(visuals))
	inventory.weapon_changed.connect(_weapon_changed)
	_face_direction()


func refresh_gear() -> void:
	# 只替换装备和技能贡献，保留竞技场强化。按比例换算生命，反复穿脱不会回血。
	var ratio := hp / max_hp
	var health: int = inventory.gear_bonus("health") + inventory.player_skills.bonus("guard")
	var movement: int = inventory.gear_bonus("speed")
	max_hp += health - _gear_health
	speed += (movement - _gear_speed) * speed_scale
	hp = clampf(ratio * max_hp, 0.0, max_hp)
	_gear_health = health
	_gear_speed = movement


func _draw_shadow(visuals: Node2D) -> void:
	visuals.draw_set_transform(Vector2(0,8),0.,Vector2(1.,.5))
	visuals.draw_circle(Vector2.ZERO,12.,Color("0f1b2a50"))


func _set_player_sprite() -> void:
	anim.sprite_frames = Art.hero_frames(0, inventory.equipped_weapon == "twin_lance")
	anim.scale = Vector2.ONE * Art.Traveler.WORLD_SCALE
	anim.position = Art.Traveler.WORLD_OFFSET + (Vector2(Art.Traveler.SIZE) * .5 - Art.Traveler.ORIGIN) * anim.scale
	anim.play("idle_S")
	anim.frame_changed.connect(_face_direction)


var _view_offset := 0
var _projected_dir := -1


func update_bearing(angle: float, pitch := .5, factor := 1.) -> void:
	weapon_pose.set_bearing(angle,pitch,factor)
	var step := posmod(-roundi(angle / (PI * 0.25)),8)
	# 等距投影压缩纵轴。按屏幕上的行进和锁定方向选八向格，转身时沿弧线换向。
	var heading := _dash_dir if anim.animation.begins_with("dash_") else facing_vec
	# 停步后仍使用最后的精确方向。脚本直接指定八向格时优先尊重该方向。
	if heading.dot(_dir_vec(_last_dir)) >= cos(PI / 8. + .05):
		var look := weapon_pose.screen_direction(heading)
		if _projected_dir < 0 or look.dot(_dir_vec(_projected_dir)) < cos(PI/8.+.045):
			_projected_dir = weapon_pose.facing_index(look)
		step = posmod(_projected_dir-_last_dir,8)
	else:
		_projected_dir = -1
	step = posmod(step + Art.Stride.turn_offset(_sprite_column()),8)
	if step == _view_offset:
		return
	_view_offset = step
	_refresh_frames()


func _refresh_frames() -> void:
	var state := anim.animation
	var frame := anim.frame
	var progress := anim.frame_progress
	anim.sprite_frames = Art.hero_frames(_view_offset, inventory.equipped_weapon == "twin_lance")
	anim.play(state)
	anim.set_frame_and_progress(frame,progress)
	_face_direction()


func _face_direction() -> void:
	var direction := posmod(_last_dir+_view_offset,8)
	anim.flip_h = direction > 4
	weapon_pose.carry(inventory.equipped_weapon, direction, _sprite_column(), is_instance_valid(locked_enemy))


func _sprite_column() -> int:
	return Art.Stride.column(anim.animation, anim.frame)


## 朝向变化保留步幅。客户端按房主的动作和帧内进度播放，旋转镜头只换朝向图集。
func show_motion(clip: String, at := -1.0) -> void:
	if not Art.Stride.CLIPS.has(clip):
		return
	if clip not in ["walk", "run"]:
		anim.speed_scale = 1.
	var name := StringName(clip + "_" + DIR_NAMES[_last_dir])
	if anim.animation != name:
		var same := anim.animation.begins_with(clip + "_")
		var launched := anim.animation.begins_with("launch_") and clip == "run"
		var frame := anim.frame
		var progress := anim.frame_progress
		anim.play(name)
		if same:
			anim.set_frame_and_progress(frame, progress)
		elif launched:
			# 起跑末格由右脚向前接地，从同一条腿的着地格继续。
			anim.set_frame_and_progress(Art.Stride.CLIPS.run.size() / 2, 0.)
	if at >= 0.:
		var last := anim.sprite_frames.get_frame_count(name) - 1
		anim.set_frame_and_progress(mini(floori(at), last), minf(1., at - mini(floori(at), last)))
	_face_direction()


func _weapon_changed() -> void:
	cancel_attack()
	_refresh_frames()


# ---------------------------------------------------------------- 受击 / 潮汐

func take_damage(dmg: float) -> void:
	if _returning or _invuln > 0.0 or hp <= 0.0:
		return
	_invuln = 0.6
	var gs := inventory
	var real: float = gs.player_damage(dmg)
	if shield > 0.0:
		var absorbed := minf(shield, real)
		shield -= absorbed
		real -= absorbed
		if absorbed > 0.0:
			Combat.popup_text(get_parent(), global_position,
				"格挡", Color(0.75, 0.9, 1.0), 11)
	if real > 0.0:
		Combat.cue("hurt", self)
		damage_taken += minf(real, hp)
		hp = maxf(hp - real, 0.0)
		Combat.damage_number(get_parent(), global_position, real, "player")
	Combat.flash(self, Color(2.6, 0.8, 0.8), 0.1)
	Combat.shake(_camera(), 3.0, 0.14)
	if hp > 0.0:
		if real > 0.0 and not is_dodging():
			show_motion(stride.play("hurt"))
		add_tide(5.0)
	else:
		locked_enemy = null
		cancel_attack()
		velocity = Vector2.ZERO
		show_motion(stride.play("down"))
		if Lan.in_field(get_parent()):
			revive_time = 8.0
			_dash_t = 0.0
			Lan.check_party(get_parent())
		elif in_trial:
			_returning = true
			defeated.emit()
		elif not gs.sandbox and get_tree().current_scene == get_parent():
			_returning = true
			gs.return_message = "体力耗尽，已回鲸阙皇城休整。探索所得已保留。"
			get_tree().call_deferred("change_scene_to_file", "res://scenes/city.tscn")
		else:
			if gs.sandbox:
				position = gs.respawn_pos
			hp = max_hp
			tide = 0.0
			flood_t = 0.0
			show_motion(stride.play("rise"))


func heal(amount: float) -> void:
	if hp <= 0.0 or amount <= 0.0:
		return
	var recovered := minf(max_hp - hp, amount)
	if recovered > 0.0:
		hp += recovered
		Combat.damage_number(get_parent(), global_position, recovered, "heal")


func _use_fruit() -> void:
	var notice := ""
	if used_fruit:
		notice = "本次已用过潮露果"
	elif hp >= max_hp:
		notice = "生命已满"
	elif inventory.use_fruit():
		Combat.cue("heal",self)
		used_fruit = true
		heal(GameState.FRUIT_HEAL)
		if peer_id != 1:
			Lan.fruit_used(peer_id)
		return
	else:
		notice = "暂无潮露果 · 药草堂可购买"
	Combat.popup_text(get_parent(), position, notice, Color("ffda98"), 11)


func is_dodging() -> bool:
	return _dash_t > 0.0


func add_shield(amount: float, duration: float) -> void:
	if amount <= 0.0:
		return
	shield = maxf(shield, amount)
	shield_t = maxf(shield_t, duration)


func on_perfect_dodge() -> void:
	Combat.cue("dodge", self)
	if not _dodge_healed and inventory.reef_count() == GameState.REEF_SET.size():
		_dodge_healed = true
		heal(5.0)
	add_tide(15.0)
	_combat_t = 6.0
	Combat.popup_text(get_parent(), global_position,
		"闪避!", Color(0.55, 0.95, 1.0), 12)
	Combat.hitstop(0.1)
	Combat.shake(_camera(), 2.0, 0.1)


func add_tide(n: float) -> void:
	if n <= 0.0:
		return
	_combat_t = 6.0
	if flood_t > 0.0:
		return
	var bonus := 1.2 if inventory.equipped_charm == "calm" else 1.0
	tide = clampf(tide + n * tide_scale * bonus * inventory.player_skills.multiplier("tide"), 0.0, 100.0)
	if tide >= 100.0:
		_start_flood()


func _start_flood() -> void:
	Combat.cue("tide", self)
	flood_t = 10.0 if inventory.player_skills.mastered("tide") else 8.0
	add_shield(flood_shield, flood_t)
	_skill_cd = minf(_skill_cd, 1.0)
	tide = 100.0
	flooded.emit()
	Combat.shake(_camera(), 4.0, 0.3)
	for m in Lan.members(self, "monsters"):
		if is_instance_valid(m) and not m.is_queued_for_deletion() and m.has_method("take_hit") \
				and m.global_position.distance_to(global_position) < 80.0:
			m.take_hit(8.0, global_position, true)


func on_monster_killed() -> void:
	if inventory.player_skills.mastered("guard"):
		heal(4.0)
	add_tide(10.0)
	_combat_t = 6.0


func in_combat() -> bool:
	return in_trial or _combat_t > 0.0 or Targeting.live(locked_enemy)


# ---------------------------------------------------------------- 主循环

func read_move() -> Vector2:
	if external_move != Vector2.ZERO:
		return external_move.limit_length()
	var movement := Vector2.ZERO
	if InputConfig.is_pressed("move_left"):
		movement.x -= 1
	if InputConfig.is_pressed("move_right"):
		movement.x += 1
	if InputConfig.is_pressed("move_up"):
		movement.y -= 1
	if InputConfig.is_pressed("move_down"):
		movement.y += 1
	return get_canvas_transform().affine_inverse().basis_xform(movement).normalized()


func read_buttons() -> int:
	var buttons := 0
	if _pointer_tap or InputConfig.is_pressed("attack"):
		buttons |= ATTACK
		var mouse := int(InputConfig.bindings.attack.mouse)
		if _pointer_tap or (mouse > 0 and Input.is_mouse_button_pressed(mouse)):
			buttons |= MANUAL_AIM
		_pointer_tap=false
	if InputConfig.is_pressed("dash"):
		buttons |= DASH
	if InputConfig.is_pressed("skill"):
		buttons |= SKILL
	if external_aim != Vector2.INF:
		buttons |= MANUAL_AIM
	return buttons


func receive_controls(buttons: int,click_id := 0) -> void:
	# 轻点编号随下一帧一起到达。即使只收到松开状态，也能辨认一次新点击。
	var fresh := click_id>_last_bow_click
	if fresh: _last_bow_click=click_id
	if buttons & INPUT_BLOCKED:
		_pointer_tap=false
	elif weapon_pose.weapon=="wood_bow" and (fresh or ((buttons & (ATTACK|MANUAL_AIM))==(ATTACK|MANUAL_AIM) \
			and not (net_buttons & ATTACK))):
		_pointer_tap=true
	net_buttons=buttons & BUTTON_MASK
	net_input_time=Time.get_ticks_msec()


func visual_position() -> Vector2:
	# 只在连续的物理步之间补画，传送、切图和联机快照已经有各自的位置。
	if not is_physics_processing() or global_position != _motion_end:
		_draw_position = global_position
	elif not get_tree().paused or not _draw_position.is_finite():
		_draw_position = _previous_position.lerp(_motion_end, Engine.get_physics_interpolation_fraction())
	return _draw_position


func _move_body() -> void:
	_previous_position = global_position
	move_and_slide()
	# 普通移动、自动朝向下的后撤和闪避共用海岸线。滑过坡面时保留沿岸的速度。
	var field := get_parent()
	if field and field.has_method("constrain_travel"):
		var safe: Vector2 = field.constrain_travel(_previous_position,global_position)
		if safe!=global_position:
			global_position = safe
			velocity = (safe-_previous_position)/maxf(.00001,get_physics_process_delta_time())
	_motion_end = global_position


func _steer(input: Vector2, delta: float) -> void:
	var top := speed * (1.2 if flood_t > 0.0 else 1.0)
	var target := input.limit_length() * top
	var braking := input.is_zero_approx() or velocity.dot(target) < 0.
	var rate := top / (BRAKE_SECONDS if braking else ACCEL_SECONDS)
	velocity = velocity.move_toward(target, rate * delta)


func _lock_direction() -> Vector2:
	if Targeting.live(locked_enemy):
		return global_position.direction_to(locked_enemy.global_position)
	return Vector2.ZERO


func _combat_aim(buttons: int) -> Vector2:
	var locked := _lock_direction()
	return _aim_dir() if buttons & MANUAL_AIM or locked.is_zero_approx() else locked


func bow_input(at_release := false) -> Vector4:
	if external_aim.is_finite() and not external_aim.is_zero_approx():
		var unit := external_aim.normalized()
		return Vector4(unit.x,unit.y,net_flight.x,net_flight.y)
	return PixelStage.bow_ray(self,_bow_cursor if _bow_cursor.is_finite() else get_viewport().get_mouse_position(),at_release)


func _track_bow(at_release := false) -> void:
	if not _bow_tracking or weapon_pose.elapsed>=weapon_pose.contact_time(): return
	if _bow_pointer:
		var ray := bow_input(at_release)
		weapon_pose.aim=Vector2(ray.x,ray.y)
		weapon_pose.flight=Vector2(ray.z,ray.w)
	elif Targeting.live(locked_enemy):
		var rel := locked_enemy.global_position-global_position
		if rel.is_zero_approx(): return
		weapon_pose.aim=rel.normalized()
		weapon_pose.flight=Vector2(rel.length(),Shot.FEET.y-Shot.CHEST.y-locked_enemy.hit_radius)
	weapon_pose.queue_redraw()


func _draw_bow(buttons: int) -> void:
	if weapon_pose.weapon!="wood_bow" or weapon_pose.action==WeaponPose.IDLE: return
	_bow_tracking=true
	_bow_pointer=bool(buttons & MANUAL_AIM) or _lock_direction().is_zero_approx()
	_track_bow()


func _can_auto_attack() -> bool:
	if not Targeting.live(locked_enemy) or _catch_cd > 0. or _queued_skill != Vector2.ZERO:
		return false
	if not in_trial and locked_enemy == Lan.marks(get_parent()).marked_monster and locked_enemy.hp <= 1.:
		return false
	return Targeting.in_reach(weapon_pose.weapon, locked_enemy.global_position - global_position, locked_enemy.hit_radius)


func _move_and_face(input: Vector2, delta: float, blocked: bool) -> void:
	if blocked:
		velocity = Vector2.ZERO
	else:
		_steer(input, delta)
	_move_body()
	locked_enemy = null if peaceful or _returning or hp <= 0. or blocked else Targeting.pick(
		self, Lan.members(self, "monsters"), Lan.marks(get_parent()).marked_monster)
	var look := _lock_direction()
	if look.is_zero_approx():
		look = input
	if not look.is_zero_approx():
		facing_vec = look.normalized()
		if not locked_enemy or facing_vec.dot(_dir_vec(_last_dir)) < cos(PI/8.+.045):
			_dir8(facing_vec)
	# 撞墙停步，沿墙滑动或加速时按实际速度调整腿部循环，不改变攻击和闪避时序。
	var walking := input if velocity.length_squared()>.25 else Vector2.ZERO
	var clip := stride.step(delta, walking, flood_t > 0., locked_enemy != null, velocity.length())
	anim.speed_scale = Art.Stride.rate(clip,velocity,facing_vec)
	weapon_pose.travel = velocity.normalized() * signf(anim.speed_scale)
	show_motion(clip)


func _physics_process(delta: float) -> void:
	if revive_time > 0.0:
		revive_time = maxf(0.0, revive_time - delta)
		if revive_time == 0.0:
			hp = max_hp * 0.5
			_invuln = 1.5
			show_motion(stride.play("rise"))
		return
	_invuln = maxf(_invuln - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_chain_time = maxf(_chain_time - delta, 0.)
	_catch_cd = maxf(_catch_cd - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_skill_cd = maxf(_skill_cd - delta, 0.0)
	_combat_t = maxf(_combat_t - delta, 0.0)
	if shield_t > 0.0:
		shield_t = maxf(shield_t - delta, 0.0)
		if shield_t <= 0.0:
			shield = 0.0
	if flood_t > 0.0:
		flood_t = maxf(flood_t - delta, 0.0)
		if flood_t <= 0.0:
			tide = 0.0
	elif tide > 0.0 and _combat_t <= 0.0:
		tide = maxf(tide - 2.0 * delta, 0.0)

	# 闪避中：锁方向，不再响应移动/攻击
	if _dash_t > 0.0:
		_dash_t = maxf(_dash_t - delta, 0.0)
		velocity = _dash_dir * dash_speed
		_move_body()
		if _dash_t <= 0.:
			velocity = Vector2.ZERO
		return

	var input := Vector2.ZERO
	var buttons := INPUT_BLOCKED
	if peer_id != 1:
		if Time.get_ticks_msec() - net_input_time < 300:
			input = net_move
			buttons = net_buttons
			if _pointer_tap:
				buttons|=ATTACK|MANUAL_AIM
				_pointer_tap=false
	elif not GameState.bag_open and not PauseMenu.is_open() and not Lan.typing():
		input = read_move()
		buttons = read_buttons()

	var blocked := (buttons & INPUT_BLOCKED) != 0
	if blocked:
		input = Vector2.ZERO
		buttons = 0
		_pointer_tap=false
		_manual_link=false
		_bow_cursor=Vector2.INF
		_queued_skill = Vector2.ZERO
		_queued_tap = Vector2.ZERO
		_was_attacking = false
		if _automatic and weapon_pose.action == weapon_pose.BASIC:
			cancel_attack()
	_move_and_face(input, delta, blocked)

	if buttons & DASH and _dash_cd <= 0.0:
		try_dash(input)

	if peaceful or _dash_t > 0.0 or _returning:
		return
	if _bow_tracking and not blocked and weapon_pose.action!=WeaponPose.IDLE:
		_track_bow(weapon_pose.elapsed+delta>=weapon_pose.contact_time())
	_advance_attack(delta)
	if hp <= 0 or peaceful or _returning or blocked:
		return
	# 近战保留按键瞬间的方向。木弓在松弦前继续跟随光标或锁定目标。
	if buttons & SKILL and _skill_cd <= 0.0 and _queued_skill == Vector2.ZERO:
		_queued_skill = _combat_aim(buttons)
		_manual_link=bool(buttons & MANUAL_AIM)
		_queued_tap = Vector2.ZERO
	# 在收招前的 0.16 秒允许提前轻点一次。按住沿用原间隔，不会在松手后多打一下。
	var attacking := (buttons & ATTACK) != 0
	if attacking and not _was_attacking and _attack_cd > 0. and _attack_cd <= .16 and _queued_skill == Vector2.ZERO:
		_queued_tap = _combat_aim(buttons)
		_manual_link=bool(buttons & MANUAL_AIM)
	_was_attacking = attacking
	if _queued_skill != Vector2.ZERO and weapon_pose.action == weapon_pose.BASIC \
			and weapon_pose.elapsed >= weapon_pose.contact_time() + .065:
		weapon_pose.stop()
	var manual := attacking or _queued_tap != Vector2.ZERO
	var auto := not manual and _attack_cd <= 0. and _can_auto_attack()
	var follow := (manual or auto) and _attack_cd <= 0. and weapon_pose.can_link()
	if weapon_pose.action != weapon_pose.IDLE and not follow:
		return
	if _queued_skill != Vector2.ZERO:
		_use_skill(_queued_skill)
		_draw_bow(buttons | (MANUAL_AIM if _manual_link else 0))
		_manual_link=false
		_queued_skill = Vector2.ZERO
	elif manual and _attack_cd <= 0.0:
		_attack_at(_queued_tap if _queued_tap != Vector2.ZERO else _combat_aim(buttons))
		_draw_bow(buttons | (MANUAL_AIM if _manual_link else 0))
		_manual_link=false
		_queued_tap = Vector2.ZERO
	elif auto:
		_attack_at(_lock_direction(), true)


func _unhandled_input(event: InputEvent) -> void:
	if peaceful or GameState.bag_open or PauseMenu.is_open() or Lan.typing():
		return
	# 轻点可能在两个物理步之间按下又松开。保留一次点击，按住仍走原有冷却。
	if weapon_pose.weapon=="wood_bow":
		if event is InputEventMouseButton and InputConfig.pressed_event(event,"attack"):
			_bow_cursor=event.position
			_pointer_tap=true
			bow_click_id+=1
			return
		if event is InputEventMouseMotion:
			# 界面布局刷新时会补发没有位移的悬停事件，不能用旧坐标覆盖刚点下的目标。
			if not event.relative.is_zero_approx() or not event.screen_relative.is_zero_approx():
				_bow_cursor=event.position
			return
	for action in ["pet_cmd", "mark", "catch", "heal"]:
		if not InputConfig.pressed_event(event, action):
			continue
		var cursor := get_viewport().get_mouse_position()
		if event is InputEventMouseButton:
			cursor = event.position
		var point := PixelStage.aim_point(self,cursor)
		if Lan.is_guest():
			Lan.send_action(action, point)
		else:
			perform_action(action, point)
		return


func perform_action(action: String, point: Vector2) -> void:
	if peaceful or _dash_t > 0.0 or _returning or hp <= 0.0:
		return
	if action == "pet_cmd" and not inventory.pet_inst.is_empty():
		_cycle_pet_cmd()
	elif action == "mark":
		_toggle_mark(point)
	elif action == "catch" and _catch_cd <= 0.0:
		if peer_id != 1:
			external_aim = global_position.direction_to(point)
		_catch()
	elif action == "heal":
		_use_fruit()


## 闪避：0.16 秒位移 + 0.18 秒无敌，0.7 秒冷却。
func try_dash(dir: Vector2) -> void:
	if _dash_cd > 0.0 or _dash_t > 0.0:
		return
	var d := dir
	if d == Vector2.ZERO:
		d = facing_vec
	if d == Vector2.ZERO:
		d = Vector2.DOWN
	cancel_attack()
	_dash_dir = d.normalized()
	_dodge_healed = false
	_dash_t = dash_time
	_dash_cd = dash_cd_max
	_invuln = maxf(_invuln, 0.18)
	Combat.cue("dash", self)
	_dir8(_dash_dir)
	show_motion(stride.play("dash"))
	_spawn_afterimage()


func _spawn_afterimage() -> void:
	if anim.sprite_frames == null:
		return
	var tex := anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)
	if tex == null:
		return
	var shadow := Node2D.new()
	shadow.z_index = -1
	shadow.modulate = Color(0.45, 0.85, 1.0, 0.55)
	get_parent().add_child(shadow)
	shadow.global_position = global_position
	var s := Sprite2D.new()
	s.texture = tex
	s.material = anim.material
	s.scale = anim.scale
	s.flip_h = anim.flip_h
	s.position = anim.position
	shadow.add_child(s)
	var previous := WeaponPose.new()
	previous.material = weapon_pose.material
	shadow.add_child(previous)
	previous.transform = weapon_pose.transform
	previous.carry(weapon_pose.weapon, weapon_pose.display_dir, _sprite_column())
	PixelStage.mount(shadow,[s,previous]).set_meta("effect",true)
	var tw := shadow.create_tween()
	tw.tween_property(shadow, "modulate:a", 0.0, 0.28)
	tw.tween_callback(shadow.queue_free)


# ---------------------------------------------------------------- 攻击 / 技能

func cancel_attack() -> void:
	strike_area.clear()
	_bow_tracking=false
	_bow_pointer=false
	_pointer_tap=false
	_manual_link=false
	_bow_cursor=Vector2.INF
	_automatic = false
	_queued_skill = Vector2.ZERO
	_queued_tap = Vector2.ZERO
	_next_cut = 0
	_chain_time = 0.
	_was_attacking = false
	if weapon_pose.action == weapon_pose.SPECIAL and weapon_pose.elapsed < weapon_pose.contact_time():
		_skill_cd = 0.0
	weapon_pose.stop()


## 攻击/技能的释放方向：鼠标位置；演示脚本可用 external_aim 覆盖。
func _aim_dir() -> Vector2:
	if external_aim != Vector2.INF:
		var ea := external_aim.normalized()
		if ea != Vector2.ZERO:
			return ea
	var mp := PixelStage.aim_point(self,get_viewport().get_mouse_position())
	var d := mp - global_position
	if d.length() >= 4.0:
		return d.normalized()
	if facing_vec != Vector2.ZERO:
		return facing_vec.normalized()
	return Vector2.DOWN


func damage_scale() -> float:
	return attack_scale * inventory.player_skills.multiplier("power") * (1.25 if flood_t > 0.0 else 1.0)


func skill_cooldown() -> float:
	if flood_t > 0.0:
		return 1.0
	return maxf(1.0, skill_interval - (1.0 if inventory.player_skills.mastered("power") else 0.0))


func _attack_at(dir: Vector2, automatic := false) -> void:
	if _begin_attack(weapon_pose.BASIC, dir):
		_automatic = automatic
		if weapon_pose.weapon == "twin_lance":
			_attack_cd = WeaponPose.LANCE_LINK[weapon_pose.cut] / WeaponPose.LANCE_FPS
		else:
			_attack_cd = 0.5 if weapon_pose.weapon == "wood_bow" else 0.4


func _use_skill(dir := Vector2.ZERO) -> void:
	if _begin_attack(weapon_pose.SPECIAL, _aim_dir() if dir == Vector2.ZERO else dir):
		_skill_cd = skill_cooldown()


func _begin_attack(kind: int, dir: Vector2) -> bool:
	if peaceful or _dash_t > 0 or _returning or hp <= 0:
		return false
	if weapon_pose.can_link() and _attack_cd <= 0.:
		weapon_pose.stop()
	if weapon_pose.action != weapon_pose.IDLE:
		return false
	_bow_tracking=false
	_bow_pointer=false
	weapon_pose.flight=Vector2.ZERO
	strike_area.clear()
	_automatic = false
	_combat_t = 6.0
	facing_vec = (dir if dir != Vector2.ZERO else facing_vec).normalized()
	# 移动中由攻击层单独朝向目标。切换底层 walk 动画会让侧移连击不断重置脚步。
	if velocity.is_zero_approx():
		_dir8(facing_vec)
		show_motion(stride.play("idle"))
	var cut := 0
	if weapon_pose.weapon in ["tide_sword", "twin_lance"] and _chain_time > 0.:
		# 上挑后接 E，直接从抬高的握点进入回旋。每种回旋共用伤害、冷却和判定。
		cut = _next_cut if kind == weapon_pose.BASIC else int(_next_cut == 0 or weapon_pose.weapon == "twin_lance")
	weapon_pose.pose_at(kind, facing_vec, 0, cut)
	if kind == weapon_pose.SPECIAL:
		_chain_time = 0.
		_next_cut = 0
	return true


# 只有本地单机或房主消费命中帧。客机单独插值画面，不参与判定。
func _advance_attack(delta: float) -> void:
	var kind := weapon_pose.advance(delta)
	if kind == weapon_pose.IDLE:
		return
	var special := kind == weapon_pose.SPECIAL
	var bow := weapon_pose.weapon == "wood_bow"
	_bow_tracking=false
	var take := weapon_pose.cut
	if bow or weapon_pose.weapon=="none":
		take = _sound_take
		_sound_take = (_sound_take+1)%4
	Combat.cue(Combat.Bank.strike(weapon_pose.weapon,special,take),self)
	var dir := weapon_pose.aim
	var mult := damage_scale()
	if not special and weapon_pose.weapon in ["tide_sword", "twin_lance"]:
		_next_cut = (weapon_pose.cut + 1) % 4
		_chain_time = .84 if weapon_pose.weapon == "twin_lance" else .54
	if special:
		Combat.shake(_camera(), 2.5, 0.12)
		Combat.popup_text(get_parent(), global_position,
			GameState.WEAPONS.get(weapon_pose.weapon, {"skill":"回旋斩"}).skill, Color(0.95, 0.9, 0.6), 12, self)
	if bow:
		if special:
			for i in range(-2, 3):
				_spawn_arrow(dir.rotated(i * Shot.SPREAD),12.0*mult,i==0)
		else:
			_spawn_arrow(dir, 18.0 * mult)
		return
	var damage := atk * mult * (1.2 if special else 1.0)
	if weapon_pose.weapon in ["tide_sword","twin_lance"]:
		strike_area.contact(global_position)
	for m in Lan.members(self, "monsters"):
		if Targeting.live(m) and Targeting.touches(weapon_pose.weapon,
				m.global_position - global_position, m.hit_radius, dir, special):
			_melee_hit(m, damage)


func _melee_hit(enemy: Node2D, damage: float) -> void:
	if enemy.is_queued_for_deletion():
		return
	if _automatic and not in_trial and enemy == Lan.marks(get_parent()).marked_monster and enemy.hp <= 1.:
		return
	if weapon_pose.weapon in ["tide_sword","twin_lance"]:
		strike_area.mark(enemy.global_position-global_position,enemy.hit_radius)
	enemy.take_hit(damage, global_position, _automatic)
	add_tide(4.0)
	if enemy.get("family_id") == "sandcrab" and not enemy.is_queued_for_deletion():
		take_damage(damage * 0.3)


func _spawn_arrow(dir: Vector2, dmg: float,center := true) -> void:
	var arrow := preload("res://tools/arrow.gd").new()
	arrow.add_to_group("wave_effects")
	arrow.dir = dir
	arrow.damage = dmg
	arrow.archer = self
	arrow.origin=global_position
	arrow.path=weapon_pose.flight
	arrow.show_point=center and _bow_pointer
	arrow.position = arrow.origin+dir*Shot.START
	arrow.rotation = dir.angle()
	get_parent().add_child(arrow)


func _cycle_pet_cmd() -> void:
	pet_cmd = (pet_cmd + 1) % PET_CMDS.size()
	var colors := [Color(0.75, 0.92, 1.0), Color(1.0, 0.72, 0.5), Color(0.7, 1.0, 0.7)]
	Combat.popup_text(get_parent(), global_position,
		"宠物：" + PET_CMDS[pet_cmd], colors[pet_cmd], 12)


# ---------------------------------------------------------------- 标记 / 捕捉

func _toggle_mark(mp: Vector2) -> void:
	var gs := Lan.marks(get_parent())
	if gs == null:
		return
	var best: Node2D = null
	var bd := 30.0
	for m in Lan.members(self, "monsters"):
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		var d: float = m.global_position.distance_to(mp) - maxf(0.0, float(m.hit_radius) - 14.0)
		if d < bd:
			bd = d
			best = m
	if best == null or gs.marked_monster == best:
		gs.marked_monster = null
	else:
		gs.marked_monster = best


func _catch() -> void:
	if in_trial:
		Combat.popup_text(get_parent(), position, "竞技场仅可集火", Color("ffda98"), 11)
		return
	if inventory.available_balls() <= 0:
		Combat.popup_text(get_parent(), global_position,
			"球用完了 · 回城补给", Color(1.0, 0.84, 0.5), 11)
		return
	_catch_cd = 1.5
	if _automatic and weapon_pose.action == weapon_pose.BASIC:
		cancel_attack()
	_throw_ball(_aim_dir())


func _throw_ball(dir: Vector2) -> void:
	var ball := Node2D.new()
	ball.set_script(load("res://tools/ball.gd"))
	ball.set("dir", dir)
	ball.set("thrower", self)
	ball.position = global_position + dir * 10.0
	get_parent().add_child(ball)


# ---------------------------------------------------------------- 工具

func _camera() -> Camera2D:
	return get_node_or_null("Camera2D") as Camera2D


func _dir8(v: Vector2) -> int:
	var best := 0
	var best_dot := -2.0
	var nv := v.normalized()
	for i in DIR_NAMES.size():
		var dot := _dir_vec(i).dot(nv)
		if dot > best_dot:
			best_dot = dot
			best = i
	_last_dir = best
	return best


func _dir_vec(i: int) -> Vector2:
	var ang := deg_to_rad(90.0 - i * 45.0)
	return Vector2(cos(ang), sin(ang))
