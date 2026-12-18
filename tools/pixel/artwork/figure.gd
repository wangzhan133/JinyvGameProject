extends "res://tools/pixel/brush.gd"
## 补绘相机旋转后视频中看不到的正、背、斜向画格。只在烘焙时使用。
## 近远脚分开投影，肩与披风先后移动；背向时整块披风盖住束腰和手臂。
const Faces := preload("res://tools/pixel/artwork/faces.gd")
const Rig := preload("res://tools/pixel/traveler.gd")
const EDGE := Color("141414")
const BLACK := Color("1e1e1e")
const JET := Color("282728")
const FOLD := Color("363533")
const SLATE := Color("454345")
const LIP := Color("5f595b")
const SILVER := Color("858080")
const CHROME := Color("c3c0be")
const BRASS := Color("988865")
const HONEY := Color("dfc789")
const GILT := Color("f6e8aa")
const BROWN := Color("47251e")
const HIDE := Color("623127")
const PEACH := Color("cf918a")
const SKIN := Color("f5d7d3")
const PALE := Color("fdf2ee")
var row: int
var frame: int
var p: Array
var side: float
var rear: bool
var waist: Vector2i
var shoulder: Vector2i
var head: Vector2i
var grip: Vector2i
var running: bool
var layer: int
var strike := false
var thrust := false


func _init() -> void:
	super(Rig.SIZE.x, Rig.SIZE.y)


func attack(direction: int, index: int, pose: Array) -> Image:
	strike = true
	thrust = index in [17,18,39,40,50,51]
	# 这一组记录的是画面的左右膝，而行走记录按近、远脚排列。
	p = pose.slice(0,6) + pose.slice(10,14) + pose.slice(6,10) + pose.slice(14)
	row = direction
	if pose[17] >= 3:
		row = 4 - direction if pose[17] == 4 else (3 if direction == 0 else 1)
	elif index in [24,35,36,37,38,49]:
		row = 3 if direction == 4 else 1
	frame = -1
	side = .73 if direction == 3 else .22
	rear = row >= 3
	running = p[1] > -58
	layer = Rig.LANCE
	waist = _joint(4)
	shoulder = _joint(2)
	head = _joint(0)
	grip = _joint(14)
	if direction != 3:
		grip.x += 8 if not rear else -8
	if thrust:
		grip.y += 8 if not rear else -8
	return _paint()


func render(direction: int, phase: int, variant: int) -> Image:
	frame = phase
	p = Rig.Motion.CELLS[phase]
	row = direction
	if phase == 39 or phase == 40:
		row = mini(4, direction + 2)
	side = [0., .72, 1., .72, 0.][row]
	# 倒下时身体沿画平面展开，而不是在透视方向压成一团。
	if phase >= 54:
		side = 1.
	rear = row >= 3
	running = phase >= 24 and phase <= 34 or phase == 38
	layer = variant
	waist = _joint(4)
	shoulder = _joint(2)
	head = _joint(0)
	grip = Vector2i(Rig.ORIGIN + Rig.merchant_hand(direction, phase))
	if phase >= 61:
		_fallen()
		return image
	return _paint()


func _paint() -> Image:
	var lance := layer == Rig.LANCE
	if lance and (rear or (not strike and row != 0)):
		_spear()
	if not rear:
		_cloak()
	_leg(false)
	_leg(true)
	if layer != Rig.COMBAT:
		_arm(false)
	_tunic()
	if lance and not rear and (strike or row == 0):
		_spear()
	if layer != Rig.COMBAT:
		_arm(true)
	if rear:
		_cloak()
	if lance and frame < 54 and not rear:
		_gauntlet(grip)
	_face()
	return image


func _joint(i: int) -> Vector2i:
	return Rig.FEET + Vector2i(roundi(p[i] * side), p[i + 1])


func _stroke(a: Vector2i, b: Vector2i, color: Color, width := 1) -> void:
	line(a.x, a.y, b.x, b.y, color, width)


func _flat(a: Vector2i, coords: Array, color: Color) -> void:
	var points := coords.duplicate()
	for i in range(0, points.size(), 2):
		points[i] += a.x
		points[i + 1] += a.y
	poly(points, color)


func _blend(at: Vector2i, patch: Image) -> void:
	image.blend_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), at)


func _face() -> void:
	var face := Faces.draw(row, frame in [16, 44, 49] or frame >= 54)
	if frame >= 61:
		face.rotate_90(CLOCKWISE)
	_blend(head - Vector2i(13, 13), face)


