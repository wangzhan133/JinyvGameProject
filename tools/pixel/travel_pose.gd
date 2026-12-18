extends RefCounted
## 原点是脚下的碰撞中心，X 向右，Y 向下。烘焙与运行时装备都从同一份关节取握点。
const Motion := preload("res://tools/pixel/landmarks.gd")
const Stride := preload("res://tools/pixel/stride.gd")
const WX := [14.,10.25,6.5,2.75,-1.,-4.75,-8.5,-12.25,-15.,-15.2,-12.,-6.,1.5,8.,12.8,15.]
const WY := [0,0,0,0,0,0,0,0,1,4,7,9,9,7,4,1]
const RX := [14.,7.6,1.2,-5.2,-11.6,-16.,-16.,-12.,-5.,4.,12.,16.]
const RY := [0,0,0,0,2,9,18,21,18,12,7,3]
const ANGLE := [0.,.785398163,1.570796326,2.35619449,3.14159265]
const STEP_VECTOR := [Vector2(0,.7071),Vector2(.6325,.6325),Vector2(1.4142,0),Vector2(.6325,-.6325),Vector2(0,-.7071)]
const IDLE := 28
const PLACE := 29
const BODY_COUNT := 41
const COUNT := 80
# 过渡格依次给出下沉、移髋、肩前倾、两脚的前后距离与抬起高度、披风张力。
# 起步先送左腿，起跑先送右腿，减速时先撑住前脚再收后脚。
const TRANSFER := {
	19: [1, 0, 2,  6, 4, -5, 0, .12],
	20: [2, 1, 3, 11, 6, -9, 0, .21],
	21: [2, 1, 2, 10, 0, -8, 4, .32],
	22: [1, 1, 1,  6, 0, -5, 2, .18],
	23: [3, 0, 3, -7, 1,  7, 4, .52],
	24: [6, 1, 6,-12, 6, 12, 2, .86],
	31: [5, 4, 4,-10, 4, 14, 0, .94],
	32: [7, 4, 2,-11, 1, 13, 0, .97],
	33: [6, 3, 0, -9, 0, 11, 0, .84],
	34: [4, 2,-1, -6, 0,  8, 1, .63],
	35: [2, 1, 0, -2, 4,  6, 0, .41],
	36: [1, 1, 1,  2, 5,  2, 0, .25],
	37: [0, 1, 0,  4, 2, -3, 0, .14],
	38: [5, 3, 3,-10, 2, 12, 0, .91],
	39: [6, 2, 2, -6, 1,  9, 0, .85],
	40: [5, 0, 0, -4, 0,  6, 2, .69],
	41: [4,-1, 1,  3, 0, -4, 5, .58],
	42: [3, 0, 3,  7, 5, -6, 0, .62],
	43: [3, 1, 4, 12, 4,-10, 2, .72],
	79: [9, 2, 9,-17,10, 10, 6, 1.],
}
var row: int
var phase: int
var action := false
var braced := false
var running := false
var falling := false
var down := false
var stride := -1
var head: Vector2i
var shoulder: Vector2i
var waist: Vector2i
var right: Vector2i
var left: Vector2i
var boots: Array[Vector2i]=[]
var knees: Array[Vector2i]=[]
var hips: Array[Vector2i]=[]
var side := 0.
var depth := 0.
var flow := 0.
var sway := 0.
var step := 0.
var twist := 0.
var blink := false
var grip_angle := 0.


static func body_index(column: int) -> int:
	var walk := Stride.CLIPS.walk.find(column)
	if walk>=0: return walk
	var run := Stride.CLIPS.run.find(column)
	if run>=0: return 16+run
	if column in [19,22]: return 1
	if column in [20,21]: return 3
	if column in [23,24,31,32,33,34]: return 17
	if column in [35,36]: return 2
	if column in [38,39,40,41]: return 4
	return IDLE


func _init(direction: int,column: int,battle := false) -> void:
	row=direction
	phase=column
	action=battle
	if action:
		if column<16: phase=Stride.CLIPS.walk[column]
		elif column<28: phase=Stride.CLIPS.run[column-16]
		else:
			phase=Stride.STILL
			braced=column>=PLACE
	stride=Stride.CLIPS.run.find(phase)
	running=stride>=0
	if not running: stride=Stride.CLIPS.walk.find(phase)
	falling=phase>=49 and phase<=64
	down=phase>=60 and phase<=64
	side=sin(ANGLE[row])
	depth=cos(ANGLE[row])
	if braced:
		_plant(column-PLACE)
	elif stride>=0:
		_gait()
	elif TRANSFER.has(phase):
		_shift()
	elif phase>=8 and phase<=18:
		_idle()
	else:
		_transition()
	_hands()


