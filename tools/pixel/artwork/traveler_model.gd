extends "res://tools/pixel/artwork/traveler_face.gd"
## 墨蓝短甲、赤色腰绦和金线海纹。各向共享身体结构，逐格烘焙，不在游戏中绘制关节。
const Rig := preload("res://tools/pixel/traveler.gd")
const Pose := preload("res://tools/pixel/travel_pose.gd")
var pose: Pose
var p: Vector2i
var sh: Vector2i
var h0: Vector2i
var hip: Vector2i
var right: Vector2i
var left: Vector2i
var rear: bool
var layer: int
var wave: int
var turn: float
var invalid := false


func _init() -> void:
	super(Rig.SIZE.x,Rig.SIZE.y)


func render(row: int,column: int,variant: int) -> Image:
	layer=variant
	pose=Pose.new(row,column,layer==Rig.COMBAT)
	p=Rig.FEET
	sh=p+pose.shoulder
	h0=p+pose.head
	hip=p+pose.waist
	right=p+pose.right
	left=p+pose.left
	rear=pose.row>=3
	turn=pose.side
	wave=roundi(pose.sway)
	if pose.down:
		_fallen()
		return image
	if layer==Rig.COMBAT:
		return _battle_parts()
	if not rear: _mantle(false)
	_tail()
	_boots()
	var leading := pose.row==0 and pose.step>.18 and pose.stride>=0
	if not leading: _arm(false)
	_jacket()
	if leading: _arm(false)
	if rear:
		_mantle(true)
		_collar()
	if layer==Rig.LANCE and pose.falling and pose.phase>52:
		_dropped()
	_arm(true)
	if layer==Rig.LANCE and (not pose.falling or pose.phase<=52):
		_lance()
		_glove(right)
	_head(h0,pose.row,pose.blink,wave)
	return image


func _battle_parts() -> Image:
	# 每个 144 格的画框容纳独立的双腿与上装。运动方向由脚决定，挥击方向由肩决定。
	_boots()
	var output := Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
	_pack(output,int(Rig.LEGS.position.x),int(Rig.BOOT_ANCHOR.x))
	image.fill(Color.TRANSPARENT)
	if not rear: _mantle(false)
	_tail()
	_jacket()
	if rear:
		_mantle(true)
		_collar()
	_head(h0,pose.row,pose.blink,wave)
	_pack(output,int(Rig.COAT.position.x),int(Rig.COAT_ANCHOR.x))
	return output


func _pack(output: Image,x: int,anchor: int) -> void:
	var box := Rect2i(p.x-anchor,0,72,h)
	if not box.grow(-1).encloses(image.get_used_rect()):
		invalid=true
		printerr("战斗分层越界 ",pose.row," / ",pose.phase," / ",x,"  ",image.get_used_rect()," limit ",box)
	output.blit_rect(image,box,Vector2i(x,0))


func _boots() -> void:
	# 远腿先画，摆动中以脚底纵深决定遮挡。
	var near_leg := 0 if pose.row<=2 else 1
	if absf(pose.depth)>.64 and pose.stride>=0 and pose.boots[0].y!=pose.boots[1].y:
		near_leg=int(pose.boots[1].y>pose.boots[0].y)
	_boot(1-near_leg,false)
	_boot(near_leg,true)