func _leg(near: bool) -> void:
	var offset := 6 if near else 10
	var knee := _joint(offset)
	var foot := _joint(offset + 2)
	var sign_x := -1 if near else 1
	var hip := waist + Vector2i(sign_x * (3 if row == 2 else 4), 1)
	var spread := roundi((1. - side) * 5.) * sign_x
	knee.x += spread
	foot.x += spread
	var stride := float(p[offset + 2]) * (1. - side) * (-1. if rear else 1.)
	foot.y -= maxi(0, roundi(-stride * .33))
	if frame >= 8 and frame <= 18:
		foot.y = Rig.FEET.y - (1 if near else 3)
		if row in [0,4]:
			foot.x += sign_x
	var ankle := foot - Vector2i(0, 4)
	var bend := Vector2i(1, -2)
	if ankle.y < knee.y:
		ankle.y += 3
		bend = Vector2i(-2, 0)
	var tint := JET if near or row == 0 else BLACK
	for stroke in [EDGE, tint]:
		var width := 8 if stroke == EDGE else 6
		_stroke(hip, knee, stroke, width)
		_stroke(knee, ankle, stroke, width - 1)
		oval(knee.x, knee.y, (width - 1) / 2, (width - 1) / 2, stroke)
	_stroke(hip + Vector2i(-2, 1), knee + Vector2i(-2, -3), FOLD if near else JET, 2)
	_stroke(hip + Vector2i(-2, 2), hip + Vector2i(2, 3), LIP if near else SLATE, 3)
	_stroke(hip + Vector2i(-3, 0), hip + Vector2i(2, 1), PALE if near else PEACH, 2)
	_stroke(knee - Vector2i(1, 0), knee + bend, FOLD, 2)
	var toe := ankle + Vector2i(roundi(4. * side) + (0 if row == 2 else sign_x), 2)
	if ankle.y < knee.y:
		toe = ankle + Vector2i(-2, 4)
	if rear and row == 4:
		toe.x = ankle.x
	_stroke(ankle, toe, EDGE, 5)
	_stroke(ankle, toe, BLACK, 3)
	var cuff := Vector2i(Vector2(ankle).move_toward(Vector2(knee), 3.).round())
	line(cuff.x-2, cuff.y-2, cuff.x+2, cuff.y+2, BRASS)
	dot(cuff.x+1, cuff.y+1, HONEY)
	dot(cuff.x-2, cuff.y+1, BRASS)


## 冲刺时肩到腰只余 10–12 格。外沿、底衬和滚边共用闭合轮廓，
## 不再让左上翻角穿过领口与上缘相交。六步首尾的摆幅也是连续的。
func _running_cloak() -> void:
	var a := shoulder
	var phase := posmod(frame - 25, 6)
	var wave: int = [-2, 0, 2, 2, 0, -2][phase]
	var lift: int = [-1, -3, -2, 0, 2, 1][phase]
	var x := -12 - roundi(28. * side) + wave
	var y := -4 + lift
	var hem := 11 + wave
	if rear:
		_flat(a, [8,-3, 9,7, 6,14, -4,12, x+11,hem+3, x+5,hem+2,
			x-2,hem-3, x+2,y+6, x-1,y-1, x+8,y+1, -13,-3, -6,-5], EDGE)
		_flat(a, [7,-2, 7,8, 5,12, -4,10, x+10,hem+1, x+5,hem,
			x,hem-4, x+4,y+6, x+1,y+1, x+10,y+3, -10,-2], BLACK)
		_flat(a, [-8,-3, 6,-2, 4,3, -10,6, x+5,y+3, -12,0], JET)
		_flat(a, [-4,2, x+7,hem-3, x+11,hem, -9,7], FOLD)
		_flat(a, [5,2, 1,6, x+12,hem-1, -6,9], JET)
		_flat(a, [x+1,y+1, x+7,y+4, x+2,y+6], SLATE)
		path([a.x+x,a.y+hem-4, a.x+x+5,a.y+hem, a.x+x+10,a.y+hem+1,
			a.x-5,a.y+10, a.x+4,a.y+12],BRASS)
		line(a.x+x+3,a.y+hem-1,a.x+x+6,a.y+hem,HONEY)
	else:
		_flat(a, [7,-2, 9,14, 0,11, x+13,hem+2, x+5,hem-1, x-2,y+1,
			x+5,y, x+16,y+4, -9,-2], EDGE)
		_flat(a, [1,1, 7,11, -4,9, x+12,hem, x+6,hem-3, x+3,y+3, x+14,y+6],BRASS)
		_flat(a, [0,1, -8,6, x+12,hem-1, x+6,y+5, x+14,y+7],HONEY)
		_flat(a, [-4,-2, -10,4, x+10,y+9, x+6,hem-2, x,y+2, x+5,y+1, x+12,y+5],BLACK)
		_flat(a, [x+2,y+2, x+9,y+5, x+7,y+9],SLATE)
		line(a.x+x+3,a.y+y+3,a.x+x+7,a.y+y+5,BRASS)


