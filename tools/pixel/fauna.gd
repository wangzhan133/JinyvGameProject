extends "res://tools/pixel/brush.gd"
## 精灵均由身体部件生成。形态改变身体比例、冠羽、鳍或甲片；步幅只影响支撑脚与摆动部位。
const WATER := [Color("193353"),Color("245679"),Color("308db2"),Color("63cae0"),Color("b5eeee")]
const FIRE := [Color("6a2732"),Color("a33c30"),Color("db5a30"),Color("f59b42"),Color("ffce60")]
const LEAF := [Color("19393b"),Color("30604a"),Color("609645"),Color("9ecc59"),Color("dce888")]
const STONE := [Color("392f41"),Color("554253"),Color("705d5d"),Color("96816f"),Color("c5a37c")]
const LILAC := [Color("403464"),Color("62508c"),Color("9265c2"),Color("d7a0ee"),Color("ffd6ef")]
const MILK := Color("fff0cb")
const AQUA := Color("67f8df")
const HONEY := Color("ffc050")
const PINK := Color("f28b86")
const EYE := Color("221934")
const FAMILIES := ["watercat","emberfox","grass","rock","treant","jelly","sandcrab"]

var stage: int
var phase: int
var stride: int
var bob: int
var swish: int
var x: int
var y: int


func _init(span: int, rank: int, index: int) -> void:
	super(span,span)
	stage = rank
	phase = index
	stride = [0,2,2,0,-2,-2][phase]
	bob = [0,1,0,0,1,0][phase]
	swish = [-1,0,1,2,1,0][phase]
	x = w/2
	y = h-3


func pose(family: String, slam := -1) -> Image:
	match family:
		"emberfox","watercat": _runner(family=="emberfox")
		"grass": _hare()
		"rock": _beetle()
		"treant": _warden(slam)
		"jelly": _bell()
		"sandcrab": _crab()
	return finish()


func _eyes(cx: int, cy: int, space: int, color := AQUA) -> void:
	for side in [-1,1]:
		var px := cx + int(side)*space
		bar(px-1,cy-1,2,4,EYE)
		dot(px-1,cy-1,Color.WHITE)
		dot(px,cy+1,color)
		dot(px+int(side),cy+2,PINK)


func _crown(cx: int, cy: int) -> void:
	if stage < 2:
		return
	poly([cx-4,cy, cx-5,cy-4, cx-2,cy-2, cx,cy-6, cx+2,cy-2,cx+5,cy-4,cx+4,cy+1],HONEY)
	line(cx-3,cy,cx+3,cy,Color("fff3ac"))
	bar(cx-1,cy-2,2,2,Color("de5358"))


func _runner(fox: bool) -> void:
	var c := FIRE if fox else WATER
	var r := 6 + stage
	var back := y - 7 - stage - bob
	var face := x-3-stage
	# 尾巴在后腿之后，狐尾多一层火焰，猫尾末端为水滴。
	for i in range(stage + 1):
		var tx := w-4-i*3
		var ty := back-5-i*4+swish
		var tail := [x+3,back+1,tx-1,back-1,tx,ty,tx-2,ty-3]
		path(tail,c[0],5)
		path(tail,c[2],3)
		line(tx-1,ty+1,tx-2,ty-3,MILK if fox else c[4],3)
		if not fox:
			dome(tx-2,ty-3,2,2,c)
		else:
			line(tx-2,ty-3,tx-1,ty-5,HONEY)
	for i in 4:
		var px := x-4+(i%2)*(8+stage)+(-stride if i==0 or i==3 else stride)
		var top := y-(2 if (stride>0)==(i in [1,2]) and stride!=0 else 0)
		bar(px-2,back+1,4,top-back,c[1] if i<2 else c[2])
		bar(px-2,top-1,4,2,MILK)
	dome(x+2,back,r+1,5+stage,c)
	var hy := maxi(back-4, r+4)
	for side in [-1,1]:
		var d := int(side)
		var ex := face + d*(r-1)
		var ear := maxi(1, hy - r - (3 if fox else 1) - stage)
		poly([ex-d*4,hy-r+2,ex+d*1,ear,ex+d*2,hy-1],c[1])
		line(ex,ear+2,ex,hy-3,PINK,2)
	dome(face,hy,r+1,r,c)
	oval(face-1,hy+3,r-2,2+stage/2,MILK)
	_eyes(face-1,hy,3+stage/2,HONEY if fox else AQUA)
	dot(face-2,hy+3,EYE)
	if fox:
		path([face-3,hy-5,face-1,hy-2,face+1,hy-5],MILK)
		line(face+r-2,hy+2,face+r+2,hy,MILK,2)
	else:
		bar(face-1,hy-5,2,3,c[1])
		line(face+r-1,hy+1,face+r+2,hy+1,MILK)
	if stage>0:
		path([face-4,hy+r-1,face,hy+r+1,face+5,hy+r-1],c[0],2)
		oval(face,hy+r+1,1,1,HONEY)
	_crown(face,hy-r)


