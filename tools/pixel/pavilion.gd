extends "res://tools/pixel/brush.gd"
## 皇城的每一座门楼均从台基、梁柱、格窗和两坡琉璃瓦逐列搭起。
## 下面两个屏幕轴的斜率与 Lens 相同，屋身不会随转向扭曲。
const JADE := [Color("172832"), Color("203b46"), Color("29525c"), Color("377375"), Color("54948b"), Color("83b19a")]
const BLUE := [Color("202536"), Color("293954"), Color("395274"), Color("516f8a"),Color("678ca3"), Color("91b8be")]
const GOLD := [Color("532d2d"),Color("81432a"),Color("ae6228"),Color("d68c35"),Color("edb74d"),Color("ffe494")]
const GREEN := [Color("233039"),Color("284538"),Color("3c6044"),Color("54834e"),Color("82a457"),Color("b9c46d")]
const STONE := [Color("343642"),Color("51515b"),Color("76757a"),Color("999888"),Color("c1bba4"),Color("e0d4b2")]
const WOOD := [Color("351d29"),Color("502832"),Color("733333"),Color("973c31"),Color("bf563b"),Color("e4804b")]
const Capital := preload("res://tools/capital.gd")
const SIZE := Vector2i(496,344)
const ROOT := Vector2i(248,333)
var roof := JADE
var style: String
var main_face := 1
var grand: bool
var depth: int
var span: int


func _init(kind: String, turn: int) -> void:
	super(SIZE.x,SIZE.y,kind.hash())
	style = kind
	grand = kind in ["map","wild"]
	match style:
		"map": roof = GOLD
		"home","herb": roof = GREEN
		"arena","pc": roof = BLUE
		"smith","notice": roof = [Color("2d2730"),Color("4e3438"),Color("753f3b"),Color("a35342"),Color("bd6748"),Color("df9364")]
	var dims := Capital.footprint(style)
	span = int(dims.x)
	depth = int(dims.y)
	main_face = -1 if turn%2==0 else 1
	if main_face==1:
		var tmp := depth
		depth = span
		span = tmp


func build() -> Image:
	var base := ROOT
	# 平台石沿与两侧立面由同一座标接合。
	for side in [-1,1]:
		var length := span if side<0 else depth
		_facade(base,side,length)
	var height := 111 if grand else 94
	var center_y := base.y-height-10
	_roof(base.x,center_y,span+12,depth+12,42 if grand else 34)
	if grand:
		var upper := center_y-(span+depth)/4-36
		bar(base.x-32,upper-18,65,28,WOOD[1])
		for k in range(-3,4):
			bar(base.x+k*9-2,upper-13,6,19,GOLD[3])
			bar(base.x+k*9,upper-12,2,18,WOOD[2])
		_roof(base.x,upper+21,101,87,27)
	return finish(Color("221a27"))


func _facade(o: Vector2i, s: int, length: int) -> void:
	var height := 111 if grand else 94
	var door := length/2
	var radius := 29 if grand else 20
	var facing := s==main_face
	var panel_span := 31 if grand else 24
	var bias := 1 if s<0 else 0
	for i in range(0,length+5):
		var x := o.x+s*i
		var y := o.y-i/2
		var base := y-7
		bar(x,y-7,1,9,STONE[bias+1])
		bar(x,y-6,1,4,STONE[2+bias+int((i/12)%3==0)])
		if i%12==0:
			bar(x,y-6,1,4,STONE[1])
		dot(x,y-7,STONE[4+bias])
		dot(x,y-1,STONE[2+bias])
		if i>=length:
			continue
		var index := (i+2)%panel_span
		bar(x,base-height,1,height,WOOD[1+bias])
		# 黄铜窗楞、斜挑梁和窗下横板。
		if index>=5:
			var wide := (index-5)%4==0
			var c: Color = WOOD[1] if wide else GOLD[2+bias]
			bar(x,base-height+7,1,height-37,c)
			bar(x,base-29,1,2,WOOD[0])
			bar(x,base-26,1,15,WOOD[2+bias])
			bar(x,base-24,1,10,WOOD[1+bias])
			for k in range(10,height-29,7):
				dot(x,base-height+k,WOOD[1])
			dot(x,base-8,GOLD[1])
			dot(x,base-7,GOLD[3])
			bar(x,base-6,1,4,WOOD[2+bias])
		else:
			bar(x,base-height,1,height,WOOD[2+bias+int(index==2)])
			if index==0:
				bar(x,base-height,1,height,WOOD[0])
			dot(x,base-3,GOLD[3])
			bar(x,base-2,1,2,STONE[bias+3])
		if facing and absi(i-door)<radius:
			var di := i-door
			var top := base-height+7+roundi(float(di*di)/(radius*radius)*4.)
			bar(x,top,1,base-top,WOOD[0])
			bar(x,top,1,1,GOLD[4])
			if not grand:
				bar(x,top+2,1,base-top-2,WOOD[2] if i%4 else WOOD[1])
				if di==0:
					bar(x,top+2,1,base-top-2,WOOD[0])
				if absi(di) in [4,5]:
					bar(x,base-43,1,3,GOLD[5])
			else:
				bar(x,top+3,1,base-top-3,Color("182735"))
				bar(x,base-6,1,6,STONE[1])
			for step in 3:
				bar(x,base+step*3+1,1,2,STONE[4-step%2])
				dot(x,base+step*3+3,STONE[2])
		bar(x,base-height,1,4,WOOD[0])
		dot(x,base-height+4,WOOD[3+bias])
		if index in [0,1,2,3]:
			bar(x,base-height,1,6,JADE[2+index%2])
			dot(x,base-height+6,GOLD[4])
	if facing:
		for side in [-1,1]:
			var bx := door+int(side)*(radius+8)
			var x := o.x+bx*s
			var y := o.y-bx/2-height+18
			line(x,y-13,x,y,WOOD[0])
			oval(x,y,5,7,WOOD[0])
			oval(x,y,4,6,Color("e45b34"))
			oval(x-1,y,2,5,Color("ffa345"))
			line(x-2,y-3,x-2,y+2,Color("ffe471"))
			bar(x-2,y-7,5,2,GOLD[2])
			bar(x-2,y+6,5,1,GOLD[4])
			line(x,y+7,x,y+10,GOLD[4])