func _boot(i: int,near: bool) -> void:
	var seat := p+pose.hips[i]
	var knee := p+pose.knees[i]
	var foot := p+pose.boots[i]
	var handed := i*2-1
	var ankle := foot-Vector2i(0,4)
	var toe_x := roundi(4.*turn+handed*(1.-turn))
	var kick := 0
	if pose.running and (pose.stride+6*i)%12 in [5,6,7,8]:
		toe_x=roundi(2.*turn)
		kick=2
	var toe := foot+Vector2i(toe_x,-2+kick)
	var tint := BLUE if near else NIGHT
	var secondary := NIGHT if near else DEEP
	# 裤腿轮廓先连接大腿、小腿，再用迎光面分出膝盖与靴筒。
	for col in [OUT,secondary]:
		var r := 9 if col==OUT else 7
		_line(seat,knee,col,r)
		_line(knee,ankle,col,r-2)
		oval(knee.x,knee.y,(r-1)/2,(r-1)/2,col)
	var top := Vector2i(Vector2(seat).lerp(knee,.52).round())
	_line(seat+Vector2i(-2,0),top+Vector2i(-2,0),tint,2)
	_line(top+Vector2i(-2,0),knee+Vector2i(-2,0),tint)
	_line(top+Vector2i(-3,-1),top+Vector2i(3,1),DEEP,2)
	_line(top+Vector2i(-3,-1),top+Vector2i(0,0),BRONZE if near else BLUE)
	# 护膝和靴面有独立的甲片咬边和收束绑带。
	oval(knee.x+1,knee.y,3,3,DEEP)
	_flat(knee,[-2,-2,2,-3,4,-1,2,3,-1,2],RIM if near else BLUE)
	_flat(knee,[0,-2,3,-1,2,1,0,2],BLUE if near else NIGHT)
	_path(knee,[-2,-1,0,-2,2,-2],STEEL if near else RIM)
	dot(knee.x+1,knee.y+1,BRASS if near else BRONZE)
	var edge := Vector2i(Vector2(knee).lerp(ankle,.29).round())
	_line(edge,ankle,OUT,6)
	_line(edge,ankle,secondary,4)
	_line(edge+Vector2i(-1,0),ankle+Vector2i(-1,0),tint)
	_path(edge,[-3,-1,0,0,2,-1],BRASS if near else RIM)
	_path(edge,[-2,2,0,3,2,2],BLUE if near else NIGHT)
	_line(ankle,toe,OUT,5)
	_line(ankle,toe,NIGHT if near else DEEP,3)
	var heel := Vector2i(ankle.x-3,foot.y-1)
	line(heel.x,heel.y,toe.x+2,toe.y+1,OUT,2)
	line(heel.x+1,heel.y-1,toe.x+1,toe.y,BLUE if near else NIGHT)
	bar(toe.x,toe.y-1,3,1,STEEL if near else RIM)
	bar(ankle.x-2,ankle.y-2,5,1,BRONZE if near else BLUE)
	dot(ankle.x-1,ankle.y-2,GOLD if near else STEEL)


