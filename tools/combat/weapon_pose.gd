extends Node2D
## 场景、联机镜像和行囊共用同一套握点。这里只推进动作，不生成伤害或投射物。

const Art := preload("res://tools/tide_art.gd")
const Arrow := preload("res://tools/arrow.gd")
const Targeting := preload("res://tools/combat/targeting.gd")
const ArtStroke := preload("res://tools/combat/strike_art.gd")
const Shot := preload("res://tools/combat/shot.gd")
const IDLE := 0
const BASIC := 1
const SPECIAL := 2
const CHEST := Shot.CHEST
const WORLD_CHEST := Art.Traveler.WORLD_OFFSET + CHEST * Art.Traveler.WORLD_SCALE
# 每段的首格、格数、命中格。衔接破晓时跳过蓄力三格，沿用独立的速击收势。
const LANCE_SHOTS := [[0, 8, 2], [8, 8, 1], [16, 7, 1], [23, 8, 2], [31, 14, 8], [45, 11, 5]]
const LANCE_LINK := [4, 3, 3, 4] # 连按下一击时只演出这部分，其余帧留给松键收招。
const LANCE_FPS := 10.
const SHAFT_REACH := 40. # 实体枪杆沿用原握距，向前的枪芒补足攻击距离。
const Rig := Art.Traveler
const Pose := Rig.Pose
const INK := Color("101525")
const CLOTH := Color("253957")
const GOLD := Color("eda647")
const CONTACTS := [.12, .105, .174, .145]
var actor: AnimatedSprite2D
var weapon := "none"
var action := IDLE
var cut := 0
var aim := Vector2.RIGHT
var flight := Vector2.ZERO
var elapsed := 0.0
var display_dir := 0
# 地面上的步幅轴。倒退时动画反放，腿仍朝前。
var tracking := false
var _side_step := false
var travel := Vector2.ZERO:
	set(value):
		if not travel.is_equal_approx(value):
			travel = value
			_sync_body()
			queue_redraw()
var _column := Art.Stride.STILL
# 行囊、导出素材和残影可以直接使用屏幕坐标。场景和倒影使用同一套投影。
var _bearing := INF
var _pitch := .5
var _scale := 1.


func set_bearing(angle: float, pitch := .5, factor := 1.) -> void:
	if angle != _bearing or pitch != _pitch or factor != _scale:
		_bearing = angle
		_pitch = pitch
		_scale = factor
		_sync_body()
		queue_redraw()


func plane() -> Transform2D:
	if _bearing==INF: return Transform2D.IDENTITY
	var a := Vector2.from_angle(_bearing)*_scale
	return Transform2D(Vector2(a.x,a.y*_pitch),Vector2(-a.y,a.x*_pitch),Vector2.ZERO)


func view_aim() -> Vector2:
	if weapon=="wood_bow": return Shot.view_dir(aim,plane(),flight)
	return screen_direction(aim)


func screen_direction(direction: Vector2) -> Vector2:
	if _bearing == INF:
		return direction
	return (direction.rotated(_bearing)*Vector2(1.,_pitch)).normalized()


func carry(id: String, direction: int, column: int, locked := false) -> void:
	if weapon == id and display_dir == direction and _column == column and tracking == locked:
		return
	if weapon != id:
		stop()
	weapon = id
	display_dir = direction
	_column = column
	tracking = locked
	_sync_body()
	queue_redraw()


func _sync_body() -> void:
	var walking := _column in Art.Stride.CLIPS.walk or _column in Art.Stride.CLIPS.run
	_side_step = tracking and walking and not travel.is_zero_approx() and _foot_direction() != display_dir
	if actor:
		actor.visible = action == IDLE and not _side_step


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
	_sync_body()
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
		if (_column >= 49 and _column <= 64) or (not _side_step and weapon in ["none", "twin_lance"]):
			return
		var grip := _hand(display_dir, _column)
		var side := signf(grip.x)
		if _side_step:
			_strafe(grip, side)
		var trailing := _trailing()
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
	elif weapon=="tide_sword":
		_sabre()
	else:
		_unarmed()