func _roof(cx: int, y: int, left: int, right: int, high: int) -> void:
	# 瓦垄从正脊延至飞檐，面与面交界用铜脊收边。每排瓦错开半片。
	var width := left+right
	var ridge_y := y-width/4-high
	var middle := cx+(right-left)/2
	var ridge_left := middle-maxi(6,(left-right)/2)
	var ridge_right := middle+maxi(6,(right-left)/2)
	for i in range(-left,right+1):
		var x := cx+i
		var ratio := absf(float(i)/(left if i<0 else right))
		var curl := roundi(8.*pow(ratio,6.))
		var base := y-absi(i)/2-curl
		var shade := int(i<0)
		var top := ridge_y
		if x < ridge_left:
			top += roundi(float(ridge_left-x)*(y-left/2-8-ridge_y)/float(ridge_left-cx+left))
		if x > ridge_right:
			top += roundi(float(x-ridge_right)*(y-right/2-8-ridge_y)/float(cx+right-ridge_right))
		bar(x,base-1,1,7,WOOD[0])
		bar(x,base,1,4,roof[1])
		dot(x,base+2,GOLD[1+shade])
		if absi(i)%6==0:
			bar(x,base+3,1,3,WOOD[3])
			dot(x,base+3,GOLD[4])
		for yy in range(top,base+1):
			var f := float(yy-top)/maxi(1,base-top)
			var courses := int((base-yy)*.22)
			var rib := posmod(i+roundi(i*(1.-f)*.31)+courses%2,5)
			var sh := 1+shade+int(rib<4)+int(rib==1 and (base-yy)%5<3)-int((base-yy)%5==4 and rib>1)
			dot(x,yy,roof[clampi(sh,0,5)])
		dot(x,base,roof[4] if i%3 else roof[1])
		bar(x,top-1,1,3,roof[0])
		dot(x,top-1,roof[4])
	for sign_x: int in [-1,1]:
		var sx := cx+int(sign_x)*(left if sign_x<0 else right)
		var ey := y-(left if sign_x<0 else right)/2-7
		path([sx,ey+1,sx+int(sign_x)*3,ey-3,sx+int(sign_x)*3,ey-7],GOLD[1],3)
		line(sx,ey,sx+int(sign_x)*3,ey-5,GOLD[4])
		line(cx,y-1,middle,ridge_y+1,roof[0],5)
		line(cx,y-2,middle,ridge_y,GOLD[3],3)
		line(cx-1,y-2,middle-1,ridge_y,GOLD[5])
	line(ridge_left-2,ridge_y-1,ridge_right+2,ridge_y-1,GOLD[2],4)
	line(ridge_left-3,ridge_y-3,ridge_right+3,ridge_y-3,GOLD[4])
	for x in [ridge_left,ridge_right]:
		bar(x-1,ridge_y-7,3,5,GOLD[3])
		dot(x-1,ridge_y-7,GOLD[5])
		dot(x,ridge_y-8,GOLD[3])
	# 门楼的鲸尾吻兽。
	if grand:
		path([middle-9,ridge_y-9,middle-4,ridge_y-8,middle,ridge_y-3,middle+5,ridge_y-9,middle+9,ridge_y-10],GOLD[4],3)
		line(middle,ridge_y-4,middle,ridge_y,GOLD[3],2)