func _idle() -> void:
	var t := (phase-8)*TAU/11.
	sway=sin(t-.65)
	flow=.07
	var lift := roundi(1.5*(1.-cos(t)))
	waist=Vector2i(roundi(1.6*side),-33-lift/3)
	shoulder=Vector2i(roundi(side*.8),-52-lift/2)
	head=Vector2i(roundi(1.5*side),-68-lift/2)
	blink=phase==16
	for leg in 2:
		var s := -1 if not leg else 1
		# 斜侧位把重心放在两靴之间，远脚稍后退，保留两条独立的轮廓。
		var x := s * (6 if row in [0,4] else -6)
		var at := Vector2i(x,roundi(-1. - leg*.5 - s*depth*2.1))
		_leg(leg,at,0.)


func _gait() -> void:
	var count := 12 if running else 16
	var t := TAU*stride/count
	step=cos(t-.55)
	twist=sin(t+.24)
	flow=1. if running else .34
	sway=sin(t*2.-1.25)
	var bob := (cos(t*2.+.9)-1.)*(1.65 if running else .95)
	var hip_y := (-31. if running else -33.)-bob
	var drift := sin(t-.32)*(1.-side*.7)
	var posture := 4. if running and not action else 1.5
	waist=Vector2i(roundi(.9*side+drift),roundi(hip_y))
	shoulder=Vector2i(roundi(posture*side-drift*.5),roundi(hip_y-19.+(.8 if running else 0.)))
	head=Vector2i(roundi((posture*1.65+1.)*side-drift*.6),roundi(shoulder.y-16.+bob*.24))
	for leg in 2:
		var k := (stride+leg*(count/2))%count
		var x: float = RX[k] if running else WX[k]
		var h: float = RY[k] if running else WY[k]
		var spread := (-1. if not leg else 1.)*(5.5-3.5*side)
		var at: Vector2 = STEP_VECTOR[row]*x
		at.x+=spread
		# 近远脚只压缩景深分量。抬膝另计，避免正面跑步时双脚都缩进衣摆。
		var ground := clampf(at.y*.82-absf(depth)*2.1-1.,-12.,4.)
		at.y=maxf(-18.,ground-h*lerpf(.46,.90,side))
		_leg(leg,Vector2i(at.round()),h)


func _leg(leg: int,boot: Vector2i,lift: float) -> void:
	var s := -1 if not leg else 1
	var hip := waist+Vector2i(roundi(s*(4.5-2.3*side)),1)
	var ankle := boot-Vector2i(0,4)
	var chord := Vector2(ankle-hip)
	var length := chord.length()
	var reach := 16.25 if running else (15.25 if stride>=0 else 14.)
	var bend := sqrt(maxf(0.,reach*reach-length*length*.25))
	var normal := Vector2(chord.y,-chord.x).normalized()
	var joint := Vector2(hip)+chord*.5+normal*(bend*side*.9)
	joint.x+=s*absf(depth)*(1.3+lift*.08)
	joint.y+=depth*bend*.18-lift*.14
	joint.y=clampf(joint.y,hip.y-3.,-9.)
	hips.append(hip)
	boots.append(boot)
	knees.append(Vector2i(joint.round()))


func _plant(index: int) -> void:
	# 横斩、开弓、突刺、回身各三相。支撑脚固定，重心再移到前脚，由髋带动肩。
	var stage := index % 3
	var variant := index / 3
	var ground := [1.5,4.,2.5][stage] as float
	var advance := [-1.,3.,1.][stage] as float
	var reach := 8.
	var twist_hip := 0.
	match variant:
		1:
			ground = [1.,1.,.5][stage]
			advance = [-.5,-1.5,.5][stage]
			reach = 7.
		2:
			ground += [1.,2.,1.][stage]
			advance += [-1.,1.,0.][stage]
			reach = [8.,12.,10.][stage]
		3:
			twist_hip = [1.,-1.,0.][stage]
			advance = [-1.,2.,1.][stage]
	waist = Vector2i(roundi(advance*side+twist_hip),-33+roundi(ground))
	shoulder = Vector2i(roundi((advance+1.5)*side-twist_hip),waist.y-19)
	head = shoulder+Vector2i(roundi(side*2.),-16)
	flow = .2 if variant == 1 else [.27,.62,.49][stage]
	sway = sin(index*1.45)
	for leg in 2:
		var sign_x := -1. if not leg else 1.
		var forward := -sign_x*(reach if not leg else 8.)
		var at: Vector2 = STEP_VECTOR[row]*forward+Vector2(sign_x*(5.-side*3.),0.)
		if row in [1,3]:
			at.x -= sign_x * 2.8
		at.y = clampf(at.y*.5-absf(depth)*3.-1.,-7.,1.)
		_leg(leg,Vector2i(at.round()),0.)


