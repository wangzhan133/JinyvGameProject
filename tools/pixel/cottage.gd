extends "res://tools/pixel/brush.gd"
## 安澜居的三种宅院，屋基九格宽、五格深。房屋锚点在台阶上方 18 原画像素。
const STYLES := ["琉璃院", "月洞居", "徽风院"]
const LAMP := Vector2i(27,-9)
const IVORY := Color("ebdfc1")
const SNOW_TILE := [Color("334459"),Color("49617b"),Color("657d99"),Color("809bb6"),Color("b2ccde"),Color("dbeaf2"),Color("f2f8f9"),Color("fffdf4")]
const INK_TILE := [Color("171f2e"),Color("20283a"),Color("303c50"),Color("40536a"),Color("536981"),Color("688591"),Color("93a7ad"),Color("d4d8c6")]
const ROOT := Vector2i(80,118)
const X := ROOT.x
const Y := ROOT.y
const OCHRE := [Color("4d2826"),Color("814126"),Color("a85726"),Color("cf7529"),Color("e89632"),Color("f6b541"),Color("ffda6d"),Color("fff0ab")]
const JADE := [Color("172935"),Color("18434a"),Color("236065"),Color("287a75"),Color("3a9082"),Color("51ab8d"),Color("8dc994"),Color("d1e5ab")]
const RED := [Color("321d29"),Color("59232c"),Color("802831"),Color("ab332d"),Color("ce4631"),Color("ec6842"),Color("ff9d59")]
const ROCK := [Color("333141"),Color("5b5562"),Color("807b78"),Color("aaa493"),Color("cdc4a4"),Color("e6debf"),Color("fff0c8")]
const BRASS := Color("e8b052")
const LIGHT := Color("ffe393")
const BEAM := Color("1e3741")
const EDGE := Color("291d2c")
const LACQUER := Color("6c3028")
const ANCHOR := ROOT-Vector2i(0,18)
var _winter := false


func _init() -> void:
	super(161,124,86341)


func build(style := 0, winter := false) -> Image:
	_winter = winter
	match style:
		1: _moon_gate()
		2: _courtyard()
		_: _jade_hall()
	# 两个灯心与批绘的光源使用同一锚点，风雪和昼夜不移动台基。
	for s: int in [-1,1]:
		var at := X+s*LAMP.x
		_lantern(at,ANCHOR.y+LAMP.y,style==1)
	return finish(EDGE)


func _jade_hall() -> void:
	# 两层檐口之间留一排明窗。飞檐和屋脊控制在九格屋基之内。
	_plinth(X,Y,31,7,9)
	_front(27,Y-39,Y-7,8)
	bar(X-18,Y-54,37,16,RED[0])
	bar(X-18,Y-53,37,15,RED[3])
	for i in [-1,0,1]:
		_lattice(X+int(i)*11-4,Y-51,8,6)
	# 北排地块的锚点离画面顶端仅 52 像素，收短上层脊饰与层高。
	_roof(X,Y-55,24,13,7,JADE)
	_roof(X,Y-39,32,18,8,JADE)
	bar(X-9,Y-37,19,8,OCHRE[2])
	bar(X-8,Y-36,17,6,BEAM)
	# 鲸纹照壁和回纹门楣。
	path([X-6,Y-35,X-4,Y-34,X-2,Y-34,X,Y-31,X+2,Y-34,X+4,Y-34,X+6,Y-35],BRASS,2)
	line(X-4,Y-35,X-1,Y-33,LIGHT)
	line(X+4,Y-35,X+1,Y-33,LIGHT)
	for s: int in [-1,1]:
		_rail(X-24 if s<0 else X+11,Y-6,12)
		_pot(X+s*26,Y-1,s<0)


