extends "res://tools/pixel/brush.gd"
## 叶簇和木质部各自有轮廓、受光和积雪。位置以同一棵树的根部为准。
const Brush := preload("res://tools/pixel/brush.gd")
const X := 96
const Y := 193
const ROOT := Vector2i(X,Y)
const BARK := [Color("201c22"),Color("342528"),Color("53342a"),Color("704a33"),Color("966143"),Color("bd905b")]
const WHITE := [Color("252b32"),Color("504e48"),Color("777568"),Color("aaa692"),Color("ded5b1"),Color("fff5da")]
const LEAF := [Color("131e25"),Color("1a3030"),Color("254235"),Color("3a5936"),Color("577336"),Color("7e9442"),Color("abb454"),Color("d3cf68"),Color("ffdf83")]
const PEACH := [Color("452534"),Color("66313e"),Color("90374f"),Color("b54c64"),Color("df6275"),Color("f8878f"),Color("ffacab"),Color("ffd1bf"),Color("fff0ce")]
const ALMOND := [Color("49323d"),Color("68404f"),Color("91586c"),Color("b16c82"),Color("d48993"),Color("e9a2ac"),Color("f7bdc0"),Color("ffddcf"),Color("fff1da")]
const GOLD := [Color("171e26"),Color("28312d"),Color("424532"),Color("5e5e2e"),Color("867835"),Color("ad8e39"),Color("d6ae44"),Color("efc85a"),Color("ffe784")]
const PINE := [Color("131f27"),Color("18282a"),Color("223832"),Color("324b39"),Color("405f40"),Color("617647"),Color("89994f"),Color("b6b862"),Color("ded77a")]
const JADE := [Color("0f2029"),Color("143737"),Color("175144"),Color("207055"),Color("338450"),Color("559e4c"),Color("8ab752"),Color("bad765"),Color("e0ec85")]
const STRAW := [Color("523b31"),Color("774531"),Color("986030"),Color("b67835"),Color("cc934c"),Color("deaf5d"),Color("ecc177"),Color("f6d185"),Color("ffdd95")]

var parts: Array[Dictionary] = []
var _ramp: Array
var _lean: int


func _init(variation: int) -> void:
	super(192,206,11911 + variation * 733)


func _hang(leaf: Brush, x: int, y: int, center: Vector2i) -> void:
	var area := leaf.image.get_used_rect()
	var origin := Vector2i(x,y) - center + area.position
	parts.append({"image":leaf.image.get_region(area), "at":origin, "center":Vector2i(x,y)-ROOT})


## 用椭球法线定向成簇的碎叶。只有受光边上出现稀疏暖色，不给每一团画黑框。
func _tuft(x: int, y: int, rx: int, ry: int, bias: int, scale := 1) -> void:
	var a := rx+6
	var b := ry+6
	var leaf := Brush.new(a*2+1,b*2+1)
	var lobes := roll(4,8)
	var start := rng.randf()*TAU
	for j in range(-ry-2,ry+3):
		var v := float(j)/ry
		for i in range(-rx-2,rx+3):
			var u := float(i)/rx
			var theta := atan2(v,u)
			var rr := u*u+v*v
			var d := 1. + .12*sin(theta*lobes+start)+.065*cos(theta*11.-start)
			if rr > d: continue
			var diff := -.48*u-.76*v+.38*sqrt(maxf(0.,1.-rr))
			var shade := clampi(floori(2.15+diff*2.6)+bias,0,7)
			leaf.dot(a+i,b+j,_ramp[shade])
	# 叠在外沿的长短枝与不规则反光叶，暗部的叶子更长、更低。
	for i in int(rx*ry*.96):
		var dx := roll(-rx,rx)
		var dy := roll(-ry,ry)
		var u := float(dx)/rx
		var v := float(dy)/ry
		if u*u+v*v>1.08: continue
		var shade := clampi(roundi(2.35-1.61*u-2.46*v)+bias+roll(-1,1),0,7)
		var px := a+dx
		var py := b+dy
		var l := roll(1,3)+scale-1
		var dir := 1 if dx>0 else -1
		leaf.line(px,py,px+dir,py+l,_ramp[shade],2)
		leaf.bar(px-1,py,roll(2,4),1,_ramp[mini(shade+1,8)])
		if shade>=5 and roll(0,3)==0:
			leaf.bar(px-2,py-1,2,2,_ramp[shade+1])
	_hang(leaf,x,y,Vector2i(a,b))


func _limb(a: Vector2i,b: Vector2i,c: Vector2i,r: int,wood: Array) -> void:
	var branch := [a.x,a.y,b.x,b.y,c.x,c.y]
	path(branch,wood[0],r+2)
	path(branch,wood[1],r)
	path([a.x-1,a.y-2,b.x-1,b.y-1,c.x-1,c.y-1],wood[2],maxi(1,r-2))
	line(a.x-2,a.y-1,b.x-1,b.y-1,wood[3],maxi(1,r/3))


