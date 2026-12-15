extends "res://tools/monster.gd"
## 潮汐鲸影。每个招式先固定警示区，结束时按同一组世界坐标结算一次。

const Art := preload("res://tools/tide_art.gd")
const Rules := preload("res://tools/combat/trial_rules.gd")
const Sheet := preload("res://assets/tide/whale_spirit.png")
const TideCore := preload("res://tools/combat/tide_core.gd")
const Telegraph := preload("res://tools/combat/telegraph.gd")
const FLIGHT := Rect2(98, 105, 444, 171)
enum State { DRIFT, WARNING, RUSH, EXPOSED, STUN }

var phase := 1
var tier := 0
var cores: Array[Node2D] = []
var move_hint := "看准红区，侧向闪避"
var state := State.DRIFT
var _clock := 0.0
var _remaining := 0.85
var _turn := 0
var _control_cd := 0.0
var _move_id := ""
var _zones: Array[Node2D] = []
var _rush_start := Vector2.ZERO
var _rush_end := Vector2.ZERO
var _whale: AnimatedSprite2D
var _focus: Label


func _ready() -> void:
	in_trial = true
	family_id = "whale_spirit"
	monster_name = "潮汐鲸影"
	element = "water"
	hit_radius = 37.0
	collision_layer = 0
	collision_mask = 0
	add_to_group("monsters")
	_spotted = true
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 4.5)
	for i in [0, 1, 0, 2, 3, 2]:
		var row := 512 if i >= 2 else 0
		var texture := Art.region(Sheet, Rect2((int(i) % 2) * 768, row, 768, 512))
		frames.add_frame("default", texture)
	_whale = AnimatedSprite2D.new()
	_whale.sprite_frames = frames
	_whale.scale = Vector2.ONE * 0.18
	_whale.position.y = -6
	add_child(_whale)
	_whale.play("default")
	_focus = _label("◆ 集火", 10, Color("ffdb88"))
	_focus.position = Vector2(-18, -49)
	_focus.hide()


func _draw() -> void:
	for core in cores:
		if is_instance_valid(core):
			var endpoint := to_local(core.global_position)
			draw_line(Vector2.ZERO, endpoint, Color("173659a3"), 3)
			draw_line(Vector2.ZERO, endpoint, Color("89ecffb2"), 1.5)
			draw_circle(endpoint.lerp(Vector2.ZERO, fmod(_clock * 0.67, 1.0)), 2.7, Color("fff1b3"))
	draw_set_transform(Vector2(0, 12), 0, Vector2(1, 0.32))
	draw_circle(Vector2.ZERO, 52, Color("071c3275"))
	var color := Color("80eeffaf")
	if state in [State.EXPOSED, State.STUN]:
		color = Color("ffdb74")
	for r in [48.0, 56.0]:
		draw_arc(Vector2.ZERO, r, _clock, _clock + PI * 0.85, 32, color, 1.7)
		draw_arc(Vector2.ZERO, r, _clock + PI, _clock + PI * 1.83, 32, color, 1.7)


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_tick_statuses(delta)
	if hp <= 0:
		return
	var next_phase := 3 if hp <= max_hp * 0.40 else (2 if hp <= max_hp * 0.70 else 1)
	if next_phase > phase:
		if phase == 1 and tier > 0:
			_call_cores()
		phase = next_phase
		_turn = 0
		Combat.popup_text(get_parent(), position + Vector2(-8, -46),
			"潮汐变换" if phase == 2 else "深潮涌动", Color("abf3ff"), 13)
	_control_cd = maxf(0.0, _control_cd - delta)
	_remaining -= delta
	_clock += delta
	_whale.position.y = -6.0 + roundf(2.0 * sin(_clock * 3.0))
	_whale.self_modulate = Color(1.43, 1.13, 0.78) if state in [State.EXPOSED, State.STUN] else Color.WHITE
	_focus.visible = GameState.marked_monster == self
	queue_redraw()
	match state:
		State.DRIFT:
			var target := _get_target()
			if target:
				_whale.flip_h = target.position.x > position.x
				if _remaining <= 0.0:
					_prepare_move(target)
				elif position.distance_to(target.position) > 107.0:
					var step := (46.0 + 6.0 * phase) * delta
					position = position.move_toward(target.position, step).clamp(FLIGHT.position, FLIGHT.end)
		State.WARNING:
			if _remaining <= 0.0:
				_resolve_move()
		State.RUSH:
			position = _rush_start.lerp(_rush_end, clampf(1.0 - _remaining / 0.28, 0.0, 1.0))
			if _remaining <= 0:
				Combat.shake(_camera(), 4, 0.2)
				_state(State.EXPOSED, 2.4, "撞壁虚弱 · 伤害 ×1.5")
		State.EXPOSED, State.STUN:
			if _remaining <= 0:
				_state(State.DRIFT, 0.8, "准备下一招")


func _state(next: int, duration: float, hint: String) -> void:
	state = next
	_remaining = duration
	move_hint = hint


