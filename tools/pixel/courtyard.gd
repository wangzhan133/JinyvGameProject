extends "res://tools/pixel/brush.gd"
## 家园院墙和竞技场台阶按地块与可行走范围绘制，透明处由草地材质接管。
const Yard := preload("res://tools/world/yard.gd")
const Trial := preload("res://tools/combat/trial_rules.gd")
const SHADOW := Color("19202d66")
const STONE := [Color("353741"),Color("51555e"),Color("646a6e"),Color("797f7c"),Color("979887"),Color("c3c0a3")]
const SLAB := [Color("52595a"),Color("626665"),Color("6c736d"),Color("72776f"),Color("797c72"),Color("8c8d7a")]
const JADE := [Color("1e353f"),Color("285155"),Color("39706d"),Color("5d9384"),Color("84b599"),Color("b8ceb2")]
const GOLD := [Color("653820"),Color("a35822"),Color("ce8124"),Color("efa838"),Color("ffd36b"),Color("fff2b0")]
const RED := [Color("4a2428"),Color("6e3029"),Color("94392a"),Color("ae4330"),Color("c85532"),Color("de7140")]
const BRASS := Color("d0a956")
const IVORY := Color("f6dfaa")


func _init() -> void:
	super(640,360,5973)


func paint(zone: String) -> Image:
	match zone:
		"home": _garden()
		"arena": _arena()
	return image


## 错缝铺砌。台基的缝较深，街面和擂台只点出部分磨亮的上缘。
func _courses(area: Rect2i, span: int, rise: int, ramp: Array) -> void:
	var left := area.position.x
	var right := area.end.x
	bar(left,area.position.y,area.size.x,area.size.y,ramp[0])
	for y in range(area.position.y,area.end.y,rise):
		var depth := mini(rise,area.end.y-y)
		for u in range(left-(y/rise%2)*span/2,right,span):
			var x := maxi(u,left)
			var width := mini(u+span,right)-x
			var tint := roll(2,4)
			bar(x,y,width-1,depth-1,ramp[tint])
			bar(x,y,roll(width/3,width),1,ramp[tint+1])
			if depth>=14 and width>15:
				# 大石板保留低对比磨痕，横向短笔不干扰地面攻击提示。
				var mark := x+roll(4,width-10)
				var ay := y+roll(5,depth-5)
				bar(mark,ay,6,1,ramp[tint-1])
				bar(mark+3,ay+1,4,1,ramp[tint+1])
			if depth>=5 and width>=6:
				bar(x+roll(1,width-5),y+depth-2,roll(2,4),1,ramp[tint-1])
				if roll(0,2)==0:
					bar(x+roll(1,width-4),y+roll(1,depth-3),2,1,ramp[tint+1])


func _frame(r: Rect2i,c: Color,thick := 1) -> void:
	bar(r.position.x,r.position.y,r.size.x,thick,c)
	bar(r.position.x,r.end.y-thick,r.size.x,thick,c)
	bar(r.position.x,r.position.y,thick,r.size.y,c)
	bar(r.end.x-thick,r.position.y,thick,r.size.y,c)


func _diamond(x: int,y: int,r: int,c: Color) -> void:
	for row in range(-r,r+1):
		var dx := r-absi(row)
		bar(x-dx,y+row,dx*2+1,1,c)


func _circle(x: int,y: int,r: int,thick: int,c: Color) -> void:
	for dy in range(-r,r+1):
		var outer := floori(sqrt((r+.5)*(r+.5)-dy*dy))
		var inner := floori(sqrt(maxf(0.,(r-thick+.5)*(r-thick+.5)-dy*dy)))
		if absi(dy)>r-thick: bar(x-outer,y+dy,outer*2+1,1,c)
		else:
			bar(x-outer,y+dy,outer-inner,1,c)
			bar(x+inner+1,y+dy,outer-inner,1,c)