func _mantle(back: bool) -> void:
	var length := roundi(38.-pose.flow*12.)+wave
	length=mini(length,p.y-sh.y-3)
	if pose.falling: length=mini(length,p.y-sh.y-2)
	var wind := (6.+pose.flow*24.)*turn
	var points := PackedVector2Array()
	var half := PackedInt32Array()
	for i in length+1:
		var t := float(i)/length
		var drag := t*(.38+.62*t)
		var tail := roundi(-wind*drag+pose.sway*2.*t+2.*pose.twist*t)
		var r := roundi(lerpf(10.5,16.-4.*turn,t)+sin(7.*t+pose.sway)*1.4*t)
		var a := sh+Vector2i(tail,i-3)
		var shine := r*2-2
		points.append(a)
		half.append(r)
		bar(a.x-r-1,a.y,r*2+3,1,OUT)
		bar(a.x-r,a.y,r*2+1,1,TEAL if not back else DEEP)
		if not back:
			bar(a.x-r+2,a.y,shine,1,KING if i%7<5 else TEAL)
			bar(a.x-r+4,a.y,r,1,NIGHT)
			bar(a.x+r-3,a.y,3,1,BLUE)
			bar(a.x-r,a.y,2,1,NIGHT)
			if i>8:
				dot(a.x-r+2,a.y,AQUA if i<length-6 else GOLD)
		else:
			bar(a.x-r+1,a.y,r*2-2,1,NIGHT)
			bar(a.x-r+1,a.y,2,1,BLUE)
			var fold := roundi(t*4.)
			bar(a.x-r+3+fold,a.y,3+fold,1,DEEP)
			bar(a.x+r-5-fold,a.y,2,1,BLUE)
			if i>4: dot(a.x-r+1,a.y,BRASS if i%6 else GOLD)
			if i>8: dot(a.x+r-1,a.y,BRONZE)
			if i<10: bar(a.x-r+2,a.y,shine-1,1,BLUE if i<5 else DEEP)
		if i>length-5:
			bar(a.x-r+1,a.y,r*2-1,1,TEAL if i<length-1 else BRONZE)
	var last := Vector2i(points[-1])
	var r := half[-1]
	for j in range(-r,r+1):
		var t := (float(j)+r)/(2.*r)
		var v := roundi(sin(t*TAU+pose.sway*.8)*1.8+sin(t*PI)*1.7)
		var top := last.y-4
		bar(last.x+j,top,1,6+v,TEAL if back else KING)
		dot(last.x+j,top+5+v,OUT)
		dot(last.x+j,top+4+v,GOLD if j<0 else BRASS)
		if j%3==0:dot(last.x+j,top+2+v,AQUA)
	# 鲸尾纹贴在背部布面，随肩带与披风的摆幅错开。
	if back and length>18:
		var emblem := Vector2i(points[mini(19,length-4)])
		_path(emblem,[-9,-4,-6,-4,-2,-2,0,1,3,-2,7,-4,9,-4],BRASS,2)
		_path(emblem,[-8,-4,-4,-1,-2,0,0,5,2,0,5,-1,8,-4],KING,2)
		_path(emblem,[-8,-5,-4,-4,0,0,4,-4,8,-5],LEAF)
		dot(emblem.x,emblem.y+3,LIGHT)
		_path(emblem,[-7,5,-4,4,0,7,5,4,8,5],GOLD)
		_path(emblem,[-6,7,-3,6,0,9,4,6],TEAL)
		for dx in [-6,-3,3,6]: dot(emblem.x+dx,emblem.y-8+absi(dx)/3,STEEL)


func _tail() -> void:
	if pose.falling: return
	# 后结分出两根短绦，先沉再上扬。前后景共用同一套运动相位。
	var start := hip+Vector2i(roundi(lerpf(-7.,-10.,turn)),-4)
	for k in 2:
		var drift := 8.+pose.flow*21.-k*5.
		var end := start+Vector2i(-roundi((.25+.75*turn)*drift)+wave*2,roundi(17.-15.*pose.flow)+k*4)
		var mid := (start+end)/2+Vector2i(-2,3+wave*(1-k*2))
		var y := mini(end.y,p.y-3)
		end.y=y
		_line(start,mid,BLOOD,4)
		_line(mid,end,BLOOD,3)
		_line(start,mid,CRIMSON,3)
		_line(mid,end,VERMILION if k==0 else CRIMSON,2)
		_line(start+Vector2i(0,-1),mid-Vector2i(0,1),CORAL if k==0 else VERMILION)
		bar(end.x-1,y-1,2,2,GOLD)


