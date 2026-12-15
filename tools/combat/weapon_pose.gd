extends Node2D
## 场景、联机镜像和行囊共用同一套握点。这里只推进动作，不生成伤害或投射物。

const Art := preload("res://tools/tide_art.gd")
const Arrow := preload("res://tools/arrow.gd")
const BOW := preload("res://assets/tide/wood_bow.png")
const SWORD := preload("res://assets/tide/tide_sword.png")
const IDLE := 0
const BASIC := 1
const SPECIAL := 2
const CHEST := Vector2(0, -13)
const INK := Color("211529")
const CLOTH := Color("643c7e")
const GOLD := Color("f1c169")
# 每个步行帧中，手指下方第一条完整衣摆的左右轮廓（相对脚底，原图像素）。
# 斜向迈步会把袍角甩到一侧，不能按站立帧的腰宽直接裁掉上半段。
const HEM := [
	[Vector2(-43, 47), Vector2(-43, 42), Vector2(-43, 45), Vector2(-47, 43)],
	[Vector2(-51, 49), Vector2(-50, 40), Vector2(-44, 53), Vector2(-51, 45)],
	[Vector2(-53, 29), Vector2(-36, 35), Vector2(-51, 29), Vector2(-43, 39)],
	[Vector2(-57, 28), Vector2(-44, 38), Vector2(-43, 32), Vector2(-38, 39)],
	[Vector2(-43, 44), Vector2(-43, 42), Vector2(-42, 46), Vector2(-41, 43)]
]
# 原图的近侧手掌相对脚底的位置，依次为南、东南、东、东北、北。静止用第二列。
const HANDS := [
	[Vector2(-8, -8), Vector2(-8.4, -6.2), Vector2(-8, -8), Vector2(-7.6, -6.4)],
	[Vector2(-7.6, -6.4), Vector2(-5.6, -5.6), Vector2(-4.2, -6.2), Vector2(-3.2, -7.4)],
	[Vector2(2.2, -5.2), Vector2(3.4, -5), Vector2(5.4, -5.4), Vector2(3.2, -5.6)],
	[Vector2(8.6, -6.2), Vector2(6.4, -6.6), Vector2(9.4, -7.6), Vector2(7.6, -6.4)],
	[Vector2(7.6, -8.4), Vector2(7.6, -7.6), Vector2(8, -7.4), Vector2(8.4, -6.8)]
]

var actor: AnimatedSprite2D
var weapon := "none"
var action := IDLE
var aim := Vector2.RIGHT
var elapsed := 0.0
var _dir := 0
var _column := 1


func carry(id: String, direction: int, column: int) -> void:
	if weapon == id and _dir == direction and _column == column:
		return
	if weapon != id:
		stop()
	weapon = id
	_dir = direction
	_column = column
	queue_redraw()


func contact_time() -> float:
	if weapon == "wood_bow":
		return 0.22 if action == SPECIAL else 0.16
	if action == SPECIAL:
		return 0.16
	return 0.12 if weapon == "tide_sword" else 0.08


func duration() -> float:
	if action == SPECIAL:
		return 0.46
	return 0.38 if weapon == "wood_bow" else 0.33


func pose_at(kind: int, direction: Vector2, time: float) -> void:
	if kind == IDLE:
		stop()
		return
	action = kind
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
		var grip := _hand(_dir, _column)
		var side := -1.0 if grip.x < 0 else 1.0
		if weapon == "wood_bow":
			_bow(grip, _rest_angle(grip), 0.0)
			_fist(grip)
		elif weapon == "tide_sword":
			_sword(grip, Vector2(side, 0.55).angle())
		return
	if weapon == "wood_bow":
		_shoot()
	else:
		_swing()


func _hand(direction: int, column: int) -> Vector2:
	var point: Vector2 = HANDS[mini(direction, 8 - direction)][column]
	return Vector2(-point.x, point.y) if direction > 4 else point


func _rest_angle(grip: Vector2) -> float:
	# 握点朝外，弦留在靠身体的一侧。略微上抬，使上弓梢落在肩部。
	return Vector2(signf(grip.x), -0.29).angle()


func _facing(direction: Vector2) -> int:
	return posmod(roundi((PI * 0.5 - direction.angle()) / (PI * 0.25)), 8)