## 墙上悬挂的双尾锦幡。玉色织地和朱砂绣边都用同一枚鱼尾徽记。
func _standard(x: int,y: int,drop: int,cloth: Array) -> void:
	var b := y+drop
	poly([x-7,y+2,x+8,y+2,x+8,b+2,x+1,b-2,x-6,b+2],SHADOW)
	poly([x-6,y,x+6,y,x+6,b,x,b-4,x-6,b],cloth[0])
	poly([x-5,y,x+5,y,x+5,b-2,x,b-5,x-5,b-2],cloth[2])
	bar(x-3,y+1,2,drop-6,cloth[3])
	bar(x-5,y+1,1,drop-4,BRASS)
	bar(x+5,y+1,1,drop-4,BRASS)
	bar(x-8,y-1,17,3,GOLD[0])
	bar(x-8,y-1,17,1,GOLD[4])
	for s: int in [-1,1]:
		bar(x+s*7-1,y-2,3,3,GOLD[2])
		dot(x+s*7-1,y-2,GOLD[5])
		path([x+3*s,y+7,x+2*s,y+9,x,y+11,x,y+13],GOLD[4])
		bar(x+s*2-1,y+8,2,1,GOLD[5])
	_diamond(x,y+5,1,GOLD[4])


func _lantern(x: int,y: int) -> void:
	bar(x-1,y-7,3,15,RED[0])
	oval(x,y,4,5,RED[0])
	oval(x,y,3,4,RED[4])
	bar(x-2,y-3,4,7,GOLD[2])
	bar(x-2,y-2,3,5,GOLD[4])
	bar(x-1,y-2,1,5,GOLD[5])
	for off in [-5,4]:
		bar(x-3,y+off,7,2,GOLD[0])
		bar(x-2,y+off,5,1,GOLD[3])
	bar(x,y+6,1,4,RED[5])


## 镶嵌石纹。左右展开的鲸尾、浪花和四枚菱星刻在同一圆盘内。
func _flukes(cx: int,cy: int,scale: int,tones: Array) -> void:
	for s: int in [-1,1]:
		var a := s*scale
		poly([cx,cy-5*scale,cx+3*a,cy-9*scale,cx+9*a,cy-13*scale,cx+17*a,cy-15*scale,
			cx+23*a,cy-15*scale,cx+32*a,cy-20*scale,cx+30*a,cy-13*scale,cx+27*a,cy-9*scale,
			cx+20*a,cy-5*scale,cx+11*a,cy-2*scale,cx+6*a,cy+4*scale,cx+3*a,cy+11*scale,
			cx+4*a,cy+14*scale,cx,cy+14*scale],tones[0])
		poly([cx,cy-3*scale,cx+6*a,cy-10*scale,cx+18*a,cy-14*scale,cx+24*a,cy-14*scale,
			cx+30*a,cy-17*scale,cx+25*a,cy-10*scale,cx+12*a,cy-5*scale,cx+6*a,cy,
			cx+2*a,cy+9*scale,cx,cy+10*scale],tones[1])
		path([cx+2*a,cy-4*scale,cx+7*a,cy-9*scale,cx+16*a,cy-12*scale,cx+22*a,cy-12*scale],tones[2],scale)
		path([cx+8*a,cy-3*scale,cx+14*a,cy-7*scale,cx+22*a,cy-9*scale],tones[2],scale)
		_diamond(cx+17*a,cy+6*scale,2*scale,tones[1])
		_diamond(cx+23*a,cy+2*scale,scale,tones[1])
		for j in 2:
			var y := cy+(12+j*5)*scale
			path([cx,y,cx+3*a,y+scale,cx+8*a,y+scale,cx+15*a,y-2*scale,cx+21*a,y-2*scale,
				cx+(29-j*4)*a,y+scale],tones[0],scale*2)
			bar(mini(cx+15*a,cx+21*a),y-3*scale,5*scale,scale,tones[2])
	_diamond(cx,cy-20*scale,4*scale,tones[0])
	_diamond(cx,cy-20*scale,2*scale,tones[2])
	_diamond(cx,cy-28*scale,scale,tones[1])