func _jacket() -> void:
	var length := maxi(9,hip.y-sh.y)
	var breadth: int = [10,9,8,9,10][pose.row]
	var buckle := hip+Vector2i(roundi(turn*3.),-4)
	var flare := roundi(4.*pose.flow)+wave
	# 下襟在跨步时分开露出靴甲，走动和受击时腰带仍接在同一条腰线上。
	var hem := mini(p.y-hip.y-2,(7 if pose.running else 10)+wave)
	_flat(hip,[-9,-6,8,-5,12,hem-3,6,hem-2,2,hem-6,-3,hem,-13-flare,hem-3],OUT)
	_flat(hip,[-8,-5,6,-4,10,hem-4,4,hem-4,2,hem-8,-4,hem-2,-12-flare,hem-4],NIGHT)
	_flat(hip,[-7,-2,0,-2,-4,hem-3,-10-flare,hem-4],BLUE)
	_flat(hip,[1,-2,6,-3,9,hem-5,4,hem-6],TEAL)
	_path(hip,[-11-flare,hem-4,-5,hem-2,-2,hem-4],BRASS)
	_path(hip,[2,hem-7,5,hem-4,10,hem-4],GOLD)
	for i in range(-4,length+1):
		var t := clampf(float(i)/length,0.,1.)
		var x := roundi(lerpf(sh.x,hip.x,t))
		var y := sh.y+i
		var half := maxi(7,breadth+int(i<=3)-roundi(2.4*sin(t*PI)) )
		bar(x-half-1,y,2*half+3,1,OUT)
		bar(x-half,y,2*half+1,1,NIGHT)
		bar(x-half,y,2,1,BLUE)
		bar(x+half-2,y,3,1,DEEP)
		var lapel := roundi(lerpf(5.,-5.,t)+2.*turn)
		if t<.83:
			bar(x+lapel-3,y,4,1,TEAL)
			dot(x+lapel-2,y,KING)
			dot(x+lapel+1,y,GOLD if t<.44 else BRASS)
			if i>6 and i%3==0: bar(x-half+2,y,3,1,RIM)
		if t<.58:
			var other := roundi(lerpf(-6.,0.,t/.58)+2.*turn)
			bar(x+other-1,y,2,1,BLUE)
			dot(x+other+1,y,SILVER)
	for s in [-1,1]:
		var a := sh+Vector2i(s*(breadth-1),0)
		_pauldron(a,s)
	_collar()
	bar(hip.x-9,hip.y-7,19,6,OUT)
	bar(hip.x-9,hip.y-6,18,4,BLOOD)
	bar(hip.x-8,hip.y-6,14,2,CRIMSON)
	bar(hip.x-7,hip.y-6,6,1,VERMILION)
	bar(hip.x-9,hip.y-2,18,1,BRASS)
	for i in [-7,-4,5,7]:
		dot(hip.x+i,hip.y-4,GOLD)
	_gem(buckle,3)
	var tag := hip+Vector2i(-6,-3)
	_path(tag,[0,0,1,3,wave,6],BRONZE)
	bar(tag.x-1+wave,tag.y+4,3,4,KING)
	bar(tag.x-1+wave,tag.y+4,2,2,LIGHT)
	dot(tag.x+wave,tag.y+8,GOLD)


func _pauldron(pos: Vector2i,s: int) -> void:
	_flat(pos,[-4,-2,0,-5,4,-3,6,2,3,6,-3,5,-5,1],OUT)
	_flat(pos,[-4,-2,0,-4,4,-2,5,1,2,4,-3,3],BLUE)
	_flat(pos,[-3,-2,0,-3,3,-2,4,0,-3,1],RIM)
	_path(pos,[-3,-1,-1,-3,2,-3,4,-1],SILVER)
	_path(pos,[-4,2,0,4,4,2],BRASS)
	bar(pos.x-2,pos.y+3,3,1,GOLD)
	dot(pos.x-s*2,pos.y-2,BRIGHT)
	dot(pos.x+s,pos.y+1,TEAL)


func _collar() -> void:
	var a := sh+Vector2i(roundi(turn*2.),0)
	bar(a.x-4,a.y-7,8,7,SHADE)
	bar(a.x-3,a.y-6,6,5,PEACH)
	_flat(a,[-8,-5,-4,-6,3,-5,7,-4,6,0,2,3,-6,0],BLOOD)
	_path(a,[-7,-3,-2,-1,4,-2,6,-3],CRIMSON,3)
	_path(a,[-6,-4,-2,-3,2,-3,5,-4],VERMILION)
	_path(a,[-5,-1,-2,0,1,0,5,-1],CORAL)
	_gem(a+Vector2i(0,3),2)