func _hare() -> void:
	var r := 6+stage
	var hop: int = [0,2,3,1,0,0][phase]
	var hy := y-r-3-hop-stage
	var cream := [Color("997957"),Color("c1aa75"),Color("e1d793"),Color("f6efb8"),Color("ffffdd")]
	for side in [-1,1]:
		var d := int(side)
		var tx := x+d*(5+stage*2)+hop
		var ty := maxi(3,hy-r-7-stage*2+int(side>0)*2)
		line(x+d*3,hy-3,tx,ty,LEAF[1],5)
		line(x+d*3,hy-4,tx-1,ty,LEAF[4],3)
		line(x+d*3,hy-5,tx,ty+2,LEAF[2])
		oval(x+d*4+stride,y-hop,3,1,cream[3])
	oval(x+r,hy+5,3,3,cream[3])
	dome(x+1,hy+4,r,r,LEAF)
	dome(x,hy,r+1,r,cream)
	_eyes(x-1,hy,3,LEAF[3])
	dot(x-1,hy+2,PINK)
	if stage:
		for i in 5:
			var a := i*TAU/5
			oval(x+4+roundi(cos(a)*2),hy-5+roundi(sin(a)*2),1,1,PINK)
		dot(x+4,hy-5,HONEY)
	_crown(x-1,hy-r+1)


func _beetle() -> void:
	var r := 8+stage*2
	var hy := y - 5 - stage - bob
	for i in 6:
		var px := x-9-stage+i*(3+stage)
		var dx := stride if i%2==0 else -stride
		line(px,hy,px+dx-1,y-int(i%2==1)*bob,STONE[0],3)
		bar(px+dx-2,y-1,3,2,STONE[3])
	dome(x,hy,r+2,6+stage,STONE)
	for i in range(3+stage):
		var xx := x-r+3+i*5
		var yy := hy-3-int(sin(float(i+1)*PI/(4+stage))*4)
		poly([xx-4,yy+2,xx-2,yy-4,xx+3,yy-3,xx+4,yy+4,xx+1,yy+6],STONE[1])
		poly([xx-4,yy+2,xx-2,yy-4,xx+3,yy-3,xx,yy+2],STONE[3])
		line(xx-2,yy-4,xx+2,yy-3,STONE[4])
		if stage>0:
			line(xx,yy+3,xx+2,yy+1,HONEY if stage==1 else AQUA)
	dome(x-5,hy+2,6,4,[STONE[0],STONE[1],STONE[2]])
	bar(x-10,hy,9,3,EYE)
	bar(x-9,hy+1,2,2,HONEY)
	bar(x-5,hy+1,2,2,HONEY)
	for i in [x-11,x-5]:
		line(i,hy+4,i-2,hy+3,MILK,2)
	_crown(x,hy-10)