func _medallion(center: Vector2i,r: int,scale: int) -> void:
	var x := center.x
	var y := center.y
	var tones := [JADE[0],Color("e3d4b0"),Color("c9bb99"),JADE[0],GOLD[4],JADE[1],JADE[2],JADE[2],JADE[1],GOLD[4],JADE[0]]
	if scale==2: tones = [STONE[0],SLAB[5],SLAB[2],JADE[0],BRASS,JADE[1],JADE[2],JADE[2],JADE[1],BRASS,JADE[0]]
	for i in tones.size():
		_circle(x,y,r-i*scale,scale,tones[i])
	for k in 32:
		var v := Vector2.from_angle(k*TAU/32.)
		var p := center+Vector2i((v*(r-7*scale)).round())
		var q := center+Vector2i((v*(r-3*scale)).round())
		var t := center+Vector2i((v*r).round())
		line(q.x,q.y,t.x,t.y,SLAB[1],scale)
		if k%4==0:
			_diamond(p.x,p.y,5*scale,JADE[0])
			_diamond(p.x,p.y,4*scale,GOLD[4])
			_diamond(p.x,p.y,2*scale,RED[2])
			_diamond(p.x,p.y,scale,RED[4])
		else:
			_diamond(p.x,p.y,scale,JADE[4] if k%2 else IVORY)
	_circle(x,y,r-27,1,SLAB[5])
	_circle(x,y,r-29,1,SLAB[1])
	_flukes(x,y+6,2,[SLAB[0],SLAB[5],Color("bbaa77")])


func _garden() -> void:
	# 仅占用碰撞圈和北侧工具栏下的墙面，不借用任何一格土地。
	var start := Vector2i((Yard.ORIGIN+Vector2(Yard.LAND.position*Yard.CELL))*.5)
	var end := start+Yard.LAND.size*Yard.CELL/2
	for x in [0,end.x]:
		bar(x,0,start.x,h,JADE[0])
		bar(x+1,0,start.x-2,h,JADE[2])
		bar(x+2,0,1,h,JADE[4])
		for y in range(start.y,h,4):
			bar(x+1,y,start.x-2,1,JADE[1])
		for y in range(start.y,h,40):
			bar(x,y,start.x,7,RED[0])
			bar(x+1,y+1,start.x-2,4,RED[3])
			bar(x,y,start.x,1,GOLD[3])
			bar(x+2,y+2,3,2,GOLD[4])
	bar(0,0,w,start.y,RED[1])
	bar(0,10,w,15,Color("dbc6a0"))
	_courses(Rect2i(0,start.y-5,w,5),16,5,STONE)
	for x in range(0,w,40):
		bar(x,8,7,19,RED[0])
		bar(x+1,8,5,18,RED[3])
		bar(x+1,10,1,16,RED[5])
		bar(x,22,7,1,GOLD[3])
		bar(x,24,7,3,STONE[3])
		oval(x+23,17,6,6,RED[1])
		oval(x+23,17,5,5,JADE[2])
		for j in [-3,0,3]:
			bar(x+23+j,14,1,7,JADE[5])
			bar(x+20,17+j,7,1,JADE[5])
	for y in [0,end.y]:
		bar(0,y,w,8,JADE[0])
		for x in range(0,w,4):
			bar(x,y+1,4,5,JADE[1])
			bar(x+1,y,2,6,JADE[2])
			bar(x+1,y+1,1,4,JADE[4])
			bar(x,y+5,3,2,JADE[3])
		bar(0,y,w,1,GOLD[3])
	for x in [3,w-6]: _lantern(x,16)