func _arm(main: bool) -> void:
	var sign_x := -1 if pose.row==4 else 1
	if not main: sign_x=-sign_x
	var start := sh+Vector2i(sign_x*roundi(8.-3.*turn),1)
	var hand := right if main else left
	var bend := Vector2i(sign_x*3,0)
	if turn>.4:
		bend=Vector2i(-roundi(4.*turn),2)
	if pose.stride>=0:
		var swing := pose.step * (1. if main else -1.)
		var lag := (6. if pose.running else 3.) + maxf(0.,swing)*3.
		bend = Vector2i(roundi(-lag*turn + sign_x*3.*(1.-turn)), 3 if pose.running else 1)
	var elbow := (start+hand)/2+bend
	var sleeve := BLUE if main else NIGHT
	for outline in [true,false]:
		var a := 9 if outline else 7
		var b := 7 if outline else 5
		_line(start,elbow,OUT if outline else sleeve,a)
		_line(elbow,hand,OUT if outline else DEEP,b)
		oval(elbow.x,elbow.y,a/2,a/2,OUT if outline else NIGHT)
	var cuff := Vector2i(Vector2(hand).move_toward(Vector2(elbow),4.).round())
	var gauntlet := Vector2i(Vector2(elbow).lerp(hand,.32).round())
	_line(gauntlet,cuff,RIM if main else BLUE,5)
	_line(gauntlet+Vector2i(0,-1),cuff+Vector2i(0,-1),STEEL if main else RIM)
	_line(start+Vector2i(-2,0),elbow+Vector2i(-2,-1),RIM if main else BLUE)
	var normal := Vector2i((Vector2(hand-elbow).normalized().orthogonal()*3.).round())
	_line(cuff-normal,cuff+normal,BRONZE,2)
	_line(cuff-normal,cuff,GOLD)
	_pauldron(start,sign_x)
	_glove(hand)


func _glove(b: Vector2i) -> void:
	oval(b.x,b.y,3,3,OUT)
	bar(b.x-2,b.y-2,4,4,NIGHT)
	bar(b.x-1,b.y-2,3,2,TAN)
	bar(b.x-2,b.y-1,3,2,PEACH)
	bar(b.x-1,b.y-1,2,1,PALE)
	dot(b.x+1,b.y+1,BRASS)


func _lance() -> void:
	var angle := pose.grip_angle
	var axis := Vector2.from_angle(angle)
	var across := Vector2(-axis.y,axis.x)
	var reach := minf(48.,(66.-absf(right.x-p.x))/maxf(.02,absf(axis.x)))
	var tip := Vector2i((Vector2(right)+axis*reach).round())
	var rear_length := minf(33.,(p.y-right.y-4.)/maxf(.01,-axis.y))
	var butt := Vector2i((Vector2(right)-axis*rear_length).round())
	var socket := Vector2i((Vector2(tip)-axis*15.).round())
	_line(butt,socket,OUT,4)
	_line(butt,socket,BRONZE,2)
	_line(butt-Vector2i(0,1),socket-Vector2i(0,1),BRASS)
	var run := Vector2(socket-butt).length()
	for d in [1.,4.,run-5.,run-2.]:
		var c := Vector2i((Vector2(butt)+axis*d).round())
		var edge := Vector2i((across*2.).round())
		_line(c-edge,c+edge,GOLD)
		dot(c.x,c.y,LEAF)
	_line(butt,Vector2i((Vector2(butt)-axis*4.).round()),OUT,4)
	_line(butt,Vector2i((Vector2(butt)-axis*4.).round()),STEEL,2)
	# 枪尖的双月刃、系缨和后鐏与攻击时用同一组色阶。
	for s in [-1,1]:
		var root := Vector2i((Vector2(socket)-axis*3.+across*s).round())
		var mid := Vector2i((Vector2(root)-axis*6.+across*(3.*s)+Vector2(0,3)).round())
		var tail := Vector2i((Vector2(mid)-axis*8.+Vector2(-pose.flow*6.,5.+wave*2)).round())
		_line(root,mid,BLOOD,3)
		_line(mid,tail,BLOOD,2)
		_line(root,mid,VERMILION if s>0 else CRIMSON,2)
		_line(mid,tail,CORAL if s>0 else CRIMSON)
		var a := Vector2i((Vector2(socket)+across*s*3.-axis).round())
		var b := Vector2i((Vector2(socket)+across*s*6.+axis*3.).round())
		var c := Vector2i((Vector2(socket)+across*s*5.+axis*8.).round())
		for wide in [true,false]:
			var color := OUT if wide else (LIGHT if s<0 else AQUA)
			for pair in [[socket,a],[a,b],[b,c]]:
				_line(pair[0],pair[1],color,3 if wide else 1)
		_line(b,c,LIGHT)
		dot(c.x,c.y,BRIGHT)
	var blade := Vector2i((Vector2(socket)+axis*6.).round())
	var wide := Vector2i((across*3.5).round())
	for sign_y: int in [-1,1]:
		var c := blade+wide*sign_y
		_line(socket,c,OUT,2)
		_line(c,tip,OUT,2)
		var a := Vector2i(Vector2(c).move_toward(blade,1.))
		poly([socket.x,socket.y,a.x,a.y,tip.x,tip.y],BRIGHT if sign_y<0 else AQUA)
	_line(socket,tip,SILVER)
	_gem(socket,2)