func _warden(slam: int) -> void:
	var r := 6+stage
	var raise_arm := 0
	var squat := 0
	if slam>=0:
		raise_arm = roundi(12*smoothstep(0,18,slam)-21*smoothstep(18,23,slam)+9*smoothstep(28,47,slam))
		squat = roundi(5*(smoothstep(18,23,slam)-smoothstep(26,44,slam)))
	var hy := y-10-stage*2-bob+squat
	for side in [-1,1]:
		var d := int(side)
		var foot := x+d*(4+stride)
		line(foot,y-1,x+d*4,hy,STONE[1],5)
		line(foot-2,y,foot+1,y-1,STONE[3],2)
		var bx := x+d*(r+4)
		var by := clampi(hy+2-raise_arm, 5, y-3)
		line(x+d*4,hy+1,bx,by,STONE[1],5)
		dome(bx,by,3+stage,4,STONE)
		line(bx-1,by-2,bx-1,by+1,STONE[4])
	dome(x,hy,r+1,8+stage,STONE)
	for dx in [-4,0,3]:
		line(x+dx,hy,x+dx+1,hy+6,STONE[1])
	bar(x-4,hy-2,9,4,STONE[0])
	for i in [-3,2]:
		bar(x+i,hy-1,2,2,HONEY)
	for k in [-1,1]:
		var ex := x+int(k)*(r+3)
		path([x,hy-6,ex,hy-10,ex+int(k),hy-14],STONE[2],2)
		dome(ex,hy-13,3,2,LEAF)
	for i in range(4+stage):
		var xx := x-6-stage+i*4
		var yy := hy-7-stage-int(sin(i*1.1)*2)
		dome(xx,yy,4,4,LEAF)
		line(xx-2,yy-3,xx,yy-2,LEAF[4])
	_crown(x,hy-10-stage)


func _bell() -> void:
	var wave: int = [0,1,2,1,0,-1][phase]
	var cy := maxi(13+stage,h/2 - 1 - wave)
	var r := 8+stage*2+wave
	for i in range(5+stage*2):
		var xx := x-6-stage*2+i*3
		var bottom := y-absi(i-2-stage)%3-1
		var swing := roundi(sin(i+phase*PI/3)*2.5)
		path([xx,cy,xx+swing,cy+6,xx-swing,bottom],LILAC[2],2)
		bar(xx-swing-1,bottom-1,2,2,AQUA if i%2 else LILAC[4])
	dome(x,cy,r,7+stage,LILAC)
	oval(x,cy+3,r,3,WATER[1])
	for dx in range(-r+1,r-1,4):
		oval(x+dx,cy+2,2,1,LILAC[4])
	dome(x,cy-3,3+stage,3,[Color("eb914b"),HONEY,MILK])
	_eyes(x-1,cy+4,3,AQUA)
	line(x-r+2,cy-3,x-r+4,cy-5,MILK,2)
	line(x,cy-7-stage,x,cy-9-stage+swish,LILAC[3])
	oval(x,cy-9-stage+swish,1+stage,1,HONEY)
	if stage==2:
		oval(x-7,cy-10,2,2,AQUA)
		oval(x+7,cy-10,2,2,AQUA)


func _crab() -> void:
	var r := 7+stage
	var cy := y-6-bob-stage
	for side in [-1,1]:
		var d := int(side)
		for i in 3:
			var sx := x+d*(i*2+3+stage)
			var foot := sx+3*d+(stride if i%2 else -stride)
			path([sx,cy,sx+2*d,cy+3,foot,y-i],FIRE[1],2)
		var px := x+d*(9+stage*2)
		var py := cy-4+d*swish
		line(x+d*r,cy,px,py,FIRE[1],3)
		dome(px,py,3+stage,4+stage,FIRE)
		poly([px,py,px-1,py-4,px+2,py-4],INK)
		bar(px-2,py-2,2,1,MILK)
	dome(x,cy,r,5+stage,FIRE)
	# 鲨鳍和牙缘是沙蟹的轮廓特征。
	poly([x-4,cy-4,x+2,cy-10-stage*3,x+2,cy-6,x+4,cy-4],WATER[1])
	line(x-4,cy-4,x+2,cy-10-stage*3,WATER[3])
	oval(x,cy+2,r-2,2,MILK)
	_eyes(x,cy-1,3,HONEY)
	for i in range(-3,4,2):
		dot(x+i,cy+2,FIRE[0])
	if stage>0:
		bar(x-3,cy-5,7,1,HONEY)
