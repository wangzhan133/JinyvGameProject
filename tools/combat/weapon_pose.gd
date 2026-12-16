extends Node2D
## 场景、联机镜像和行囊共用同一套握点。这里只推进动作，不生成伤害或投射物。

const Art := preload("res://tools/tide_art.gd")
const Arrow := preload("res://tools/arrow.gd")
const IDLE := 0
const BASIC := 1
const SPECIAL := 2
const CHEST := Vector2(0, -42)
const WORLD_CHEST := Art.Traveler.WORLD_OFFSET + CHEST * Art.Traveler.WORLD_SCALE
# 每段的首格、格数、命中格。衔接破晓时跳过蓄力三格，沿用独立的速击收势。
const LANCE_SHOTS := [[0, 8, 2], [8, 8, 1], [16, 7, 1], [23, 8, 2], [31, 14, 8], [45, 11, 5]]
const LANCE_LINK := [4, 3, 3, 4] # 连按下一击时只演出这部分，其余帧留给松键收招。
const LANCE_FPS := 10.
const INK := Color("16151f")
const CLOTH := Color("363533")
const GOLD := Color("eda647")
const CONTACTS := [.12, .105, .174, .145]
var actor: AnimatedSprite2D
var weapon := "none"
var action := IDLE
var cut := 0
var aim := Vector2.RIGHT
var elapsed := 0.0
var display_dir := 0
var _column := Art.Stride.STILL
# 行囊、倒影和残影直接使用屏幕坐标，场景里的持械动作才需要投影。
var _bearing := INF
var _pitch := .5


func set_bearing(angle: float, pitch := .5) -> void:
	if angle != _bearing or pitch != _pitch:
		_bearing = angle
		_pitch = pitch
		queue_redraw()


func view_aim() -> Vector2:
	return screen_direction(aim)


func screen_direction(direction: Vector2) -> Vector2:
	if _bearing == INF:
		return direction
	return (direction.rotated(_bearing)*Vector2(1.,_pitch)).normalized()


func carry(id: String, direction: int, column: int) -> void:
	if weapon == id and display_dir == direction and _column == column:
		return
	if weapon != id:
		stop()
	weapon = id
	display_dir = direction
	_column = column
	queue_redraw()


func lance_shot() -> Array:
	return LANCE_SHOTS[4 + int(cut > 0) if action == SPECIAL else cut]


func contact_time() -> float:
	if weapon == "twin_lance":
		var shot := lance_shot()
		return duration() * shot[2] / shot[1]
	if weapon == "wood_bow":
		return 0.22 if action == SPECIAL else 0.16
	if action == SPECIAL:
		return 0.16
	return CONTACTS[cut] if weapon == "tide_sword" else 0.08


func duration() -> float:
	if weapon == "twin_lance":
		return (.55 if cut else .7) if action == SPECIAL else lance_shot()[1] / LANCE_FPS
	if action == SPECIAL:
		return 0.46
	if weapon == "tide_sword":
		return .4
	return 0.38 if weapon == "wood_bow" else 0.33


func can_link() -> bool:
	return weapon == "twin_lance" and action == BASIC and elapsed + .00001 >= LANCE_LINK[cut] / LANCE_FPS


func pose_at(kind: int, direction: Vector2, time: float, segment := 0) -> void:
	if kind == IDLE:
		stop()
		return
	action = kind
	cut = clampi(segment, 0, 3)
	aim = direction.normalized()
	elapsed = time
	if actor:
		actor.visible = false
	queue_redraw()


func stop() -> void:
	if action == IDLE:
		return
	action = IDLE
	elapsed = 0.0
	if actor:
		actor.visible = true
	queue_redraw()


# 跨过接触时刻仅返回一次动作类型，低帧率越过整段动作也能正确结算。
func advance(delta: float) -> int:
	if action == IDLE:
		return IDLE
	var hit := action if elapsed < contact_time() and elapsed + delta >= contact_time() else IDLE
	elapsed += delta
	if elapsed >= duration():
		stop()
	else:
		queue_redraw()
	return hit


func _draw() -> void:
	if action == IDLE:
		if _column >= 49 or weapon in ["none", "twin_lance"]:
			return
		var grip := _hand(display_dir, _column)
		var side := -1.0 if grip.x < 0 else 1.0
		var trailing := _column >= 24 and _column <= 34
		var tilt := side * .27 if trailing else 0.
		if weapon == "wood_bow":
			_bow(grip, _rest_angle(grip) + tilt, 0.0, .84)
			_fist(grip)
		elif weapon == "tide_sword":
			_sword(grip, Vector2(side, 0.55).angle() - tilt)
		return
	if weapon == "twin_lance":
		_lance()
	elif weapon == "wood_bow":
		_shoot()
	else:
		_swing()