func _moon_gate() -> void:
	_plinth(X,Y,32,5,8)
	var cy := Y-20
	# 白墙夹月洞，洞内是一条石径、竹叶和远处的暖窗。
	bar(X-31,Y-33,63,28,ROCK[3])
	bar(X-31,Y-29,63,20,IVORY)
	bar(X-30,Y-10,61,1,ROCK[5])
	for s: int in [-1,1]:
		_lattice(X+s*21-4,cy-5,8,10,Color("ffc881"))
		_post(X+s*30,Y-35,Y-5,3)
	oval(X,cy,15,15,ROCK[4])
	oval(X,cy,14,14,INK_TILE[1])
	oval(X,cy,12,12,INK_TILE[4])
	oval(X,cy,11,11,Color("173c3e"))
	oval(X,cy+3,8,6,Color("2a6053"))
	poly([X-6,cy+12,X-1,cy+3,X+4,cy+3,X+7,cy+12],ROCK[3])
	for j in range(4):
		bar(X-j-1,cy+4+j*2,5+j*2,1,ROCK[5])
	# 洞内有远房的亮窗、影壁和竹枝，留出一条进深。
	bar(X-5,cy-6,11,7,RED[1])
	_lattice(X-3,cy-5,7,5,Color("ffcf73"))
	line(X-9,cy-7,X+6,cy-7,INK_TILE[0],2)
	line(X-7,cy+4,X-6,cy-9,JADE[5])
	for j in 3:
		var y := cy-j*3
		line(X-6,y,X-3,y-2,JADE[5+j%2],2)
		line(X-7,y+2,X-10,y-1,JADE[4])
	bar(X-32,Y-36,65,4,INK_TILE[1])
	for x in range(X-31,X+32,3): bar(x,Y-36,2,2,INK_TILE[5])
	# 从主门后露出两座偏房。
	for s: int in [-1,1]:
		_roof(X+s*20,Y-37,12,6,7,INK_TILE)
	_roof(X,Y-37,22,11,15,INK_TILE)
	bar(X-6,Y-35,13,5,BEAM)
	bar(X-5,Y-34,11,1,BRASS)
	for s: int in [-1,1]:
		_pot(X+s*26,Y-1,s>0)
	# 斜伸出墙的红梅，枝干从左侧屋檐后探出。
	path([X-24,Y-45,X-27,Y-51,X-23,Y-56,X-24,Y-62],LACQUER,2)
	line(X-23,Y-55,X-16,Y-58,LACQUER,2)
	line(X-26,Y-52,X-32,Y-56,LACQUER,2)
	for p: Vector2i in [Vector2i(-31,-56),Vector2i(-27,-52),Vector2i(-24,-60),Vector2i(-20,-57),Vector2i(-16,-59)]:
		oval(X+p.x,Y+p.y,3,2,Color("a6424d"))
		oval(X+p.x-1,Y+p.y-1,2,2,Color("ef8580"))
		dot(X+p.x,Y+p.y-2,LIGHT)


func _courtyard() -> void:
	# 三叠封火山墙，灰瓦随阶向上收分。深木格与粉墙之间留大块空白。
	var tile := SNOW_TILE if _winter else INK_TILE
	_plinth(X,Y,31,6,8)
	bar(X-30,Y-53,61,46,ROCK[3])
	bar(X-30,Y-37,61,25,IVORY)
	bar(X-29,Y-35,59,2,ROCK[4])
	bar(X-28,Y-12,57,4,ROCK[2])
	bar(X-29,Y-12,59,1,ROCK[5])
	for s: int in [-1,1]:
		_lattice(X+16*s-5,Y-31,10,14)
		_post(X+10*s,Y-37,Y-6,3)
		# 两边的墙帽分三段，透出中间的正屋。
		for k in 3:
			var px := X+s*(30-4*k)
			var top := Y-44-k*9
			bar(px-3,top,7,10,ROCK[4])
			bar(px-2,top,5,10,IVORY)
			bar(px-4,top-1,9,3,INK_TILE[1])
			bar(px-4,top-2,9,2,tile[4])
			bar(px-4,top-3,8,1,tile[6])
			bar(px+3*s,top-5,2,4,INK_TILE[2])
	_door(X,Y-6,8,29)
	bar(X-22,Y-56,45,15,INK_TILE[1])
	for j in range(13):
		var half := 19+j/3
		bar(X-half,Y-55+j,half*2+1,1,tile[4 if j%4 else 3])
		for i in range(-6,7):
			var x := X+roundi(float(i)*half/6.)
			bar(x,Y-55+j,1,1,tile[6 if i<=0 else 5])
			dot(x+1,Y-55+j,tile[2])
	bar(X-19,Y-58,39,3,INK_TILE[2])
	bar(X-19,Y-58,39,1,tile[5])
	bar(X-30,Y-42,61,6,INK_TILE[0])
	bar(X-31,Y-42,63,2,tile[4])
	for i in range(-30,31,3):
		bar(X+i,Y-40,2,2,INK_TILE[3])
	bar(X-9,Y-37,19,3,LACQUER)
	for s: int in [-1,1]:
		bar(X+27*s-1,Y-37,3,29,RED[1])
		bar(X+27*s-2,Y-11,5,6,ROCK[2])
		_pot(X+s*23,Y-2,s>0)