func _hand(direction: int, column: int) -> Vector2:
	var point := Art.Traveler.hand(mini(direction, 8 - direction), column)
	return Vector2(-point.x, point.y) if direction > 4 else point


func _rest_angle(grip: Vector2) -> float:
	# 弓弦靠近身体，外侧弓梢绕开脸部。
	return Vector2(signf(grip.x), .8).angle()


func _strafe(grip: Vector2, side: float) -> void:
	# 锁敌横移时即使尚未出招，脚也沿地面速度行走，肩和握点朝向目标。
	var pose := Rig.stance(mini(display_dir,8-display_dir),_column)
	var shoulders := _shoulders(display_dir, Vector2.ZERO)
	var other := Vector2(pose.left) + Vector2(Rig.FEET) - Rig.ORIGIN
	if display_dir > 4:
		other.x *= -1.
	_arm(shoulders + Vector2(-side*6.,1.), other, Vector2(-side*3.,4.))
	_fist(other)
	_body(display_dir, Vector2.ZERO)
	_arm(shoulders + Vector2(side*6.,1.), grip, Vector2(-side*4.,4.))
	if weapon == "twin_lance":
		var axis := Vector2.from_angle(pose.grip_angle)
		if display_dir > 4:
			axis.x *= -1.
		ArtStroke.spear(self,grip-axis*18.,grip,grip+axis*48.,false,0.,pose.sway)
	if weapon in ["twin_lance","none"]:
		_fist(grip)


func facing_index(direction: Vector2) -> int:
	return posmod(roundi((PI * 0.5 - direction.angle()) / (PI * 0.25)), 8)


func _trailing() -> bool:
	return _column in Art.Stride.CLIPS.run or _column in [24,31,32,33,34,79]


# 起势、发力、收势在命中时间两侧采样，走跑中绝不替换下半身的画格。
func _body_index() -> int:
	var frame := Pose.body_index(_column)
	if frame != Pose.IDLE or action == IDLE:
		return frame
	var contact := contact_time()
	if elapsed < minf(.024, contact * .22) or elapsed > lerpf(contact, duration(), .72):
		return Pose.IDLE
	var variant := 0
	match weapon:
		"wood_bow": variant = 1
		"twin_lance": variant = 2
		"tide_sword": variant = 3 if action == SPECIAL or cut % 2 else 0
	var stage := 1
	if elapsed < contact * .73:
		stage = 0
	elif elapsed > contact + minf(.08, (duration() - contact) * .35):
		stage = 2
	return Pose.PLACE + 3 * variant + stage


# 握点移向目标时先经过中间朝向，收招时随腕回到行进方向。相差半圈时从近侧转身。
func _turn_to(target: int, amount: float) -> int:
	var delta := wrapi(target - display_dir, -4, 4)
	if delta == -4 and display_dir > 4:
		delta = 4
	return posmod(display_dir + roundi(delta * amount), 8)


func _foot_direction() -> int:
	if Pose.body_index(_column) == Pose.IDLE:
		return facing_index(view_aim())
	if travel.is_zero_approx():
		return display_dir
	return facing_index(screen_direction(travel))


# 回身出招时让双脚后撤。反向取同一支撑脚的对称相位，保持地面接触，
# 不改变真正的播放进度，也不在上身回旋一圈时原地调转双腿。
func _legs(facing: int, index: int) -> Vector2i:
	var lower := _foot_direction()
	if index < Pose.IDLE and not travel.is_zero_approx():
		var look := facing_index(view_aim()) if action == SPECIAL and weapon == "tide_sword" else facing
		if absi(wrapi(look - lower, -4, 4)) >= 3:
			lower = posmod(lower + 4, 8)
			index = posmod(7 - index, 16) if index < 16 else 16 + posmod(4 - (index - 16), 12)
	return Vector2i(lower, index)


func _shoulders(facing: int, lean: Vector2) -> Vector2:
	var p := Rig.stance(mini(facing, 8 - facing), _body_index(), true)
	var place := Vector2(p.shoulder) + Vector2(Rig.FEET) - Rig.ORIGIN
	if facing > 4:
		place.x *= -1.
	return place + lean.round()