func _dropped() -> void:
	var tilt := smoothstep(53.,60.,pose.phase)
	var axis := Vector2.from_angle(lerpf(-.93,-.05,tilt))
	var center := Vector2(p)+Vector2(10.-tilt*14.,-39.+37.*tilt)
	var a := Vector2i((center-axis*30.).round())
	var b := Vector2i((center+axis*43.).round())
	_line(a,b,OUT,4)
	_line(a,b,BRASS,1)
	var neck := Vector2i((Vector2(b)-axis*10.).round())
	_line(neck,b,OUT,5)
	_line(neck,b,SILVER,3)
	_line(neck,b,BRIGHT)
	_gem(neck,2)


func _fallen() -> void:
	var a := p+Vector2i(4,-9)
	var offset := clampi(pose.phase-60,0,4)
	var neck := p+Vector2i(20,-12+offset/2)
	_flat(a,[-30,-3,-23,-12,-16,-8,1,-13,19,-6,23,7,-19,8,-34,5],OUT)
	_flat(a,[-28,-3,-22,-10,-16,-6,1,-11,20,-3,20,6,-21,6,-32,4],BLUE)
	_line(a+Vector2i(-27,3),a+Vector2i(7,5),GOLD)
	_boots()
	_line(a-Vector2i(3,0),neck,OUT,15)
	_line(a-Vector2i(3,0),neck,NIGHT,12)
	_line(a+Vector2i(0,-5),neck-Vector2i(1,3),BLUE,4)
	bar(a.x+1,a.y-6,4,12,CRIMSON)
	bar(a.x+4,a.y-6,1,12,BRASS)
	_gem(a+Vector2i(3,1),2)
	var elbow := a+Vector2i(4,5)
	_line(neck,elbow,OUT,7)
	_line(neck,elbow,BLUE,5)
	_line(elbow,a+Vector2i(-5,5),NIGHT,5)
	_glove(a+Vector2i(-5,5))
	_pauldron(neck,1)
	var old := image
	image=Image.create_empty(44,44,false,Image.FORMAT_RGBA8)
	_head(Vector2i(22,22),1,true,0)
	image.rotate_90(CLOCKWISE)
	var sideways := image
	image=old
	var y := -19 if pose.phase==60 else -13
	image.blend_rect(sideways,Rect2i(0,0,44,44),p+Vector2i(13,y-22))
	if layer==Rig.LANCE: _dropped()