## 琉璃瓦。圆筒瓦的迎光、侧光和勾头随坡面变化，远端垄距变窄。
func _roof(cx: int, y: int, r: int, ridge: int, rise: int, tile: Array) -> void:
	if _winter: tile = SNOW_TILE
	var lift := clampi(r/6,4,10)
	var ridge_y := y-rise
	var ribs := roundi(r*.29)
	for dx in range(-r,r+1):
		var f := absf(float(dx)/r)
		var wing := roundi(lift*pow(f,4.2))
		var edge := y-wing
		var hip := clampf(float(absi(dx)-ridge)/maxi(1,r-ridge),0.,1.)
		var top := ridge_y+roundi((rise-lift)*pow(hip,.68))
		var xx := cx+dx
		var member := posmod(dx,4)
		bar(xx,edge-1,1,6,EDGE)
		bar(xx,edge+1,1,2,RED[2+int(member<2)])
		dot(xx,edge+3,JADE[4] if member<3 else JADE[1])
		for yy in range(top,edge+1):
			var v := float(yy-top)/maxi(1,edge-top)
			var u := float(dx)*ribs/(r*(.94+.06*v))
			var flute := fposmod(u,1.)
			var shade := int(flute<.28)-int(flute>.73)
			var light := 4 + shade + int(v>.45 and v<.80)-int(v<.19)-int(dx>r*.42)
			if hip>0. and v<hip*.70: light -= 1
			if (yy+wing)%6==0 and flute>.30 and flute<.74: light-=1
			dot(xx,yy,tile[clampi(light,1,6)])
		dot(xx,edge-1,tile[2])
		dot(xx,edge,tile[6 if member<2 else 4])
		if hip>0.:
			dot(xx,top,EDGE)
			dot(xx,top+1,tile[6 if dx<0 else 5])
			dot(xx,top+2,tile[4])
	# 垂脊起自正脊两端，角梁末端上翘，脊兽向外。
	for s: int in [-1,1]:
		var end := cx+s*r
		var tip := y-lift
		path([end-7*s,tip+3,end-3*s,tip+1,end,tip-3,end+s,tip-3],EDGE,3)
		path([end-7*s,tip+2,end-3*s,tip,end,tip-4,end+s,tip-4],tile[6])
		bar(end-1,tip-3,2,3,tile[4])
	bar(cx-ridge-1,ridge_y-3,ridge*2+3,5,tile[1])
	bar(cx-ridge,ridge_y-3,ridge*2+1,2,tile[5])
	bar(cx-ridge,ridge_y-3,ridge+2,1,tile[7])
	for dx in range(-ridge+2,ridge-1,4): bar(cx+dx,ridge_y-1,2,1,tile[4])
	for s: int in [-1,1]:
		var px := cx+ridge*s
		var tip := maxi(Y-67,ridge_y-8)
		path([px-2*s,ridge_y-1,px+2*s,ridge_y-5,px+s,tip,px-s,tip+1],tile[1],3)
		path([px-3*s,ridge_y-2,px+s,ridge_y-6,px,tip,px-2*s,tip+1],tile[5],2)
		bar(px-2,ridge_y-4,4,2,tile[6])
		dot(px,ridge_y-6,tile[7])


func _brackets(cx: int, y: int, r: int) -> void:
	bar(cx-r,y,r*2+1,11,EDGE)
	bar(cx-r,y+6,r*2+1,4,JADE[2])
	bar(cx-r,y+10,r*2+1,1,OCHRE[4])
	for i in range(-r+3,r-1,8):
		var x := cx+i
		bar(x-3,y+3,7,2,JADE[4])
		bar(x-2,y+5,5,2,JADE[3])
		bar(x-1,y+6,3,3,JADE[5])
		bar(x-2,y+4,4,1,JADE[6])
		bar(x-1,y+7,2,2,LIGHT)
		bar(x+2,y+8,3,1,JADE[5])
	bar(cx-r,y+11,r*2+1,1,RED[1])


func _post(x: int, top: int, bottom: int, thick := 5) -> void:
	var left := x-thick/2
	bar(left-1,top,thick+2,bottom-top,RED[0])
	bar(left,top,thick,bottom-top-2,RED[2])
	bar(left,top+4,thick-1,bottom-top-6,RED[4])
	bar(left,top+7,1,bottom-top-9,RED[5])
	bar(left,top+3,thick,1,BRASS)
	bar(left,bottom-5,thick,2,RED[1])
	bar(left,bottom-5,thick,1,BRASS)
	bar(left-1,bottom-3,thick+2,3,ROCK[1])
	bar(left-1,bottom-3,thick+1,1,ROCK[5])
	bar(left-2,bottom-1,thick+3,1,ROCK[3])


func _lattice(x: int, y: int, width: int, height: int, glass := Color("e9b879")) -> void:
	bar(x-2,y-2,width+4,height+5,RED[0])
	bar(x-1,y-1,width+2,height+2,RED[3])
	bar(x,y,width,height,glass)
	bar(x,y,width,3,glass.darkened(.29))
	for col in range(x+2,x+width-1,3): bar(col,y,1,height,LACQUER)
	for row in range(y+2,y+height,4): bar(x,row,width,1,LACQUER)
	bar(x-1,y+height+1,width+2,1,RED[5])