func _cut_height(turn: float) -> float:
	if action==SPECIAL: return -35.+sin(turn*TAU)*4.
	var v := turn*2.-1.
	match cut:
		0: return -21.+v*9.
		1: return -22.-v*10.
		2: return -27.+v*25.-12.*maxf(0.,-v)
		_: return -26.-v*26.-10.*maxf(0.,v)


func swing_half_time() -> float:
	return .126 if action==SPECIAL else (.093 if cut>=2 else .073)


func swing_turn() -> float:
	var lead := swing_half_time()
	return smoothstep(contact_time()-lead,contact_time()+lead,elapsed)


func sweep_side() -> float:
	return -1. if cut%2 else 1.


func _ray_at(turn: float,sense: float) -> Vector2:
	var angle := turn*TAU if action==SPECIAL else (turn*2.-1.)*Targeting.SWORD_HALF_ANGLE
	return aim.rotated(angle*sense)


func _edge_at(turn: float,sense: float) -> Vector2:
	var edge := Targeting.reach(weapon,action==SPECIAL)
	var offset := plane().basis_xform(_ray_at(turn,sense)*edge)
	# 一次横扫保持同一握剑高度，回旋走略倾斜的整圆，避免剑光在后脑处折弯。
	if action==SPECIAL:
		offset.y=offset.y*1.48-35.
		return offset
	var lift := smoothstep(.32,.98,-view_aim().y)
	var y := lerpf(_cut_height(turn),-58.+(_cut_height(turn)+25.)*.36,lift)
	return Vector2(0,minf(y,5.))+offset


func _sabre() -> void:
	var look := view_aim()
	var special := action==SPECIAL
	var sign_x := -1. if look.x<0. else 1.
	var sense := sweep_side()
	var contact := contact_time()
	var lead := swing_half_time()
	var opening := contact-lead
	var ending := contact+lead
	var lifted := smoothstep(0.,opening,elapsed)
	var turn := swing_turn()
	var recover := smoothstep(ending,duration(),elapsed)
	var weight := lifted*(1.-recover)
	var press := sin(turn*PI)
	var strong := weight*press
	var blade := plane().basis_xform(_ray_at(turn,sense)).normalized()
	var body_angle := turn*TAU*sense if special else (turn-.5)*.91*sense*weight
	var body_aim := screen_direction(aim.rotated(body_angle))
	var facing := _turn_to(facing_index(body_aim), weight)
	if special or weight < .8:
		sign_x = -1. if facing > 4 else 1.
	var lean := look*(3.2*press-1.1)*weight
	lean.y=clampf(lean.y+weight*(1.5 if cut==3 else -1.)+strong*.9,-2.5,2.8)
	var shoulders := _shoulders(facing,lean)
	var shoulder := shoulders+Vector2(sign_x*5.,1.)
	var counter := shoulders+Vector2(-sign_x*5.,1.)
	var rest := _hand(display_dir,_column)
	var rest_blade := Vector2(signf(rest.x),.55).rotated(-signf(rest.x)*.27 if _trailing() else 0.).normalized()
	var contact_tip := _edge_at(turn,sense)
	var reach := shoulder.direction_to(contact_tip)
	var hand := shoulder+reach*clampf(shoulder.distance_to(contact_tip)*.38,9.,18.)
	hand.y+=clampf((_cut_height(turn)+36.)*.23,-6.,5.)
	var grip := rest.lerp(hand,weight)
	# 收招时让刀身绕腕转回，避免刃尖直线穿过握点导致武器缩成一点。
	var edge_angle := lerp_angle(rest_blade.angle(),hand.direction_to(contact_tip).angle(),weight)
	var tip := grip+Vector2.from_angle(edge_angle)*lerpf(27.,hand.distance_to(contact_tip),weight)
	var free := counter+Vector2(-sign_x*8.,12.).lerp(-blade*12.+Vector2(-sign_x*7.,8.),weight)
	var behind := blade.y<-.45 and body_aim.y<-.18
	var flash := 1.-smoothstep(.004,.060,absf(elapsed-contact))
	var tint: Color = Color("ffca58") if special else [Color("4deaff"),Color("6dfcdf"),Color("56bcff"),Color("80fdeb")][cut]
	_arm(counter,free,Vector2(-sign_x*3.,3.))
	_fist(free)
	if not behind: _body(facing,lean)
	if turn>.004 and recover<.86:
		var tips := PackedVector2Array()
		var inside := PackedVector2Array()
		var length := minf(turn,.56 if special else .70)
		var fade := 1.-smoothstep(.0,.86,recover)
		for j in 26:
			var f := float(j)/25.
			var part := turn-length*(1.-f)*fade
			var p := _edge_at(part,sense)
			var radial := plane().basis_xform(_ray_at(part,sense))
			tips.append(p)
			if special: radial.y*=1.48
			inside.append(p-radial*(13. if special else 10.)*f*fade)
		ArtStroke.wake(self,tips,inside,tint,fade)
	_arm(shoulder,grip,Vector2(-sense*2.,2.9-strong))
	ArtStroke.steel(self,grip,tip,flash)
	_fist(grip)
	if behind: _body(facing,lean)
	if not behind or tip.y< -73.: ArtStroke.star(self,tip,flash,tint,8. if special else 6.)
	if not special and cut==2 and turn>.6:
		_breakers(plane().basis_xform(aim*Targeting.SWORD_REACH),(elapsed-contact-.01)/.19)