func _hand(direction: int, column: int) -> Vector2:
	var point := Art.Traveler.hand(mini(direction, 8 - direction), column)
	return Vector2(-point.x, point.y) if direction > 4 else point


func _rest_angle(grip: Vector2) -> float:
	# 弓弦靠近身体，外侧弓梢绕开脸部。
	return Vector2(signf(grip.x), .8).angle()


func facing_index(direction: Vector2) -> int:
	return posmod(roundi((PI * 0.5 - direction.angle()) / (PI * 0.25)), 8)


# 连段有各自的预备、接触和回收姿态。保持重心直立，仅旋转独立的月弧和突刺光效。
func _lance() -> void:
	var look := view_aim()
	var facing := facing_index(look)
	var flip := Vector2(-1 if facing > 4 else 1, 1)
	var shot := lance_shot()
	var f := mini(floori(elapsed * shot[1] / duration() + .00001), shot[1] - 1)
	var index: int = shot[0] + f
	var row := mini(facing, 8 - facing)
	var subrow := Art.Traveler.STRIKE_ROWS.find(row)
	var flash: bool = f == shot[2] or f == shot[2] + 1
	if flash and look.y < -.35:
		_lance_flash(index, look, flip)
	draw_set_transform(Vector2.ZERO, 0, flip)
	if f >= shot[1] - 1 or (f == 0 and index in [0,31,45]):
		var still := Art.hero_frame(row, Art.Stride.STILL, Art.Traveler.LANCE)
		draw_texture(still, -Art.Traveler.ORIGIN)
	elif subrow >= 0:
		var baked := Art.Traveler.STRIKE_START + subrow * Art.Traveler.STRIKE_COUNT + index
		draw_texture(Art.traveler_cell(baked), -Art.Traveler.ORIGIN)
	else:
		draw_texture(Art.lance_frame(index), -Art.Traveler.ATTACK_ORIGIN)
	if flash and look.y >= -.35:
		_lance_flash(index, look, flip)
	draw_set_transform(Vector2.ZERO)


func _lance_flash(index: int, look: Vector2, flip: Vector2) -> void:
	var anchor := Vector2(0, -20 if index >= 16 else -37)
	var angle := look.angle() - (PI if flip.x < 0 else 0.)
	draw_set_transform(anchor, angle, flip)
	draw_texture(Art.lance_frame(index, true), -Art.Traveler.ATTACK_ORIGIN - anchor)
	draw_set_transform(Vector2.ZERO)


# 弓、短剑和徒手的双脚沿用当前步幅。腰带重叠六行，俯身时不会断开。
func _body(facing: int, lean: Vector2) -> void:
	var row := mini(facing, 8 - facing)
	var body := Art.hero_frame(row, _column, Art.Traveler.COMBAT)
	var flip := Vector2(-1 if facing > 4 else 1, 1)
	var origin := Art.Traveler.ORIGIN
	var size := Vector2(Art.Traveler.SIZE)
	var waist := Vector2(0, 63)
	draw_set_transform(Vector2.ZERO, 0, flip)
	draw_texture_rect_region(body, Rect2(waist - origin, size - waist), Rect2(waist, size - waist))
	draw_set_transform(lean.round(), 0, flip)
	var upper := Vector2(size.x, waist.y + 6)
	draw_texture_rect_region(body, Rect2(-origin, upper), Rect2(Vector2.ZERO, upper))
	draw_set_transform(Vector2.ZERO)


func _arm(shoulder: Vector2, hand: Vector2, bend: Vector2) -> void:
	var elbow := shoulder.lerp(hand, 0.5) + bend
	# 分段绘制并用圆肘连接，屈肘时不会在折线拐角处拉出尖刺。
	for ink in [INK, CLOTH]:
		var width := 6.3 if ink == INK else 4.8
		draw_line(shoulder, elbow, ink, width)
		draw_circle(elbow, width * 0.5, ink)
		draw_line(elbow, hand, ink, width)
	draw_line(shoulder + Vector2.UP, elbow + Vector2.UP, Color("524e5c"), 1.1)
	draw_line(elbow + Vector2.DOWN, hand + Vector2.DOWN, Color("23212e"), 1.5)
	var cuff := hand.move_toward(elbow, 3)
	var across := elbow.direction_to(hand).orthogonal() * 2.3
	draw_line(cuff - across, cuff + across, Color("623127"), 2.8)
	draw_line(cuff - across + Vector2.UP, cuff + across + Vector2.UP, GOLD, 1.0)


func _fist(grip: Vector2) -> void:
	draw_rect(Rect2(grip.round() - Vector2(2,2),Vector2(5,5)),INK)
	draw_rect(Rect2(grip.round() - Vector2(1,1),Vector2(3,3)),Color("f5d7d3"))


