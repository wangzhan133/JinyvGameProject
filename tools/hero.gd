extends CharacterBody2D
## M1：8 向移动 + 普攻 + 闪避 + E 战技 + 潮汐 + 宠物指令

signal defeated
signal flooded

const ATTACK := 1
const DASH := 2
const SKILL := 4

var inventory: Node
var peer_id := 1
var net_move := Vector2.ZERO
var net_buttons := 0
var net_input_time := 0
var revive_time := 0.0
var display_balls := 0
var _gear_health := 0
var _gear_speed := 0
var speed_scale := 1.0
var _dodge_healed := false

@export var peaceful := false:
	set(value):
		peaceful = value
		if value and is_node_ready():
			cancel_attack()
@export var speed: float = 80.0
@export var max_hp: float = 100.0
@export var atk: float = 25.0
@export var dash_speed: float = 320.0
@export var dash_time: float = 0.16
@export var dash_cd_max: float = 0.7

var hp: float = 100.0
var facing_vec := Vector2.DOWN
var _last_dir: int = 0
var _attack_cd: float = 0.0
var _queued_skill := Vector2.ZERO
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


func _ready() -> void:
	if inventory == null:
		inventory = GameState
	inventory.skills_changed.connect(refresh_gear)
	refresh_gear()
	hp = max_hp
	add_to_group("player")
	_set_player_sprite()
	weapon_pose.name = "WeaponPose"
	weapon_pose.actor = anim
	add_child(weapon_pose)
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


func _draw() -> void:
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 11.0, Color("0f1b2a50"))


func _set_player_sprite() -> void:
	anim.sprite_frames = Art.hero_frames()
	anim.scale = Vector2.ONE * 0.20
	anim.position = Vector2(0, -13)
	anim.play("idle_S")
	anim.frame_changed.connect(_face_direction)


func _face_direction() -> void:
	anim.flip_h = _last_dir > 4
	if _last_dir == 0 or _last_dir == 4:
		anim.flip_h = anim.frame >= 2
	weapon_pose.carry(inventory.equipped_weapon, _last_dir, _sprite_column())


func _sprite_column() -> int:
	return anim.frame if anim.animation.begins_with("walk_") else 1


func _weapon_changed() -> void:
	cancel_attack()
	_face_direction()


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
			Combat.popup_text(get_parent(), global_position + Vector2(0, -30),
				"格挡", Color(0.75, 0.9, 1.0), 11)
	if real > 0.0:
		Combat.cue("hurt", self)
		damage_taken += minf(real, hp)
		hp = maxf(hp - real, 0.0)
		Combat.damage_number(get_parent(), global_position + Vector2(0, -18), real, "player")
	Combat.flash(self, Color(2.6, 0.8, 0.8), 0.1)
	Combat.shake(_camera(), 3.0, 0.14)
	if hp > 0.0:
		add_tide(5.0)
	else:
		cancel_attack()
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


func heal(amount: float) -> void:
	if hp <= 0.0 or amount <= 0.0:
		return
	var recovered := minf(max_hp - hp, amount)
	if recovered > 0.0:
		hp += recovered
		Combat.damage_number(get_parent(), global_position + Vector2(0, -32), recovered, "heal")