# 头肩随动作倾斜，双脚沿用当前步行帧。腰带和衣摆共用接缝，避免移动中露出背景。
func _body(facing: int, lean: Vector2) -> void:
	var row := mini(facing, 8 - facing)
	var flip := Vector2(-1 if facing > 4 else 1, 1)
	var step_flip := Vector2(-1, 1) if (row == 0 or row == 4) and _column >= 2 else flip
	var feet := Vector2(Art.HERO_X[_column], Art.HERO_FEET[row][_column])
	var top := Vector2(Art.HERO_X[1], Art.HERO_FEET[row][1] - 254)
	draw_set_transform(Vector2.ZERO, 0, step_flip)
	draw_texture_rect_region(Art.HERO_SHEET, Rect2(-15.6, -2.4, 31.2, 15.4),
		Rect2(feet + Vector2(-78, -71), Vector2(156, 77)))
	var hem: Vector2 = HEM[row][_column]
	var belt_center := Vector2(0, -10) + lean * step_flip * 0.5
	var left := Vector2(hem.x * 0.2, -1.8)
	var right := Vector2(hem.y * 0.2, -1.8)
	# 将袖子下方的衣料接回腰带，避开原图上垂下的手。取样与下摆重叠三像素。
	var uv := Rect2(feet + Vector2(hem.x + 2, -71), Vector2(hem.y - hem.x - 4, 3))
	var size := Art.HERO_SHEET.get_size()
	var belt_left := belt_center + Vector2.LEFT * 5
	var belt_right := belt_center + Vector2.RIGHT * 5
	draw_primitive(PackedVector2Array([belt_left, belt_right, right, left]), PackedColorArray([Color.WHITE]),
		PackedVector2Array([uv.position / size, Vector2(uv.end.x, uv.position.y) / size,
			uv.end / size, Vector2(uv.position.x, uv.end.y) / size]), Art.HERO_SHEET)
	draw_line(belt_left, left, INK, 0.9)
	draw_line(belt_right, right, INK, 0.9)
	draw_set_transform(lean * 0.5, 0, flip)
	# 正侧面原图的手挡住腰带，改取同一角色斜侧面不带手臂的衣片。
	var waist := 1 if row == 2 else row
	var belt := Vector2(Art.HERO_X[1] + (5 if waist == 1 else 0), Art.HERO_FEET[waist][1] - 144)
	draw_texture_rect_region(Art.HERO_SHEET, Rect2(-5.0, -17, 10, 8.4),
		Rect2(belt + Vector2(-20, 0), Vector2(40, 42)))
	draw_set_transform(lean, 0, flip)
	draw_texture_rect_region(Art.HERO_SHEET, Rect2(-15.6, -39, 31.2, 24),
		Rect2(top + Vector2(-78, 0), Vector2(156, 120)))
	draw_set_transform(Vector2.ZERO)


func _arm(shoulder: Vector2, hand: Vector2, bend: Vector2) -> void:
	var elbow := shoulder.lerp(hand, 0.5) + bend
	# 分段绘制并用圆肘连接，屈肘时不会在折线拐角处拉出尖刺。
	for ink in [INK, CLOTH]:
		var width := 6.3 if ink == INK else 4.8
		draw_line(shoulder, elbow, ink, width)
		draw_circle(elbow, width * 0.5, ink)
		draw_line(elbow, hand, ink, width)
	draw_line(shoulder + Vector2.UP, elbow + Vector2.UP, Color("9663a8"), 1.1)
	draw_line(elbow + Vector2.DOWN, hand + Vector2.DOWN, Color("49295e"), 1.5)
	var cuff := hand.move_toward(elbow, 3)
	var across := elbow.direction_to(hand).orthogonal() * 2.3
	draw_line(cuff - across, cuff + across, GOLD, 1.8)


func _fist(grip: Vector2) -> void:
	draw_texture_rect_region(Art.HERO_SHEET, Rect2(grip - Vector2(2.6, 2.2), Vector2(5.2, 4.4)),
		Rect2(340, 188, 26, 22))


func _sword(grip: Vector2, angle: float) -> void:
	draw_set_transform(grip, angle)
	draw_texture_rect(SWORD, Rect2(-5.5, -5, 30, 10), false)
	draw_set_transform(Vector2.ZERO)
	_fist(grip)


func _bow(grip: Vector2, angle: float, pull: float) -> void:
	draw_set_transform(grip, angle)
	var nock := Vector2(-9 - pull, 0)
	var string := PackedVector2Array([Vector2(-9, -15.2), nock, Vector2(-9, 15.2)])
	draw_polyline(string, Color("281b37bb"), 1.8)
	draw_polyline(string, Color("fff2bc"), 0.8)
	draw_texture_rect(BOW, Rect2(-17.5, -18, 24, 36), false)
	draw_set_transform(Vector2.ZERO)