func _sword(grip: Vector2, angle: float) -> void:
	draw_set_transform(grip, angle)
	draw_texture(Art.equipment_icon("tide_sword"), Vector2(-6, -6))
	draw_set_transform(Vector2.ZERO)
	_fist(grip)


func _bow(grip: Vector2, angle: float, pull: float, size_scale := 1.) -> void:
	draw_set_transform(grip, angle, Vector2.ONE*size_scale)
	var nock := Vector2(-9 - pull, 0)
	var string := PackedVector2Array([Vector2(-9, -15.2), nock, Vector2(-9, 15.2)])
	draw_polyline(string, Color("281b37bb"), 1.8)
	draw_polyline(string, Color("fff2bc"), 0.8)
	draw_texture(Art.equipment_icon("wood_bow"), Vector2(-16, -22))
	draw_set_transform(Vector2.ZERO)


func _shoot() -> void:
	var look := view_aim()
	var release := contact_time()
	var raised := smoothstep(0, release * 0.62, elapsed) * (1 - smoothstep(release + 0.07, duration(), elapsed))
	var pull := 11.0 * smoothstep(0.0, release * 0.93, elapsed)
	var recoil := 0.0
	if elapsed >= release:
		var t := elapsed - release
		recoil = exp(-t * 23.0)
		pull = -1.7 * cos(t * 105.0) * recoil
	var facing := facing_index(look)
	var rest := _hand(facing, Art.Stride.STILL)
	var angle := lerp_angle(_rest_angle(rest), look.angle(), raised)
	var forward := Vector2.from_angle(angle)
	var reach := 20 - 2.2 * recoil + 7.0 * maxf(0, -look.y)
	var grip := rest.lerp(CHEST + look * reach, raised)
	var nock := grip - forward * (9.0 + pull)
	var draw_hand := nock if elapsed < release else CHEST - look * (4 + 3 * recoil)
	var fingers := Vector2(-rest.x, rest.y).lerp(draw_hand, raised)
	var lean := look * (1.4 - pull * 0.2 - recoil * 2.5) * raised
	var side := -1.0 if look.x < 0 else 1.0
	var near := CHEST + lean + Vector2(-side * 3.5, -2)
	var far := CHEST + lean + Vector2(side * 3.5, -2)
	if look.y > -0.5:
		_body(facing, lean)
	_arm(far, grip, Vector2(side * 1.6, 1.6))
	_arm(near, fingers, Vector2(-side * 3.5, -0.8))
	_bow(grip, angle, pull, lerpf(.84,1.,raised))
	if elapsed < release and raised > 0.25:
		draw_set_transform(nock + forward * 10, angle)
		Arrow.paint(self, Color(Color.WHITE, smoothstep(0.25, 0.5, raised)))
		if action == SPECIAL:
			for i in [-1, 1]:
				var spread: float = angle + i * 0.24
				draw_set_transform(nock + Vector2.from_angle(spread) * 10, spread)
				Arrow.paint(self, Color(0.5, 1, 1, raised * 0.8))
		draw_set_transform(Vector2.ZERO)
	_fist(grip)
	_fist(fingers)
	if look.y <= -0.5:
		_body(facing, lean)


func _swing() -> void:
	var look := view_aim()
	var special := action == SPECIAL
	var armed := weapon == "tide_sword"
	var side := -1.0 if look.x < 0 else 1.0
	var chop := armed and not special and cut == 2
	var rising := armed and not special and cut == 3
	var reverse := armed and (cut == 1 or rising)
	var sense := -side if reverse else side
	var contact := contact_time()
	var sweep_start := contact - (.105 if special else .082 if chop or rising else .065)
	var sweep_end := contact + (.105 if special else .082 if chop or rising else .065)
	var turn := smoothstep(sweep_start, sweep_end, elapsed)
	var lift := smoothstep(0, sweep_start, elapsed)
	var recover := smoothstep(sweep_end, duration(), elapsed)
	# 横扫与回手共享转向点。下劈时手肘举高，上挑则先沉肩再向上送出。
	var arc := 6.45 if special else 2.94 if chop else 3.18 if rising else 2.36
	var windup := arc * .5
	var angle := look.angle() + sense * (arc * turn - windup)
	var blade := Vector2.from_angle(angle)
	var spin := arc * turn - windup * lift + (TAU - arc + windup) * recover
	var facing := facing_index(look.rotated(sense * spin) if special else look)
	var rest := _hand(facing, Art.Stride.STILL)
	var extend := lift * (1.0 - recover)
	var press := sin(turn * PI)
	var lean := look * (3.2 * press - 1.3) * extend
	if chop or rising:
		lean.y += (1. if chop else -1.) * (turn * 3.0 - 1.4) * extend
		lean.y = clampf(lean.y, -2.0, 2.0)
	var heel := Vector2.ZERO
	if chop or rising:
		heel.y = lerpf(-6., 4., turn) * (1. if chop else -1.)
	elif special and cut == 1:
		heel.y = -4. * (1. - turn)
	elif armed and not special:
		heel.y = 2. * (turn - .5) * sense
	var grip := rest.lerp(CHEST + lean + heel + _reach(angle), extend)
	var wrist := lerp_angle(Vector2(signf(rest.x), 0.55).angle(), angle, extend)
	var arm_side := signf(rest.x)
	var offhand := CHEST + lean - blade * (5 * extend) + Vector2(-5 * arm_side, 5)
	_arm(CHEST + lean + Vector2(-arm_side * 3, -2), offhand, Vector2(-arm_side * 2, 1))
	_fist(offhand)
	var behind := blade.y < -0.55 and (special or look.y < -0.4)
	if not behind:
		_body(facing, lean)
	var shoulder := CHEST + lean + Vector2(3.5 * arm_side, -2)
	_arm(shoulder, grip, Vector2(-sense, 2.8))
	if turn > 0 and recover < 0.85:
		var length := minf(turn * arc, 3.9 if special else 2.12 if chop or rising else 1.55)
		_trail(grip - _reach(wrist), wrist, sense * length, 1 - recover / 0.85)
	if chop and turn > .77:
		_breakers(look, (elapsed - contact - .03) / .15)
	if armed:
		_sword(grip, wrist)
	else:
		_fist(grip)
	if behind:
		_body(facing, lean)