## 长枪跨步后前手定向，后手送杆。枪头、突刺尾迹和地面通道沿同一根世界轴。
func _lance() -> void:
	var special := action==SPECIAL
	var look := view_aim()
	var contact := contact_time()
	var after := elapsed-contact
	var lead := minf(contact*.74,.13 if special else .103)
	var lift := smoothstep(0.,contact-lead,elapsed)
	var lunge := smoothstep(contact-lead,contact,elapsed)
	var withdraw := smoothstep(.036,.20 if not special else .23,after)
	var recovery := smoothstep(.095,duration()-contact,after)
	var weight := lift*(1.-recovery)
	var thrust := lunge*(1.-withdraw)
	var facing := _turn_to(facing_index(look), weight)
	var side := -1. if look.x<0. else 1.
	var cross_side := side*(-1. if cut%2 else 1.)
	var right := Vector2(-look.y,look.x)
	var reach := Targeting.reach(weapon,special)
	var ground := plane()
	var world_forward := ground.basis_xform(aim)
	var lateral := ground.basis_xform(Vector2(-aim.y,aim.x))
	var edge := world_forward*reach
	var lean := look*clampf(4.4*thrust-1.8*weight,-1.65,3.25)
	lean.y=clampf(lean.y+1.8*weight,-2.6,2.7)
	# 迎面出枪时枪尾从肩侧经过，末端仍落在同一条判定线的远端。
	var shift := Vector2(side * 10.5 * smoothstep(.48, .99, look.y), 0.)
	var chest := CHEST+lean+Vector2(0,8.)+shift*weight
	var angle: float = [.49,-.51,.14,-.18][cut]
	if special: angle=-.12
	var wind := weight*(1.-lunge)
	var ready := screen_direction(aim.rotated(angle*side*(1.-smoothstep(.01,.15,after)*1.48)))
	var rest := _hand(display_dir,_column)
	var rest_pose := Rig.stance(mini(display_dir,8-display_dir),_column)
	var rest_dir := Vector2.from_angle(rest_pose.grip_angle)
	if display_dir>4: rest_dir.x*=-1.
	var grip_axis := Vector2.from_angle(lerp_angle(lerp_angle(rest_dir.angle(),ready.angle(),weight),look.angle(),thrust))
	var lift_y := 9. if cut==2 else (-8. if cut==3 else 0.)
	var line := chest+right*(side*2.)+Vector2(0,lift_y*wind)
	var hold := rest.lerp(line-grip_axis*(6.+wind*10.)+look*(thrust*13.),weight)
	var idle := hold+grip_axis*lerpf(48.,clampf(world_forward.length()*38.,36.,55.),weight)
	var far_side := smoothstep(.29,.98,-look.y)
	var height := lerpf(-13.,-58.,far_side)
	var draw_tip := Vector2(0,height)+edge
	var source := Vector2(0,-34.)+shift
	var shaft := minf(1.,SHAFT_REACH/reach)
	var at := source.lerp(draw_tip,shaft)
	var tip := idle.lerp(at,thrust)
	var axis := hold.direction_to(tip)
	var front := hold+axis*minf(18.,hold.distance_to(tip)*.43)*weight
	var rear := hold-axis*lerpf(18.,8.,weight)
	var shoulders := _shoulders(facing,lean)
	var shoulder := shoulders+Vector2(side*5.,1.)
	var other := shoulders+Vector2(-side*5.,1.)
	var behind := look.y<-.32
	var flash := lunge*(1.-smoothstep(.0,.085,absf(after)))
	var accent := Color("ffcd65") if special else Color("6be3ff")
	if not behind: _body(facing,lean)
	_arm(other,rear,Vector2(-side*4.,4.))
	if after>=-lead and after<.15:
		var strength := lunge*(1.-smoothstep(.024,.15,after))
		var width := Targeting.half_width(special)
		var extent := lerpf(shaft,1.,lunge)
		for flank: float in [-1.,1.]:
			var tips := PackedVector2Array()
			var inner := PackedVector2Array()
			for j in 21:
				var f := float(j)/20.
				var u := (.18+.82*f)*extent
				var sweep := sin(PI*f)
				var off := width*(.88 if special else .73)*sweep*flank
				var p := source.lerp(draw_tip,u)
				tips.append(p+lateral*off)
				inner.append(p+lateral*off*(.49 if special else .63))
			ArtStroke.wake(self,tips,inner,accent,strength*(.93 if special or flank==cross_side else .51))
		# 从实际枪尖送出枪芒，命中时光尖与地面判定带在同一世界距离。
		var far := source.lerp(draw_tip,extent)
		var barb := minf(12./reach,extent-shaft)
		draw_line(tip,far,Color(accent,.36*strength),5. if special else 3.5)
		draw_line(tip,far,Color("fff8ce" if special else "d9ffff",strength),1.7 if special else 1.2)
		for s in [-1.,1.]:
			draw_line(far,far-(draw_tip-source)*barb+lateral*width*(.66 if special else .32)*s*lunge,
				Color(accent,strength),1.9 if special else 1.4)
	_arm(shoulder,front,Vector2(-side*2.,3.3))
	ArtStroke.spear(self,rear,front,tip,special,flash,elapsed*15.)
	_fist(rear)
	_fist(front)
	if behind: _body(facing,lean)
	if not behind or draw_tip.y< -73.: ArtStroke.star(self,draw_tip,flash,accent,8. if special else 5.)