func _trunk(height: int, radius: int, wood: Array, palm := false) -> void:
	var x := X
	for i in height:
		var t := float(i)/height
		x = X+roundi(_lean*t + sin(t*(PI if palm else TAU))*2.)
		var r := maxi(2,roundi(radius*(1.-.65*t)+3.*exp(-i*.11)))
		var y := Y-i
		bar(x-r-1,y,r*2+3,1,wood[0])
		for j in range(-r,r+1):
			var f := float(j)/r
			var lit := .45 - .28*f + .32*(1.-f*f)
			var groove := sin(j*1.76+i*.096+sin(i*.24+j*.62)*1.3)
			var value := lit*.86+groove*.128-(.22 if i>height*.76 or i<3 else 0.)
			if palm and i%7==2: value-=.29
			dot(x+j,y,wood[clampi(roundi(value*5),0,5)])
	# 用收尖的曲线把根系接回地表，避免等宽的方形断口。
	for n in 7:
		var side := 1 if n%2 else -1
		var xx := roll(0,radius-1)*side
		var dx := side*roll(radius+4,radius*3+5) + xx/2
		var dy := roll(-7,5)
		if n==6:
			dx = roll(-4,4)
			dy = 7
		var start := roll(9,20)
		# 先画整条阴边再填亮面，避免相邻截面的描边在根上堆成黑块。
		for pass_id in 3:
			for j in range(35):
				var t := float(j)/34.
				var w := roundi(radius*.31*pow(1.-t,.65))
				var px := X+roundi(lerpf(xx,dx,t*t)+sin(t*6.+n)*1.3)
				var py := Y+roundi(dy*t - start*(1.-t)*(1.-t))
				if pass_id==0:
					oval(px,py,w+1,w+1,wood[1])
				elif pass_id==1 and w>0:
					oval(px,py,w,w,wood[2 if n<3 else 3])
				elif pass_id==2 and w>1:
					bar(px-1,py-w+1,2,1,wood[4 if n>1 else 3])
	for j in 24:
		var xx := X+roll(-radius*2-4,radius*2+4)
		var yy := Y+roll(-4,5)
		bar(xx,yy,roll(2,4),2,LEAF[roll(1,3)])
	if wood==WHITE:
		for i in range(8,height-8,5):
			var left := -1 if roll(0,1)==0 else 1
			var px := X+roundi(_lean*float(i)/height+sin(float(i)/height*TAU)*2.)+left*2
			bar(px-2,Y-i,roll(2,5),2,WHITE[roll(0,1)])
			bar(px-1,Y-i-1,3,1,WHITE[4])
	for i in 10:
		var xx := X+roll(-radius*2,radius*2)
		var yy := Y+roll(-2,3)
		line(xx,yy,xx+roll(-3,2),yy-roll(2,6),LEAF[roll(1,4)],2)


func _deciduous(kind: String) -> void:
	var birch := kind=="birch"
	var jungle := kind=="jungle"
	var wood := WHITE if birch else BARK
	_ramp = JADE if jungle else (GOLD if roll(0,4)==0 else LEAF)
	if kind=="peach": _ramp=PEACH if roll(0,2) else ALMOND
	_lean = roll(-7,7)
	var height := roll(136,157) if birch else roll(116,151)
	var width := roll(32,40) if birch else roll(52,62)
	var low := 59 if birch else roll(29,49)
	var tiers := 4
	var tips: Array[Vector2i] = []
	for arm in range(tiers*2):
		var j := arm/2
		var sign_x := -1 if arm%2==0 else 1
		var join := Vector2i(X+roundi(_lean*.45),Y-low-j*15+roll(-5,4))
		var span := sign_x*(width-j*7+roll(-5,4))
		var tip := Vector2i(X+span+_lean,Y-height+52-j*15+roll(-6,7))
		var joint := Vector2i(join.x+roundi(span*rng.randf_range(.31,.66)),join.y-roll(9,28))
		_limb(join,joint,tip,4 if birch else 7-j,wood)
		_limb(joint,joint+Vector2i(-2,-12),tip-Vector2i(sign_x*12,11),3,wood)
		tips.append(tip)
		if jungle and j<=1:
			for m in 3:
				var x := tip.x+roll(-9,10)
				var n := roll(21,48)
				for i in n:
					var off := x+roundi(sin(i*.19)*1.6)
					bar(off,tip.y+i,2,1,JADE[1])
					if i%6==2: line(off,tip.y+i,off+3,tip.y+i-2,JADE[3],2)
	_trunk(height,6 if birch else 11,wood)
	# 后层树荫、枝尖和前层受光面交错，左上明、右下暗。
	for j in range(8):
		var tip := tips[j]
		_tuft((tip.x+X)/2,tip.y+4,roll(14,19),roll(9,14),-2)
	for j in 8:
		var tip := tips[j]
		var bias := int(tip.x<X) + j/4 - 1
		_tuft(tip.x,tip.y,roll(12,17) if birch else roll(17,23),roll(11,16),bias)
		_tuft((tip.x*2+X)/3,tip.y-10,roll(13,19),roll(8,14),bias+1)
	for i in 6:
		var dx := roll(-17,17)
		_tuft(X+dx+_lean,Y-height+32-8*i,roll(16,21),roll(11,15),int(i>=3)+int(dx<0))
	if jungle:
		for i in 4:
			_frond(X+roll(-23,23),Y-height+roll(16,42),-1 if i%2 else 1,roll(21,32),20,JADE)


