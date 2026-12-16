extends "res://tools/pixel/brush.gd"
## 安澜居的琉璃院，屋基九格宽、五格深。田格中心在台阶上方 18 原画像素。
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


func _init() -> void:
	super(161,124,86341)


func build() -> Image:
	_plinth(X,Y,31,6,9)
	_front(26,Y-43,Y-6,8)
	_roof(X,Y-43,33,18,14,OCHRE,true)
	for side: int in [-1,1]:
		var px := X+side*27
		_lantern(px,Y-27)
		_pot(px,Y-1,side<0)
		var left := X-23 if side<0 else X+11
		_rail(left,Y-5,11)
	bar(X-9,Y-41,19,9,BRASS)
	bar(X-8,Y-40,17,7,BEAM)
	for n in 3:
		var px := X-5+5*n
		bar(px-1,Y-38,3,3,LIGHT)
		bar(px,Y-39,1,5,BRASS)
	return finish(EDGE)


## 琉璃瓦。圆筒瓦的迎光、侧光和勾头随坡面变化，远端陇距变窄。
func _roof(cx: int, y: int, r: int, ridge: int, rise: int, tile: Array, crown := true) -> void:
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
		if crown:
			for j in range(1,4):
				var a := r-j*3
				var b := ridge_y+roundi((rise-lift)*pow(maxf(0.,float(a-ridge)/maxi(1,r-ridge)),.68))
				var px := cx+s*a
				bar(px-1,b-2,3,3,tile[1])
				bar(px-1,b-3,2,3,tile[5])
				dot(px+s,b-3,LIGHT)
	if ridge<5:
		_finial(cx,ridge_y,5)
		return
	bar(cx-ridge-1,ridge_y-3,ridge*2+3,5,tile[1])
	bar(cx-ridge,ridge_y-3,ridge*2+1,2,tile[5])
	bar(cx-ridge,ridge_y-3,ridge+2,1,tile[7])
	for dx in range(-ridge+2,ridge-1,4): bar(cx+dx,ridge_y-1,2,1,tile[4])
	for s: int in [-1,1]:
		var px := cx+ridge*s
		path([px-2*s,ridge_y-1,px+2*s,ridge_y-5,px+s,ridge_y-8,px-s,ridge_y-7],tile[1],3)
		path([px-3*s,ridge_y-2,px+s,ridge_y-6,px,ridge_y-8,px-2*s,ridge_y-7],tile[5],2)
		bar(px-2,ridge_y-4,4,2,tile[6])
		dot(px,ridge_y-6,tile[7])
	if crown: _finial(cx,ridge_y-3,3)


func _finial(x: int, y: int, r: int) -> void:
	bar(x-r,y-2,2*r+1,3,OCHRE[1])
	bar(x-r+1,y-2,2*r-1,1,LIGHT)
	dome(x,y-r-1,r-1,r-1,OCHRE)
	line(x,y-r*2,x,y-r*2-3,BRASS)
	dot(x,y-r*2-4,LIGHT)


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