# 两个半格都包含完整的髋部，转肩、前探和踏步不再共用一条裁切线。
func _body(facing: int, lean: Vector2) -> void:
	var index := _body_index()
	var sample := _legs(facing, index)
	var lower := sample.x
	var legs := Art.hero_frame(mini(lower, 8 - lower), sample.y, Rig.COMBAT)
	var coat := Art.hero_frame(mini(facing, 8 - facing), index, Rig.COMBAT)
	draw_set_transform(Vector2.ZERO, 0, Vector2(-1 if lower > 4 else 1, 1))
	draw_texture_rect_region(legs, Rect2(-Rig.BOOT_ANCHOR, Rig.LEGS.size), Rig.LEGS)
	draw_set_transform(lean.round(), 0, Vector2(-1 if facing > 4 else 1, 1))
	draw_texture_rect_region(coat, Rect2(-Rig.COAT_ANCHOR, Rig.COAT.size), Rig.COAT)
	draw_set_transform(Vector2.ZERO)


func _arm(shoulder: Vector2, hand: Vector2, bend: Vector2) -> void:
	# 短臂侧身时收肘，伸直时逐渐减小弯曲量。前臂与护腕始终落在握点轴上。
	var span := hand - shoulder
	var normal := span.normalized().orthogonal()
	if normal.dot(bend) < 0.:
		normal = -normal
	var flex := sqrt(maxf(0., 11.5 * 11.5 - span.length_squared() * .25))
	var elbow := shoulder + span * .49 + (normal * .58 + bend.normalized() * .42) * flex * .77
	for ink in [INK, CLOTH]:
		var width := 8.8 if ink == INK else 6.6
		draw_line(shoulder, elbow, ink, width)
		draw_circle(elbow, width * .5, ink)
		draw_line(elbow, hand, ink, width - 1.3)
	draw_line(shoulder + Vector2.UP * 2., elbow + Vector2.UP * 2., Color("405777"), 1.25)
	var cuff := hand.move_toward(elbow, 3.8)
	var cap := elbow.lerp(cuff, .21)
	var across := elbow.direction_to(hand).orthogonal() * 3.1
	draw_line(cap, cuff, Color("425778"), 4.7)
	draw_line(cap + Vector2.UP, cuff + Vector2.UP, Color("92afbf"), 1.2)
	draw_line(cuff - across, cuff + across, Color("9b522f"), 2.8)
	draw_line(cuff - across + Vector2.UP, cuff + across + Vector2.UP, GOLD, 1.2)
	draw_circle(cap, 1.2, Color("61d8ca"))
	var plate := shoulder.round()
	draw_circle(plate, 5.4, INK)
	draw_circle(plate, 4.3, Color("354d70"))
	draw_rect(Rect2(plate - Vector2(5,0), Vector2(10,4)), INK)
	draw_rect(Rect2(plate - Vector2(4,0), Vector2(8,3)), Color("243651"))
	draw_line(plate + Vector2(-3,-2), plate + Vector2(2,-3), Color("87a7c4"), 1.6)
	draw_line(plate + Vector2(-4,1), plate + Vector2(4,1), Color("bd7a38"), 1.5)
	draw_line(plate + Vector2(-3,1), plate + Vector2(1,1), Color("ffe19b"), 1.)
	draw_rect(Rect2(plate + Vector2(-3,-2),Vector2(2,1)),Color("d7ece1"))