func _door(x: int, base: int, r: int, height: int, open := false) -> void:
	var y := base-height
	bar(x-r-2,y-2,r*2+5,height+2,RED[0])
	bar(x-r,y,r*2+1,height,RED[3])
	for side: int in [-1,1]:
		var end := x+side*(r-1)
		var mid := mini(end,x)+1
		bar(mid,y,r-2,height-3,RED[2])
		bar(mid,y+4,r-3,height-8,RED[4])
		if open:
			bar(x-r+4,y,r*2-7,height,EDGE)
			bar(x-r+5,y+height-5,r*2-9,5,RED[1])
			bar(end,y,1,height,BRASS)
		else:
			for row in range(y+4,base-4,5):
				for col in range(mid,mid+r-3,4):
					dot(col,row,BRASS)
			oval(x+side*3,base-11,2,2,LACQUER)
			oval(x+side*3,base-12,1,1,LIGHT)
	if not open: bar(x,y,1,height,RED[0])
	bar(x-r-1,base-1,r*2+3,1,OCHRE[4])


func _lantern(x: int, y: int, gold := false) -> void:
	line(x,y-4,x,y+12,RED[1])
	bar(x-1,y+6,2,5,RED[4])
	bar(x-1,y+7,2,1,LIGHT)
	bar(x-3,y-5,7,11,RED[0])
	oval(x,y,5,4,RED[0])
	dome(x,y,4,4,OCHRE if gold else RED,.18)
	bar(x-2,y-3,2,6,LIGHT if gold else Color("ff9650"))
	bar(x-3,y-5,6,1,BRASS)
	bar(x-2,y+5,5,1,BRASS)


func _plinth(x: int, base: int, r: int, height: int, stair: int) -> void:
	var y := base-height
	bar(x-r,y,r*2+1,height,ROCK[1])
	for dx in range(-r+1,r-1,9):
		bar(x+dx,y+2,mini(8,r-dx),height-4,ROCK[roll(2,3)])
	bar(x-r-1,y-1,r*2+3,3,ROCK[4])
	bar(x-r-1,y-1,r*2+3,1,ROCK[6])
	bar(x-r,base-2,r*2+1,1,ROCK[3])
	for j in range(0,height,2):
		var a := stair+j/3
		bar(x-a-2,y+j,2*a+5,2,ROCK[2])
		bar(x-a,y+j,2*a+1,1,ROCK[5 if j%4 else 6])
		for side: int in [-1,1]: bar(x+side*(a+1)-1,y+j,2,2,ROCK[4])


func _rail(x: int, y: int, width: int) -> void:
	bar(x,y-6,width,5,ROCK[2])
	bar(x,y-6,width,2,ROCK[5])
	bar(x,y-3,width,1,ROCK[4])
	var count := maxi(1,width/8)
	for i in count+1:
		var px := x+roundi(float(i)*width/count)
		bar(px-1,y-9,4,10,ROCK[2])
		bar(px-1,y-8,2,8,ROCK[5])
		bar(px-2,y-9,5,2,ROCK[4])
		bar(px-1,y-11,3,3,ROCK[6])


func _front(r: int, top: int, base: int, door: int, open := false) -> void:
	bar(X-r,top,2*r+1,base-top,RED[1])
	bar(X-r,top+8,2*r+1,base-top-8,RED[3])
	bar(X-r,base-5,2*r+1,4,RED[2])
	for side: int in [-1,1]:
		var width := r-door-9
		var x := X-r+4 if side<0 else X+door+5
		_lattice(x,top+13,width,base-top-22)
		_post(X+side*(r-2),top+7,base)
		_post(X+side*(door+3),top+7,base,4)
	_door(X,base,door,base-top-9,open)
	_brackets(X,top,r+4)


func _pot(x: int, y: int, flower := false) -> void:
	oval(x,y-1,5,2,ROCK[0])
	bar(x-4,y-8,9,7,JADE[2])
	bar(x-3,y-7,4,5,JADE[5])
	bar(x-5,y-9,11,2,JADE[1])
	bar(x-5,y-9,9,1,JADE[6])
	for j in 7:
		var px := x+roll(-6,6)
		var py := y-roll(10,18)
		line(x,y-8,px,py,JADE[2],2)
		oval(px,py,3,2,Color("426639"))
		bar(px-2,py-2,4,2,Color("94b947"))
		if flower and j%2==0:
			oval(px,py-2,2,2,Color("e26166"))
			bar(px-1,py-3,2,1,Color("ffdeb2"))