## 擂台内场的四枚回纹压角。低对比石刻保留战斗预警的识别度。
func _meander(x: int,y: int,sx: int,sy: int) -> void:
	for pair in [false,true]:
		var points := []
		for pair_xy in [Vector2i(0,0),Vector2i(62,0),Vector2i(62,4),Vector2i(16,4),
				Vector2i(16,16),Vector2i(34,16),Vector2i(34,9),Vector2i(21,9),Vector2i(21,12)]:
			var offset: Vector2i = Vector2i(pair_xy.y,pair_xy.x) if pair else pair_xy
			points.append(x+offset.x*sx)
			points.append(y+offset.y*sy)
		path(points,SLAB[0],3)
		path(points,BRASS)
	_diamond(x+8*sx,y+8*sy,4,SLAB[0])
	_diamond(x+8*sx,y+8*sy,2,BRASS)


func _rail(x: int,y: int) -> void:
	bar(x-5,y-12,11,14,STONE[0])
	bar(x-3,y-11,7,10,STONE[2])
	bar(x-3,y-11,3,8,STONE[4])
	bar(x-5,y-3,11,4,STONE[1])
	bar(x-5,y-3,10,1,STONE[5])
	bar(x-5,y-13,11,3,STONE[1])
	bar(x-5,y-13,10,1,STONE[5])
	dome(x,y-15,4,4,STONE)
	bar(x-2,y-18,3,2,STONE[5])


func _arena() -> void:
	var ring := Rect2i(Trial.PLAY_AREA)
	var center := Vector2i(Trial.CENTER)
	_courses(Rect2i(0,0,w,h),16,7,STONE)
	for y in [4,17,30,h-18,h-8]:
		bar(0,y,w,8,RED[0])
		bar(0,y,w,5,RED[2])
		bar(0,y,w,2,RED[4])
		for x in range(5,w,13):
			bar(x,y,1,5,RED[1])
	for d in range(15,35,6):
		_frame(ring.grow(d),STONE[0],6)
		_frame(ring.grow(d),STONE[3],4)
		_frame(ring.grow(d),STONE[4])
	for y in [ring.position.y-7,ring.end.y+30]:
		bar(0,y-10,w,7,STONE[0])
		bar(0,y-10,w,3,STONE[4])
		bar(0,y-10,w,1,STONE[5])
		for x in range(16,w,32): _rail(x,y)
	for x in range(64,w,128):
		_standard(x,17,34,RED)
		_lantern(x-19,28)
		_lantern(x+19,28)
	for x in [15,w-16]:
		for y in [94,192,290]:
			_standard(x,y-15,34,RED)
			_lantern(x,y-21)
	for i in 10:
		var trim: Color = [STONE[0],STONE[2],STONE[4],JADE[0],BRASS,JADE[2],JADE[2],JADE[1],GOLD[4],STONE[0]][i]
		_frame(ring.grow(10-i),trim)
	_courses(ring,32,16,SLAB)
	_frame(ring.grow(-1),SLAB[5])
	_frame(ring.grow(-3),SLAB[1])
	for sx: int in [-1,1]:
		var x := ring.position.x+9 if sx>0 else ring.end.x-10
		for sy: int in [-1,1]:
			var y := ring.position.y+9 if sy>0 else ring.end.y-10
			_meander(x,y,sx,sy)
		# 观战区通往中场的金线，靠近徽章的石块做成插接的菱形。
		var tip := center.x-sx*135
		bar(mini(x+14*sx,tip),center.y-1,absi(x+14*sx-tip),3,SLAB[1])
		line(x+14*sx,center.y,tip,center.y,BRASS)
		for size: int in [4,8,13]:
			var u := tip-(size-4)*sx*4
			_diamond(u,center.y,size+1,SLAB[1])
			_diamond(u,center.y,size,BRASS)
			_diamond(u,center.y,size-2,SLAB[2])
			_diamond(u,center.y,size/3,SLAB[5])
	_medallion(center,111,2)