func _fist(grip: Vector2) -> void:
	var at := grip.round()
	draw_circle(at, 3.4, INK)
	draw_rect(Rect2(at - Vector2(2,2),Vector2(4,4)),Color("ac674b"))
	draw_rect(Rect2(at - Vector2(2,2),Vector2(4,2)),Color("efac76"))
	draw_rect(Rect2(at - Vector2(2,1),Vector2(3,2)),Color("ffd693"))
	draw_rect(Rect2(at - Vector2(1,2),Vector2(2,1)),Color("fff1ce"))
	draw_rect(Rect2(at + Vector2(-2,1),Vector2(4,1)),CLOTH)
	draw_rect(Rect2(at + Vector2(1,1),Vector2.ONE),GOLD)


func _sword(grip: Vector2, angle: float) -> void:
	ArtStroke.steel(self,grip,grip + Vector2.from_angle(angle) * 27.,0.)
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
	var facing := _turn_to(facing_index(look), raised)
	var rest := _hand(display_dir, _column)
	var tilt := signf(rest.x)*.27 if _trailing() else 0.
	var angle := lerp_angle(_rest_angle(rest)+tilt, look.angle(), raised)
	var forward := Vector2.from_angle(angle)
	var reach := 21. + absf(look.x) * 4. - 2.2 * recoil + 8.0 * maxf(0, -look.y)
	var grip := rest.lerp(CHEST + look * reach, raised)
	var nock := grip - forward * (9.0 + pull)
	var draw_hand := nock if elapsed < release else CHEST - look * (4 + 3 * recoil)
	var fingers := Vector2(-rest.x, rest.y).lerp(draw_hand, raised)
	var lean := look * (1.4 - pull * 0.2 - recoil * 2.5) * raised
	var side := -1.0 if look.x < 0 else 1.0
	var shoulders := _shoulders(facing,lean)
	var near := shoulders + Vector2(-side * 5., 1.)
	var far := shoulders + Vector2(side * 5., 1.)
	if elapsed<release and raised>.35 and is_instance_valid(actor):
		_guide(raised)
	# 侧向开弓，弦和弓梢在远肩一侧。把脸遮在弦前，拉弦手和箭最后绘制。
	var far_bow := raised > .60 and look.y > -.5 and look.y < .24
	if far_bow:
		_bow(grip, angle, pull, lerpf(.84,1.,raised))
	if look.y > -0.5:
		_body(facing, lean)
	_arm(far, grip, Vector2(side * 1.6, 1.6))
	_arm(near, fingers, Vector2(-side * 4.8, 1.1))
	if not far_bow:
		_bow(grip, angle, pull, lerpf(.84,1.,raised))
	if elapsed < release and raised > 0.25:
		draw_set_transform(nock + forward * 10, angle)
		Arrow.paint(self, Color(Color.WHITE, smoothstep(0.25, 0.5, raised)))
		if action == SPECIAL:
			for i in [-2,-1,1,2]:
				var projected := Shot.view_dir(aim.rotated(Shot.SPREAD*i),plane(),flight)
				var spread := lerp_angle(angle,projected.angle(),raised)
				draw_set_transform(nock + Vector2.from_angle(spread) * 10, spread)
				Arrow.paint(self, Color(0.5, 1, 1, raised * .58))
		draw_set_transform(Vector2.ZERO)
	_fist(grip)
	_fist(fingers)
	if look.y <= -0.5:
		_body(facing, lean)