# 普攻时手腕的转动幅度大于肩膀，抬剑时手留在身前。战技随全身转动。
func _reach(angle: float) -> Vector2:
	var look := view_aim()
	var arm_angle := angle if action == SPECIAL else lerp_angle(look.angle(), angle, 0.5)
	var reach := 20.
	if weapon == "tide_sword":
		reach = 17. if action == SPECIAL else float([14., 16., 18., 15.][cut])
	return Vector2.from_angle(arm_angle) * reach


func _breakers(look: Vector2, t: float) -> void:
	if t < 0. or t >= 1.:
		return
	var origin := Vector2(0., 5.) + look * Vector2(27., 15.)
	for i in 7:
		var side := 1. if i % 2 else -1.
		var height := 5. + i * 1.7
		var point := origin + Vector2(side * (4. + i * 1.3) * t, -height * t * (2. - t))
		var tint := Color("a6faff") if i % 3 else Color("fff6c1")
		draw_line(point.round(), point.round() + Vector2(-side, 3. * (1. - t)), Color(tint, 1. - t), 1.3)


# 沿刀尖已扫过的轨迹向后收尖。
func _trail(center: Vector2, angle: float, span: float, opacity: float) -> void:
	if absf(span) < 0.015:
		return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var special := action == SPECIAL
	var length := 23.0 if weapon == "tide_sword" else 19.0 if special else 3.0
	for i in 19:
		var progress := i / 18.0
		var step_angle := angle - span * (1.0 - progress)
		var ray := Vector2.from_angle(step_angle)
		var tip := center + _reach(step_angle) + ray * length
		outer.append(tip)
		inner.append(tip - ray * (10 if special else 6) * progress)
	var tint := Color("ffe27a") if special else Color("66e9ff")
	if special and cut == 1:
		tint = Color("fc914f")
	elif not special and cut >= 2:
		tint = Color("55aaff") if cut == 2 else Color("70ffd8")
	# 每段按弧长拆成独立三角形。急转时两侧轨迹可能相交，不能把整道残光当成简单多边形。
	for i in range(1, outer.size()):
		var shade := Color(tint, (.18 + i * .023) * opacity)
		_triangle(outer[i-1], outer[i], inner[i], shade)
		_triangle(outer[i-1], inner[i], inner[i-1], shade)
	draw_polyline(outer, Color(tint, opacity), 2.0)
	draw_polyline(outer.slice(9), Color(1, 1, 1, opacity), 1.0)
	if weapon == "tide_sword" and absf(span) > 0.5:
		for i: int in [4, 10, 15]:
			var ray := center.direction_to(outer[i])
			var start := outer[i] + ray * (2.0 + i % 3)
			draw_line(start, start + ray.orthogonal() * signf(span) * 3.0, Color(tint, opacity), 1.0)
		var flash := maxf(0.0, 1.0 - absf(elapsed - contact_time()) / 0.052)
		var tip := outer[-1]
		draw_line(tip - Vector2(0, 7) * flash, tip + Vector2(0, 7) * flash, Color(1, 1, 1, flash), 1.5)
		draw_line(tip - Vector2(5, 0) * flash, tip + Vector2(5, 0) * flash, Color(1, 1, 1, flash), 1.5)


func _triangle(a: Vector2, b: Vector2, c: Vector2, ink: Color) -> void:
	if absf((b - a).cross(c - a)) > .001:
		draw_colored_polygon(PackedVector2Array([a, b, c]), ink)