func _use_fruit() -> void:
	var notice := ""
	if used_fruit:
		notice = "本次已用过潮露果"
	elif hp >= max_hp:
		notice = "生命已满"
	elif inventory.use_fruit():
		used_fruit = true
		heal(GameState.FRUIT_HEAL)
		if peer_id != 1:
			Lan.fruit_used(peer_id)
		return
	else:
		notice = "暂无潮露果 · 药草堂可购买"
	Combat.popup_text(get_parent(), position + Vector2(-28, -36), notice, Color("ffda98"), 11)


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
	Combat.popup_text(get_parent(), global_position + Vector2(0, -26),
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
	return in_trial or _combat_t > 0.0


# ---------------------------------------------------------------- 主循环

func read_move() -> Vector2:
	if external_move != Vector2.ZERO:
		return external_move.normalized()
	var movement := Vector2.ZERO
	if InputConfig.is_pressed("move_left"):
		movement.x -= 1
	if InputConfig.is_pressed("move_right"):
		movement.x += 1
	if InputConfig.is_pressed("move_up"):
		movement.y -= 1
	if InputConfig.is_pressed("move_down"):
		movement.y += 1
	return movement.normalized()


func read_buttons() -> int:
	var buttons := 0
	if InputConfig.is_pressed("attack"):
		buttons |= ATTACK
	if InputConfig.is_pressed("dash"):
		buttons |= DASH
	if InputConfig.is_pressed("skill"):
		buttons |= SKILL
	return buttons


func _physics_process(delta: float) -> void:
	if revive_time > 0.0:
		revive_time = maxf(0.0, revive_time - delta)
		if revive_time == 0.0:
			hp = max_hp * 0.5
			_invuln = 1.5
		return
	_invuln = maxf(_invuln - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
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
		move_and_slide()
		return

	var input := Vector2.ZERO
	var buttons := 0
	if peer_id != 1:
		if Time.get_ticks_msec() - net_input_time < 300:
			input = net_move
			buttons = net_buttons
	elif not GameState.bag_open and not PauseMenu.is_open() and not Lan.typing():
		input = read_move()
		buttons = read_buttons()

	var spd := speed * (1.2 if flood_t > 0.0 else 1.0)
	if input != Vector2.ZERO:
		input = input.normalized()
		facing_vec = input
		var dir := _dir8(input)
		anim.play("walk_" + DIR_NAMES[dir])
	else:
		anim.play("idle_" + DIR_NAMES[_last_dir])
	_face_direction()

	velocity = input * spd
	move_and_slide()

	if buttons & DASH and _dash_cd <= 0.0:
		try_dash(input)

	if peaceful or _dash_t > 0.0 or _returning:
		return
	_advance_attack(delta)
	if hp <= 0 or peaceful or _returning:
		return
	# 按住普攻时仍可在收招前按战技，记住按键瞬间的目标方向。
	if buttons & SKILL and _skill_cd <= 0.0 and _queued_skill == Vector2.ZERO:
		_queued_skill = _aim_dir()
	if weapon_pose.action != weapon_pose.IDLE:
		return
	if _queued_skill != Vector2.ZERO:
		_use_skill(_queued_skill)
		_queued_skill = Vector2.ZERO
	elif buttons & ATTACK and _attack_cd <= 0.0:
		_attack_at(_aim_dir())


func _unhandled_input(event: InputEvent) -> void:
	if peaceful or GameState.bag_open or PauseMenu.is_open() or Lan.typing():
		return
	for action in ["pet_cmd", "mark", "catch", "heal"]:
		if not InputConfig.pressed_event(event, action):
			continue
		var point := get_global_mouse_position()
		if event is InputEventMouseButton:
			point = get_canvas_transform().affine_inverse() * event.position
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
	s.scale = anim.scale
	s.flip_h = anim.flip_h
	s.position = anim.position
	shadow.add_child(s)
	var previous := WeaponPose.new()
	shadow.add_child(previous)
	previous.carry(weapon_pose.weapon, _last_dir, _sprite_column())
	var tw := shadow.create_tween()
	tw.tween_property(shadow, "modulate:a", 0.0, 0.28)
	tw.tween_callback(shadow.queue_free)


# ---------------------------------------------------------------- 攻击 / 技能

func cancel_attack() -> void:
	_queued_skill = Vector2.ZERO
	if weapon_pose.action == weapon_pose.SPECIAL and weapon_pose.elapsed < weapon_pose.contact_time():
		_skill_cd = 0.0
	weapon_pose.stop()


## 攻击/技能的释放方向：鼠标位置；演示脚本可用 external_aim 覆盖。
func _aim_dir() -> Vector2:
	if external_aim != Vector2.INF:
		var ea := external_aim.normalized()
		if ea != Vector2.ZERO:
			return ea
	var mp := get_global_mouse_position()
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


func _attack_at(dir: Vector2) -> void:
	if _begin_attack(weapon_pose.BASIC, dir):
		_attack_cd = 0.5 if weapon_pose.weapon == "wood_bow" else 0.4


func _use_skill(dir := Vector2.ZERO) -> void:
	if _begin_attack(weapon_pose.SPECIAL, _aim_dir() if dir == Vector2.ZERO else dir):
		_skill_cd = skill_cooldown()


func _begin_attack(kind: int, dir: Vector2) -> bool:
	if peaceful or _dash_t > 0 or _returning or hp <= 0 or weapon_pose.action != weapon_pose.IDLE:
		return false
	_combat_t = 6.0
	facing_vec = (dir if dir != Vector2.ZERO else facing_vec).normalized()
	# 移动中由攻击层单独朝向目标。切换底层 walk 动画会让侧移连击不断重置脚步。
	if velocity.is_zero_approx():
		_dir8(facing_vec)
		anim.play("idle_" + DIR_NAMES[_last_dir])
		_face_direction()
	weapon_pose.pose_at(kind, facing_vec, 0)
	return true


# 只有本地单机或房主消费命中帧。客机单独插值画面，不参与判定。
func _advance_attack(delta: float) -> void:
	var kind := weapon_pose.advance(delta)
	if kind == weapon_pose.IDLE:
		return
	var special := kind == weapon_pose.SPECIAL
	var bow := weapon_pose.weapon == "wood_bow"
	var dir := weapon_pose.aim
	var mult := damage_scale()
	if special:
		Combat.shake(_camera(), 2.5, 0.12)
		Combat.popup_text(get_parent(), global_position + Vector2(0, -38),
			"箭雨" if bow else "回旋斩", Color(0.95, 0.9, 0.6), 12)
	if bow:
		if special:
			for i in range(-2, 3):
				_spawn_arrow(dir.rotated(i * 0.18), 12.0 * mult)
		else:
			_spawn_arrow(dir, 18.0 * mult)
		return
	var center := global_position if special else global_position + dir * 22.0
	var radius := 34.0 if special else 14.0
	var damage := atk * mult * (1.2 if special else 1.0)
	for m in Lan.members(self, "monsters"):
		if is_instance_valid(m) and m.global_position.distance_to(center) < radius + float(m.hit_radius):
			_melee_hit(m, damage)


func _melee_hit(enemy: Node2D, damage: float) -> void:
	if enemy.is_queued_for_deletion():
		return
	enemy.take_hit(damage, global_position)
	add_tide(4.0)
	if enemy.get("family_id") == "sandcrab" and not enemy.is_queued_for_deletion():
		take_damage(damage * 0.3)


func _spawn_arrow(dir: Vector2, dmg: float) -> void:
	var arrow := preload("res://tools/arrow.gd").new()
	arrow.add_to_group("wave_effects")
	arrow.dir = dir
	arrow.damage = dmg
	arrow.archer = self
	arrow.position = global_position + dir * 12.0
	arrow.rotation = dir.angle()
	get_parent().add_child(arrow)


func _cycle_pet_cmd() -> void:
	pet_cmd = (pet_cmd + 1) % PET_CMDS.size()
	var colors := [Color(0.75, 0.92, 1.0), Color(1.0, 0.72, 0.5), Color(0.7, 1.0, 0.7)]
	Combat.popup_text(get_parent(), global_position + Vector2(0, -34),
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
		Combat.popup_text(get_parent(), position + Vector2(-24, -36), "竞技场仅可集火", Color("ffda98"), 11)
		return
	if inventory.available_balls() <= 0:
		Combat.popup_text(get_parent(), global_position + Vector2(-20, -28),
			"球用完了 · 回城补给", Color(1.0, 0.84, 0.5), 11)
		return
	_catch_cd = 1.5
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