func _guide(raised: float) -> void:
	# 中箭与四支侧箭都先在地图上分向，再投影到此刻的镜头。
	var ground := plane()
	var distance := minf(flight.x,Shot.REACH) if flight.x>0. else 122.
	var count := 2 if action==SPECIAL else 0
	for i in range(-count,count+1):
		var reach := distance if i==0 else minf(distance,98.)
		var ray := Shot.view_leg(aim.rotated(Shot.SPREAD*i),ground,flight,reach)
		var forward := ray.normalized()
		var near := 31.
		var end := ray.length()-6.
		var tint := Color("ffdf8c") if i==0 else Color("74eee5")
		if end>near:
			var a := CHEST+forward*near
			var b := CHEST+forward*end
			draw_dashed_line(a,b,Color("12282c",raised*.60),2.0,5.)
			draw_dashed_line(a,b,Color(tint,raised*(.85 if i==0 else .52)),1.0,5.)
		if i==0 and flight.x>.01 and flight.x<=Shot.REACH:
			for j in 4:
				var d := Vector2.from_angle(j*PI*.5)
				draw_line(CHEST+ray+d*4.,CHEST+ray+d*8.,Color(INK,raised),2.)
				draw_line(CHEST+ray+d*4.,CHEST+ray+d*8.,Color(tint,raised),1.)


func _unarmed() -> void:
	var look := view_aim()
	var side := signf(look.x) if not is_zero_approx(look.x) else 1.
	var contact := contact_time()
	var push := smoothstep(0.,contact,elapsed)*(1.-smoothstep(contact,duration(),elapsed))
	var lean := look*(1.6*push)
	var facing := _turn_to(facing_index(look), push)
	var grip := _hand(display_dir,_column).lerp(CHEST+look*21.,push)
	var shoulders := _shoulders(facing,lean)
	var guard := CHEST+Vector2(-side*8,8)-look*push*4.
	_arm(shoulders+Vector2(-side*5,1),guard,Vector2(-side*3,4))
	_fist(guard)
	if look.y>=-.5: _body(facing,lean)
	_arm(shoulders+Vector2(side*5,1),grip,Vector2(side*2,2.8))
	_fist(grip)
	if look.y<-.5: _body(facing,lean)
	if action==SPECIAL:
		var p := clampf(elapsed/duration(),0.,1.)
		draw_arc(CHEST,27.,look.angle()-PI,look.angle()-PI+TAU*p,36,Color("fffa9a",sin(p*PI)),1.8)


func _breakers(edge: Vector2, t: float) -> void:
	if t < 0. or t >= 1.:
		return
	var origin := Shot.FEET+edge
	for i in 7:
		var side := 1. if i % 2 else -1.
		var height := 5. + i * 1.7
		var point := origin + Vector2(side * (4. + i * 1.3) * t, -height * t * (2. - t))
		var tint := Color("a6faff") if i % 3 else Color("fff6c1")
		draw_line(point.round(), point.round() + Vector2(-side, 3. * (1. - t)), Color(tint, 1. - t), 1.3)