func _shift() -> void:
	var key: Array = TRANSFER[phase]
	var tilt: int = key[2]
	flow = key[7]
	sway = sin((phase - 22) * 1.2)
	var lean := maxi(0,tilt - 2)
	waist = Vector2i(roundi(key[1] * side), -33 + int(key[0]))
	shoulder = waist + Vector2i(roundi(tilt * side), -19 + lean / 2)
	head = shoulder + Vector2i(roundi((2. + tilt * .5) * side), -16 + lean / 3)
	step = clampf((key[3] - key[5]) / 25., -1., 1.)
	for leg in 2:
		var advance: float = key[3 + 2 * leg]
		var lift: float = key[4 + 2 * leg]
		var at: Vector2 = STEP_VECTOR[row] * advance
		at.x += (-1. if not leg else 1.) * (5.5 - 3.5 * side)
		at.y = clampf(at.y * .72 - absf(depth) * 2.1 - 1., -10., 4.) - lift * lerpf(.5,.95,side)
		_leg(leg, Vector2i(at.round()), lift)


func _transition() -> void:
	var p: Array = Motion.CELLS[phase]
	var factor := 1. if falling and phase>53 else side
	var scale_x := .78 if not falling else 1.
	waist=Vector2i(roundi(p[4]*factor*scale_x),p[5])
	shoulder=Vector2i(roundi(p[2]*factor*scale_x),p[3])
	head=Vector2i(roundi(p[0]*factor*scale_x),p[1])
	if phase in [44,45,46,47,48,49,50,51,52,53]: blink=phase in [44,45,49,50,51]
	if phase>=54: blink=true
	flow=.24
	sway=sin((phase-22)*1.2)
	for leg in 2:
		var col := 8+4*leg
		var lateral := (-1 if not leg else 1)*roundi(5.*(1.-factor))
		var boot := Vector2i(roundi(p[col]*factor*scale_x)+lateral,p[col+1])
		if not falling:
			boot.y-=maxi(0,roundi(-p[col]*depth*.35))
			_leg(leg,boot,maxf(0.,-float(boot.y)))
		else:
			hips.append(waist+Vector2i(leg*4-2,0))
			boots.append(boot)
			knees.append(Vector2i(roundi(p[col-2]*factor)+lateral,p[col-1]))


func _hands() -> void:
	var dir := -1. if row==4 else 1.
	var swing := step*(6. if running else 4.5)
	var span := 12.+side*1.7
	var y := waist.y+(1 if stride<0 else (-5 if running else -1))
	right=Vector2i(roundi(waist.x+dir*span-swing*side),y-roundi(absf(swing)*.55+swing*depth*.55))
	left=Vector2i(roundi(waist.x-dir*(11.-5.*side)+step*11.*side),waist.y-2-roundi(absf(step)*3.-swing*depth*.9))
	if stride>=0:
		# 同侧手脚反相，过髋时手臂舒展，向前提腕时收肘。正背面保留肘和衣身的间隙。
		var swing_x := (14. if running else 10.) * side
		var center := (7. if running else 5.) * side
		var width := (1. - side) * 13.
		var pitch := -step*depth
		# 持械手在身前停住，肘部继续后摆，弓弦和剑刃不穿过腰身。
		right.x = waist.x + roundi(dir * width + side * (14. - 7.5 * step))
		left.x = waist.x + roundi(-dir*width + center + swing_x*step)
		var fold := 5. if running else -2.
		var curl := 5. if running else 3.
		right.y = waist.y - roundi(fold + curl*maxf(0.,-step) + 2.*absf(step) - pitch*4.)
		left.y = waist.y - roundi(fold + curl*maxf(0.,step) + 2.*absf(step) + pitch*4.)
	elif phase in [24,38,79]:
		left.y=waist.y-10-roundi(step*3.)
		left.x+=roundi(5.*side)
	if falling or phase>=44 and phase<49:
		right.y-=3
		left.y-=4
	if phase == 79:
		right.y -= 8
		right.x += roundi(5. * side)
	if right.x==0: right.x=1
	grip_angle=lerpf(-.84,-.32,flow)+.037*sway+.026*step
	if row==0: grip_angle-=.14
	if row==4: grip_angle=PI-grip_angle
