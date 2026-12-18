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
const INK := Color("16151f")
const CLOTH := Color("363533")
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


func facing_index(direction: Vector2) -> int:
	return posmod(roundi((PI * 0.5 - direction.angle()) / (PI * 0.25)), 8)


## 步幅由角色控制器推进。在原地挥击时再调出跨步姿势，肩背随重心偏移。
func _stance(facing: int,lean: Vector2,weight: float) -> void:
	var old := _column
	if _column>=8 and (_column<25 or _column>30) and weight>.13:
		_column=clampi(roundi(lerpf(2.,4.,weight)),2,4)
		if cut%2: _column=posmod(_column+4,8)
	elif _column>=25 and _column<=30:
		_column=roundi((_column-25)*8./6.)%8
	_body(facing,lean)
	_column=old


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
	if special: sign_x=-1. if body_aim.x<0. else 1.
	var facing := facing_index(body_aim)
	var lean := look*(3.2*press-1.1)*weight
	lean.y=clampf(lean.y+weight*(1.5 if cut==3 else -1.)+strong*.9,-2.5,2.8)
	var shoulder := CHEST+lean+Vector2(sign_x*3.5,-1.2)
	var counter := CHEST+lean+Vector2(-sign_x*3.5,-1.)
	var rest := _hand(facing_index(look),Art.Stride.STILL)
	var rest_blade := Vector2(signf(rest.x),.55).normalized()
	var contact_tip := _edge_at(turn,sense)
	var reach := shoulder.direction_to(contact_tip)
	var hand := shoulder+reach*clampf(shoulder.distance_to(contact_tip)*.38,9.,18.)
	hand.y+=clampf((_cut_height(turn)+36.)*.23,-6.,5.)
	var grip := rest.lerp(hand,weight)
	# 收招时让刀身绕腕转回，避免刃尖直线穿过握点导致武器缩成一点。
	var edge_angle := lerp_angle(rest_blade.angle(),hand.direction_to(contact_tip).angle(),weight)
	var tip := grip+Vector2.from_angle(edge_angle)*lerpf(27.,hand.distance_to(contact_tip),weight)
	var free := counter+Vector2(-sign_x*8.,12.).lerp(-blade*10.+Vector2(-sign_x*6.,4.),weight)
	var behind := blade.y<-.45 and body_aim.y<-.18
	var flash := 1.-smoothstep(.004,.060,absf(elapsed-contact))
	var tint: Color = Color("ffca58") if special else [Color("4deaff"),Color("6dfcdf"),Color("56bcff"),Color("80fdeb")][cut]
	_arm(counter,free,Vector2(-sign_x*3.,3.))
	_fist(free)
	if not behind: _stance(facing,lean,strong)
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
	if behind: _stance(facing,lean,strong)
	if not behind or tip.y< -73.: ArtStroke.star(self,tip,flash,tint,8. if special else 6.)
	if not special and cut==2 and turn>.6:
		_breakers(plane().basis_xform(aim*Targeting.SWORD_REACH),(elapsed-contact-.01)/.19)


## 长枪跨步后前手定向，后手送杆。枪头、突刺尾迹和地面通道沿同一根世界轴。
func _lance() -> void:
	var special := action==SPECIAL
	var look := view_aim()
	var facing := facing_index(look)
	var contact := contact_time()
	var after := elapsed-contact
	var lead := minf(contact*.74,.13 if special else .103)
	var lift := smoothstep(0.,contact-lead,elapsed)
	var lunge := smoothstep(contact-lead,contact,elapsed)
	var withdraw := smoothstep(.036,.20 if not special else .23,after)
	var recovery := smoothstep(.095,duration()-contact,after)
	var weight := lift*(1.-recovery)
	var thrust := lunge*(1.-withdraw)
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
	var chest := CHEST+lean+Vector2(0,6.)
	var angle: float = [.49,-.51,.14,-.18][cut]
	if special: angle=-.12
	var wind := weight*(1.-lunge)
	var ready := screen_direction(aim.rotated(angle*side*(1.-smoothstep(.01,.15,after)*1.48)))
	var rest_dir := Vector2(side*.79,-.61)
	var grip_axis := rest_dir.lerp(ready,weight).lerp(look,thrust).normalized()
	if grip_axis.is_zero_approx(): grip_axis=look
	var lift_y := 9. if cut==2 else (-8. if cut==3 else 0.)
	var line := chest+right*(side*2.)+Vector2(0,lift_y*wind)
	var hold := line-grip_axis*(6.+wind*10.)+look*(thrust*8.)
	var idle := hold+grip_axis*clampf(world_forward.length()*38.,36.,55.)
	var far_side := smoothstep(.29,.98,-look.y)
	var height := lerpf(-13.,-58.,far_side)
	var draw_tip := Vector2(0,height)+edge
	var source := Vector2(0,-36.)
	var shaft := minf(1.,SHAFT_REACH/reach)
	var at := source.lerp(draw_tip,shaft)
	var tip := idle.lerp(at,thrust)
	var axis := hold.direction_to(tip)
	var front := hold+axis*minf(18.,hold.distance_to(tip)*.43)
	var rear := hold-axis*6.
	var shoulder := CHEST+lean+Vector2(side*3.5,-2.)
	var other := CHEST+lean+Vector2(-side*3.5,-2.)
	var behind := look.y<-.32
	var flash := lunge*(1.-smoothstep(.0,.085,absf(after)))
	var accent := Color("ffcd65") if special else Color("6be3ff")
	if not behind: _stance(facing,lean,thrust)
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
	if behind: _stance(facing,lean,thrust)
	if not behind or draw_tip.y< -73.: ArtStroke.star(self,draw_tip,flash,accent,8. if special else 5.)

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
	if elapsed<release and raised>.35 and is_instance_valid(actor):
		_guide(raised)
	if look.y > -0.5:
		_body(facing, lean)
	_arm(far, grip, Vector2(side * 1.6, 1.6))
	_arm(near, fingers, Vector2(-side * 3.5, -0.8))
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
	var facing := facing_index(look)
	var grip := _hand(facing,Art.Stride.STILL).lerp(CHEST+look*21.,push)
	var guard := CHEST+Vector2(-side*8,8)-look*push*4.
	_arm(CHEST+lean+Vector2(-side*3,-1),guard,Vector2(-side*3,4))
	_fist(guard)
	if look.y>=-.5: _body(facing,lean)
	_arm(CHEST+lean+Vector2(side*4,-2),grip,Vector2(side*2,2.8))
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