func _cloak() -> void:
	if running and not strike and row in [1, 2, 3]:
		_running_cloak()
		return
	var a := shoulder
	var wave := roundi(sin(frame * 1.18) * (4. if running else 2.))
	var u := waist.y - a.y
	var wind := roundi((26. if running else 9.) * side) + wave
	var top := u - (20 if running else 0)
	var low := mini(102 - a.y, u + (2 if running else 14) + wave)
	var left := -13 - wind
	var right := 13 - wind / 3
	if not rear:
		# 里衬有两级暖金高光，外沿留一圈深灰的翻边。
		_flat(a, [-9,0, 8,0, right+2,low+3, right-2,low+2, 2,low-4, left+4,low-2, left-1,top+3, left+4,top-1], EDGE)
		_flat(a, [-8,1, 7,1, right+1,low+1, right-4,low-1, 1,low-6, left+4,low-4, left+1,top+4], BRASS)
		_flat(a, [-5,9, 6,4, right-2,low-4, 4,low-9, left+5,low-6, left+4,top], HONEY)
		_flat(a, [left+5,top, -4,9, -6,top+3, left+7,top+6], GILT)
		_flat(a, [-10,-2, -3,1, left+7,top+6, left+5,low, left+1,low-2, left-2,top+4, left+2,top+1], BLACK)
		_flat(a, [left,top+5, left+4,top+7, left+5,low-2, left+2,low-3], SLATE)
		line(a.x+left+1,a.y+top+4,a.x+left+5,a.y+top+7,BRASS,2)
		line(a.x+left+2,a.y+top+3,a.x+left+6,a.y+top+6,BRASS)
		return
	_flat(a, [-9,-3, 8,-3, right+1,top+9, right+3,low+1, 2,low-2, -3,low, left+4,low+3, left-1,low, -12,top-3], EDGE)
	_flat(a, [-8,-2, 7,-2, right,top+8, right+1,low-1, 3,low-4, -2,low-2, left+4,low+1, left+1,low-1], BLACK)
	_flat(a, [-8,1, 6,0, 7,6, -2,12, -9,7], JET)
	_flat(a, [-5,0, 5,0, 1,5, -4,4], FOLD)
	_flat(a, [-6,9, -5,20, left+6,low-4, left+3,low-3], JET)
	_flat(a, [2,13, right-3,low-5, 6,low-6], JET)
	path([a.x+left+1,a.y+low-2,a.x+left+5,a.y+low,a.x+3,a.y+low-5,a.x+right,a.y+low-2],BRASS)
	line(a.x+left+3,a.y+low,a.x+left+6,a.y+low+1,HONEY)
	line(a.x-8,a.y+6,a.x-2,a.y+11,SLATE)
	dot(a.x-2,a.y+11,BRASS)


func _tunic() -> void:
	var u := waist.y - shoulder.y
	var delta := waist.x - shoulder.x
	var width := 9 if row in [0,4] else 8 if row in [1,3] else 7
	# 每行相对于肩与腰插值，急停时领口随头部先行，不会断腰。
	for i in range(-4, u+2):
		var f := clampf(float(i) / maxf(u,1.), 0., 1.)
		var x := shoulder.x + roundi(delta*f)
		var y := shoulder.y + i
		var r := width - int(f > .35 and f < .72) + int(i < 4)
		bar(x-r-1,y,2*r+3,1,EDGE)
		bar(x-r,y,2*r+1,1,BLACK)
		if i >= 0:
			bar(x-r+1,y,2,1,JET)
		if i == u-10:
			bar(x-r,y,r*2+1,1,HIDE)
			bar(x-r+3,y,6,1,Color("917a6c"))
		elif i > u-10 and i <= u-7:
			bar(x-r,y,r*2+1,1,BROWN if i < u-7 else HIDE)
		elif i > u-7:
			dot(x+3,y,BROWN)
			bar(x-5,y,2,1,FOLD)
	var x := shoulder.x + roundi(3.*side)
	var y := shoulder.y
	bar(x-4,y-5,6,5,HIDE)
	bar(x-3,y-4,5,3,PEACH)
	_flat(Vector2i(x,y), [-6,0, -3,-2, 1,-2, 5,-1, 6,3, 1,6], FOLD)
	_flat(Vector2i(x,y), [-5,0, -2,-1, 1,0, 4,0, 4,3, 2,5], SILVER)
	bar(x-4,y,4,1,CHROME)
	bar(x+1,y+3,3,1,LIP)
	dot(x+2,y+2,CHROME)
	var clasp := waist.x - 3 - roundi(3.*side)
	var belt := waist.y - 8
	oval(clasp,belt,2,2,SILVER)
	oval(clasp,belt,1,1,BLACK)
	bar(clasp-1,belt-2,2,1,CHROME)
	bar(waist.x-4,waist.y,7,1,SKIN)