func _prepare_move(target: Node2D) -> void:
	var pattern := ["rush", "fan"]
	if phase == 2:
		pattern = ["columns", "rush", "fan"]
	elif phase == 3:
		pattern = ["song", "columns", "rush", "fan"]
	_move_id = pattern[_turn % pattern.size()]
	_turn += 1
	var direction := position.direction_to(target.position)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	match _move_id:
		"rush":
			_rush_start = position
			_rush_end = _wall_point(direction)
			if position.distance_to(_rush_end) < 52.0:
				direction = position.direction_to(Rules.CENTER)
				_rush_end = _wall_point(direction)
			_whale.flip_h = direction.x > 0.0
			_state(State.WARNING, 1.2, "冲潮 · 离开红线")
			var warning := _zone("line", position, direction, 0.0, position.distance_to(_rush_end) + 28.0)
			warning.set("width", 50.0)
		"fan":
			_state(State.WARNING, 0.92, "浪涌 · 绕到侧面")
			_zone("fan", position, direction, 205.0)
		"columns":
			_state(State.WARNING, 1.05, "水柱 · 移出红圈")
			var player := get_parent().get_node("Player") as Node2D
			var center := player.position.clamp(Rules.PLAY_AREA.position, Rules.PLAY_AREA.end)
			for i in [-1, 0, 1]:
				var pos: Vector2 = center + direction.orthogonal() * (75.0 * i)
				_zone("circle", pos, Vector2.RIGHT, 38.0)
		"song":
			Combat.cue("whale")
			_state(State.WARNING, 2.65, "鲸歌 · 进入青色内圈")
			var safe := Rules.CENTER
			if tier > 0:
				var hero := get_parent().get_node("Player") as Node2D
				safe.x += 62.0 if hero.position.x < safe.x else -62.0
			_zone("outer", safe, Vector2.RIGHT, 88.0 - 8.0 * tier)


func _call_cores() -> void:
	var locs := [Vector2(105, 133), Vector2(535, 254)]
	if position.distance_to(locs[0]) < 108 or position.distance_to(locs[1]) < 108:
		locs = [Vector2(105, 254), Vector2(535, 133)]
	for i in tier:
		var core := TideCore.new()
		core.max_hp = 150.0 + 60.0 * tier
		core.hp = core.max_hp
		core.position = locs[i]
		cores.append(core)
		core.resolved.connect(_on_core_broken.bind(core), CONNECT_ONE_SHOT)
		get_parent().add_child(core)


func _on_core_broken(core: Node2D) -> void:
	cores.erase(core)
	if cores.is_empty() and hp > 0.0:
		Combat.popup_text(get_parent(), position + Vector2(-5, -42), "潮盾解除", Color("ffda8c"))


func _wall_point(direction: Vector2) -> Vector2:
	var distance := INF
	for axis in [0, 1]:
		if absf(direction[axis]) < 0.0001:
			continue
		var edge: float = FLIGHT.end[axis] if direction[axis] > 0 else FLIGHT.position[axis]
		distance = minf(distance, (edge - position[axis]) / direction[axis])
	return position + direction * distance


func _zone(kind: String, pos: Vector2, direction: Vector2, radius: float, length := 0.0) -> Node2D:
	var indicator := Telegraph.new()
	get_parent().add_child(indicator)
	indicator.global_position = pos
	indicator.managed = true
	indicator.setup(kind, direction, radius, length, _remaining)
	_zones.append(indicator)
	return indicator


func _resolve_move() -> void:
	for actor in ["Player", "Pet"]:
		var unit := get_parent().get_node_or_null(actor) as Node2D
		if not unit or not unit.visible:
			continue
		for danger in _zones:
			if danger.covers(unit.global_position):
				_hit_target(unit)
				if is_queued_for_deletion():
					return
				break
	for danger in _zones:
		if _move_id == "columns":
			_spawn_impact(danger.global_position, Color("85dfff"))
	_clear_zones()
	if _move_id == "rush":
		_state(State.RUSH, 0.28, "冲潮")
	else:
		Combat.shake(_camera(), 2.0, 0.13)
		_state(State.DRIFT, 1.25 - 0.12 * phase, "游弋中")


func _clear_zones() -> void:
	for zone in _zones:
		if is_instance_valid(zone):
			zone.queue_free()
	_zones.clear()


func apply_status(id: String, duration: float) -> void:
	if is_queued_for_deletion():
		return
	if id != "root":
		super.apply_status(id, duration)
		return
	if _control_cd > 0 or state in [State.RUSH, State.EXPOSED, State.STUN]:
		return
	_control_cd = 7.0
	_clear_zones()
	_state(State.STUN, minf(duration, 1.5), "束缚打断 · 伤害 ×1.5")
	super.apply_status(id, _remaining)


func take_hit(dmg: float, from_pos: Vector2 = Vector2.INF, assist: bool = false) -> void:
	var exposed := state in [State.EXPOSED, State.STUN]
	var protection := 0.35 if not cores.is_empty() else 1.0
	super.take_hit(dmg * protection * (1.5 if exposed else 1.0), from_pos, assist)


func retire() -> void:
	for core in cores.duplicate():
		if is_instance_valid(core):
			core.retire()
	super.retire()


func knockback(_dir: Vector2, _dist: float) -> void:
	# 巨鲸的位移只由冲潮和游弋控制，击退不会挪动预警原点。
	pass


func _cancel_attack() -> void:
	super._cancel_attack()
	_clear_zones()


func _exit_tree() -> void:
	_clear_zones()
	super._exit_tree()