func _conifer(kind: String) -> void:
	var slim := kind=="cypress"
	_lean = roll(-4,4)
	var height := roll(133,176) if kind=="pine" else roll(102,138)
	var width := roll(16,21) if slim else roll(35,45)
	var tiers := 9 if slim else roll(6,8)
	_ramp = PINE if roll(0,2) else LEAF
	_trunk(height-15,6,BARK)
	for j in tiers:
		var t := float(j)/tiers
		var span := roundi(width*(1.-.77*t)+roll(-3,3))
		var cy := Y-31-roundi((height-45)*t)
		var cx := X+roundi(_lean*t)
		for side in [-1,1]:
			var rx := span+5
			var leaf := Brush.new(rx+10,44)
			var a := 4 if side>0 else rx+5
			var bias := int(side<0)
			leaf.poly([a,2,a+span*side,26,a+side*span/2,29,a,22],_ramp[0])
			for i in range(span,0,-1):
				var bend := roundi(sin(PI*i/span)*4.)
				var y := 4+roundi(18.*i/span)+bend
				var v := clampi(1+bias+roll(0,2)+int(j>tiers-3)-int(i>span*.8),1,6)
				var x := a+int(side)*i
				leaf.line(x,y-1,x+side*3,y+roll(5,10),_ramp[v-1],2)
				leaf.line(x,y,x+side*3,y+4,_ramp[v],2)
				if i%3==1: leaf.line(x-1,y,x+side*2,y+2,_ramp[v+1])
			_hang(leaf,cx,cy,Vector2i(a,19))
		_tuft(cx-3,cy-9,maxi(7,span/3),9,0)
	_tuft(X+_lean,Y-height+7,7,12,1)


func _frond(x: int,y: int,side: int,length: int,lift: int,ramp: Array) -> void:
	var leaf := Brush.new(84,90)
	var a := 5 if side>0 else 78
	var start := Vector2i(a,45)
	for i in length:
		var t := float(i)/length
		var q := Vector2i(a+side*i,45-roundi(lift*sin(t*2.46))+roundi(13.*t*t))
		var w := 3+roundi(10.*sin(PI*t))
		var c := clampi(2+int(side<0)+int(t>.31)+roll(0,1),1,6)
		if i%5 in [0,1,2]:
			leaf.line(q.x,q.y,q.x+side*6,q.y+w+roll(-2,2),ramp[c-2],2)
			leaf.line(q.x,q.y,q.x+side*5,q.y+w-3,ramp[c],2)
		leaf.line(start.x,start.y,q.x,q.y,ramp[c+1],2)
		start = q
	_hang(leaf,x,y,Vector2i(a,45))


func _palm() -> void:
	_lean = roll(-15,15)
	var height := roll(72,109)
	_trunk(height,7,BARK,true)
	for i in 9:
		_frond(X+_lean,Y-height,-1 if i%2 else 1,roll(45,62)-i*4, i*6-10,JADE)
	for i in 3:
		dome(X+_lean+roll(-7,7),Y-height+roll(0,6),5,6,BARK)


func _cactus() -> void:
	var ht := roll(38,69)
	var jade := [Color("25413b"),Color("38604c"),Color("629051"),Color("a2b762")]
	for s in [-1,1,0]:
		var xx := X + int(s)*roll(13,20)
		var base := Y - (0 if s==0 else roll(12,23))
		var yy := base - (ht if s==0 else roll(14,31))
		var r := 7 if s==0 else 5
		line(X,base,xx,base,jade[0],r*2)
		for j in range(-r,r+1):
			line(xx+j,base,xx+j,yy,jade[clampi(2-j/4-abs(j%3),0,3)])
		dome(xx,yy,r,r,jade)
		for i in range(yy,base,6): bar(xx+roll(-3,2),i,2,1,Color("c0cd78"))
		if s==0 or roll(0,1):
			oval(xx,yy-r,4,3,Color("d14252"))
			bar(xx-2,yy-r-2,4,2,Color("ffae68"))