func _arm(near: bool) -> void:
	var across := -1 if near else 1
	if row == 4:
		across *= -1
	var a := shoulder + Vector2i(across*8, 1)
	var b := grip if not near else waist + Vector2i(across*8, -2)
	if running and near:
		b.x -= 8
	if row == 3 and not near:
		a.x = shoulder.x+8
	var elbow := Vector2i((a+b)/2) + Vector2i(across*2, 2)
	_stroke(a,elbow,EDGE,7)
	_stroke(elbow,b,EDGE,6)
	_stroke(a,elbow,JET,5)
	_stroke(elbow,b,BLACK,4)
	oval(a.x,a.y,4,4,BLACK)
	oval(a.x,a.y,3,3,JET)
	bar(a.x-3,a.y+3,6,1,BRASS)
	bar(a.x-2,a.y+3,2,1,HONEY)
	var cuff := Vector2i(Vector2(b).move_toward(Vector2(elbow),4.))
	bar(cuff.x-2,cuff.y-1,4,3,SLATE)
	bar(cuff.x-2,cuff.y-1,3,1,SILVER)
	_gauntlet(b)


func _gauntlet(b: Vector2i) -> void:
	oval(b.x,b.y,2,2,EDGE)
	bar(b.x-1,b.y-1,3,3,JET)
	bar(b.x-1,b.y-1,2,1,PEACH)
	dot(b.x-1,b.y-1,PALE)


func _spear() -> void:
	var angle := deg_to_rad(float(p[16]))
	# 枪尾在肩后。最后几帧松开手，武器插在地面上，而不是跟手倒下。
	var axis := Vector2.from_angle(angle)
	var mid := Vector2(grip) - axis * (8. if running else 13.)
	if row in [0,4]:
		axis = Vector2.from_angle(-.67 if row == 0 else .84)
		mid = Vector2(grip) + axis*11.
	if strike:
		var tilt := .36 * (-1. if rear else 1.)
		axis = Vector2.from_angle(angle + tilt)
		if thrust:
			axis = Vector2(.42 if row == 3 else .12, -.44 if rear else .44)
		mid = Vector2(grip)
	if frame >= 54:
		axis = Vector2.DOWN
		mid = Rig.FEET + Vector2i(20,-50)
	mid.y = clampf(mid.y, 3. + absf(axis.y)*50., 105. - absf(axis.y)*50.)
	mid.x = clampf(mid.x, 3. + absf(axis.x)*50., 141. - absf(axis.x)*50.)
	for sign_x in [-1, 1]:
		var d := axis*float(sign_x)
		var n := d.orthogonal()
		var a := Vector2i(mid.round())
		var z := Vector2i((mid+d*50.).round())
		_stroke(a,z,BLACK,2)
		_stroke(a,Vector2i((mid+d*18.).round()),BROWN)
		_stroke(Vector2i(mid+d*33.-n*3.),Vector2i(mid+d*33.+n*3.),BLACK,2)
		_stroke(Vector2i(mid+d*37.), Vector2i(mid+d*45.), BLACK, 4)
		_stroke(Vector2i(mid+d*38.), Vector2i(mid+d*44.), SLATE, 3)
		for j in range(26,51):
			var r := 2 if j in [27,28,29] else 3 if j in range(37,44) else 2 if j in range(44,47) else 1 if j < 49 else 0
			var b := mid + d*j
			_stroke(Vector2i((b-n*r).round()),Vector2i((b+n*r).round()),BLACK)
			if r > 1:
				_stroke(Vector2i((b-n).round()),Vector2i((b+n).round()),SLATE)
			if j in [28, 38, 39, 40, 41, 42, 43, 44, 45, 46]:
				var shine := Vector2i(b.round())
				dot(shine.x,shine.y,CHROME if j in [28,41,42] else SILVER)


func _fallen() -> void:
	if layer == Rig.LANCE:
		_spear()
	for i in [10,6]:
		var knee := _joint(i)
		var foot := _joint(i+2)
		_stroke(waist, knee, EDGE, 8)
		_stroke(knee, foot, EDGE, 7)
		_stroke(waist, knee, JET, 6)
		_stroke(knee, foot, BLACK, 5)
		line(foot.x,foot.y-2,foot.x+2,foot.y,BRASS)
	_flat(waist, [-12,-7,4,-12,16,-7,21,-4,18,6,-14,5,-18,0],EDGE)
	_flat(waist, [-12,-6,4,-11,16,-6,20,-4,16,5,-12,4,-16,0],BLACK)
	_flat(waist, [-9,-5,2,-9,10,-7,0,-6],SLATE)
	line(waist.x-9,waist.y-5,waist.x-5,waist.y-1,BRASS,2)
	bar(waist.x+4,waist.y-7,3,12,HIDE)
	line(waist.x,waist.y+3,waist.x+12,waist.y,SLATE,4)
	_gauntlet(waist + Vector2i(-1,3))
	_face()