func _shoot() -> void:
	var release := contact_time()
	var raised := smoothstep(0, release * 0.62, elapsed) * (1 - smoothstep(release + 0.07, duration(), elapsed))
	var pull := 11.0 * smoothstep(0.0, release * 0.93, elapsed)
	var recoil := 0.0
	if elapsed >= release:
		var t := elapsed - release
		recoil = exp(-t * 23.0)
		pull = -1.7 * cos(t * 105.0) * recoil
	var facing := _facing(aim)
	var rest := _hand(facing, 1)
	var angle := lerp_angle(_rest_angle(rest), aim.angle(), raised)
	var forward := Vector2.from_angle(angle)
	var reach := 15 - 2.2 * recoil + 7.0 * maxf(0, -aim.y)
	var grip := rest.lerp(CHEST + aim * reach, raised)
	var nock := grip - forward * (9.0 + pull)
	var draw_hand := nock if elapsed < release else CHEST - aim * (4 + 3 * recoil)
	var fingers := Vector2(-rest.x, -6).lerp(draw_hand, raised)
	var lean := aim * (1.4 - pull * 0.2 - recoil * 2.5) * raised
	var side := -1.0 if aim.x < 0 else 1.0
	var near := CHEST + lean + Vector2(-side * 3.5, -2)
	var far := CHEST + lean + Vector2(side * 3.5, -2)
	if aim.y > -0.5:
		_body(facing, lean)
	_arm(far, grip, Vector2(side * 1.6, 1.6))
	_arm(near, fingers, Vector2(-side * 3.5, -0.8))
	_bow(grip, angle, pull)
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
	if aim.y <= -0.5:
		_body(facing, lean)


func _swing() -> void:
	var special := action == SPECIAL
	var armed := weapon == "tide_sword"
	var side := -1.0 if aim.x < 0 else 1.0
	var contact := contact_time()
	var sweep_start := contact - (0.09 if special else 0.065)
	var sweep_end := contact + (0.12 if special else 0.065)
	var turn := smoothstep(sweep_start, sweep_end, elapsed)
	var lift := smoothstep(0, sweep_start, elapsed)
	var recover := smoothstep(sweep_end, duration(), elapsed)
	var arc := 6.45 if special else 2.85
	var windup := arc * (0.395 if special else 0.5)
	var angle := aim.angle() + side * (arc * turn - windup)
	var blade := Vector2.from_angle(angle)
	var spin := arc * turn - windup * lift + (TAU - arc + windup) * recover
	var facing := _facing(aim.rotated(side * spin) if special else aim)
	var rest := _hand(facing, 1)
	var extend := lift * (1.0 - recover)
	var lean := aim * (3.2 * sin(turn * PI) - 1.3) * extend
	var grip := rest.lerp(CHEST + lean + _reach(angle), extend)
	var wrist := lerp_angle(Vector2(signf(rest.x), 0.55).angle(), angle, extend)
	var arm_side := signf(rest.x)
	var offhand := CHEST + lean - blade * (5 * extend) + Vector2(-5 * arm_side, 5)
	_arm(CHEST + lean + Vector2(-arm_side * 3, -2), offhand, Vector2(-arm_side * 2, 1))
	_fist(offhand)
	var behind := blade.y < -0.55 and (special or aim.y < -0.4)
	if not behind:
		_body(facing, lean)
	var shoulder := CHEST + lean + Vector2(3.5 * arm_side, -2)
	_arm(shoulder, grip, Vector2(-side, 2.8))
	if turn > 0 and recover < 0.85:
		var length := minf(turn * arc, 3.9 if special else 1.55)
		_trail(CHEST + lean, angle, side * length, 1 - recover / 0.85)
	if armed:
		_sword(grip, wrist)
	else:
		_fist(grip)
	if behind:
		_body(facing, lean)


# 普攻时手腕的转动幅度大于肩膀，抬剑时手留在身前。战技随全身转动。
func _reach(angle: float) -> Vector2:
	var arm_angle := angle if action == SPECIAL else lerp_angle(aim.angle(), angle, 0.5)
	return Vector2.from_angle(arm_angle) * (11.0 if weapon == "tide_sword" else 15.0)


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
		if i > 0:
			inner.append(tip - ray * (10 if special else 6) * progress)
	var tint := Color("ffe27a") if special else Color("66e9ff")
	inner.reverse()
	draw_colored_polygon(outer + inner, Color(tint, 0.50 * opacity))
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
