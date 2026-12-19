extends "res://tools/pixel/brush.gd"
## 临水的演武台。山、塔、石栏和地砖只画一次，水波与落叶由台上的时钟推进。
const NAVY := Color("193441")
const BRONZE := Color("a66040")
const GOLD := Color("eeb36d")
const JADE := Color("3d7773")
const PAPER := Color("ffe4a2")
static var _painting: Texture2D


func _init() -> void:
	super(640,214,812)


func background() -> Texture2D:
	if _painting: return _painting
	_sky()
	_land()
	_terrace()
	_frame()
	_painting = ImageTexture.create_from_image(image)
	return _painting


func _sky() -> void:
	for y in 96:
		var t := floorf(y / 3.) * 3. / 96.
		var sky := Color("5591a4").lerp(Color("f6e0b8"),smoothstep(.03,.94,t))
		for x in 640:
			var light := smoothstep(.07,.96,1.-absf(x-320.)/236.) * .5
			dot(x,y,sky.lerp(Color("ffd6a0"),snappedf(light,.055)))
	oval(320,55,32,32,Color("f9db9b"))
	oval(320,55,27,27,Color("ffe5a5"))
	oval(320,55,23,23,Color("fff5c9"))
	for i in 53:
		var x := roll(45,575)
		var y := roll(8,77)
		var cloud := Color("fee4b8") if y>42 else Color("dfddc6")
		for k in roll(1,4):
			bar(x+roll(-15,17),y-k*2,roll(6,43),1+int(k==1),cloud)


func _land() -> void:
	for k in 3:
		var c: Color = [Color("99beb0"),Color("6c9f9c"),Color("41737b")][k]
		var line_y := 0.
		for x in w:
			var distance := minf(1.,absf(x-320.)/220.)
			line_y = lerpf(line_y,float(roll(-4,4)),.27)
			var rise := 90.-distance*(56.-16.*k)
			var top := roundi(rise + (sin(x*.047+k*1.9)*10.+sin(x*.084+k)*6.)*distance + line_y + k*5.)
			for y in range(top,105):
				var tint := minf(.58,floorf((y-top)/7.)*.085)
				dot(x,y,c.lerp(Color("cdd4b5"),tint))
			if x%4==1:
				bar(x,top+3,2,roll(4,15),c.lerp(Color("d9deb8"),.12))
		if k==0:
			for i in 18:
				bar(roll(0,550),roll(62,85),roll(27,80),roll(1,2),Color("c6d7be"))
	_pagoda(149,76,4)
	_pagoda(498,78,3)
	for x in range(1,640,3):
		var v := 90 - roundi(minf(1.,absf(x-320.)/175.)*16.)
		var base := v+roll(0,6)
		if abs(x-320)<75:
			continue
		var dark := Color("2d5b64")
		var tip := roll(3,10)
		poly([x-4,base+3,x,base-tip,x+3,base+3],dark)
		oval(x,base+4,4,5,dark)
		dot(x-1,base-tip,Color("7d9d78"))
	for y in range(92,122):
		bar(0,y,w,1,Color("a7cfc0").lerp(Color("428589"),(y-92.)/30.))
		var span := roll(10,44)
		bar(320-span,y,span*2,1,Color("f6dba0") if y%3!=1 else Color("fbf0be"))
	for i in 160:
		bar(roll(0,638),roll(93,117),roll(3,23),1,Color("c2d6ba") if i%3 else JADE)
	for x in [272,281,370,390]:
		var y := roll(40,64)
		path([x-3,y-2,x,y,x+3,y-1],Color("5b7775"))


func _pagoda(x: int, foot: int, levels: int) -> void:
	for i in levels:
		var roof := foot - 9 - 9 * i
		var span := 19 - 2 * i
		bar(x-span/2,roof,span,10,Color("4b6968"))
		for j in range(x-span/2+2,x+span/2,4):
			bar(j,roof+3,1,5,Color("dec894"))
		poly([x-span,roof-3,x-span+4,roof-2,x-6,roof-4,x,roof-8,x+7,roof-4,x+span-4,roof-2,
			x+span,roof-3,x+span-1,roof+1,x,roof+3,x-span+1,roof+1],Color("305765"))
		line(x-span+3,roof-2,x-3,roof-5,Color("e0c18a"))
	var peak := foot - levels*9-8
	bar(x,peak-7,1,10,Color("385463"))
	dot(x,peak-7,PAPER)


func _terrace() -> void:
	for x in range(6,651,34):
		var y := 108
		bar(x,y,34,5,NAVY)
		bar(x,y,34,2,Color("769294"))
		bar(x,y+5,34,5,Color("466669"))
		for i in 5: bar(x+4+6*i,y+5,4,4,Color("93b3a9"))
		bar(x-4,y-7,10,20,NAVY)
		bar(x-3,y-7,6,18,Color("637e82"))
		bar(x-2,y-6,2,17,Color("acbea5"))
		bar(x-5,y-7,12,3,Color("334c56"))
		bar(x-4,y-8,10,2,Color("ddd0a4"))
		oval(x,y-10,3,2,Color("516668"))
		oval(x-1,y-11,1,1,GOLD)
	for y in range(120,h):
		var fade := snappedf((y-120.)/94.,.08)
		var c := Color("b6b292").lerp(Color("657579"),fade)
		bar(0,y,w,1,c)
		var depth := 1.+(y-120.)*.008
		for n in range(-9,10):
			var x := roundi(320.+n*39.*depth)
			bar(x,y,1,1,c.darkened(.19))
			dot(x+1,y,c.lightened(.18))
	for y in [120,129,141,157,178,204]:
		bar(0,y,w,1,Color("616d67"))
		bar(0,y+1,w,1,Color("c2b99b"))
	for i in 275:
		var x := roll(1,637)
		var y := roll(123,211)
		bar(x,y,roll(1,4),1,image.get_pixel(x,y).darkened(.07))
	# 场心铜嵌鲸尾，椭圆刻度沿舞台的纵深收缩。
	for ring in [[105,38,"576761"],[102,37,"bdb18b"],[99,35,"447475"],[95,33,"b9ad88"],
			[88,30,"778a7d"],[85,29,"a6a78d"]]:
		oval(320,162,ring[0],ring[1],Color(ring[2]))
	for s in [-1,1]:
		var points := [320,165,320+s*8,156,320+s*29,150,320+s*59,149,
			320+s*33,154,320+s*20,163,320+s*3,172]
		poly(points,Color("557c70"))
		path([320+s*5,169,320+s*14,159,320+s*29,154,320+s*48,151],Color("ddc285"),2)
	bar(317,165,6,11,Color("53796c"))
	for n in 24:
		var a := TAU*n/24.
		oval(320+roundi(92*cos(a)),162+roundi(32*sin(a)),2,1,Color("ddc998"))
	bar(0,h-6,w,6,NAVY)
	bar(0,h-5,w,2,GOLD)


func _frame() -> void:
	for s in [-1,1]:
		var x: int = 20 if s==1 else w-21
		var timber := Color("632d30")
		bar(x-10,0,21,143,Color("321e29"))
		bar(x-8,0,16,137,timber)
		bar(x-6,0,7,137,Color("aa4940"))
		bar(x-6,0,1,137,Color("dc7150"))
		for y in [23,104,124,135]:
			bar(x-10,y,21,5,NAVY)
			bar(x-10,y+1,21,2,BRONZE)
			bar(x-4,y+1,8,1,GOLD)
		bar(x-16,141,33,25,NAVY)
		bar(x-13,143,27,18,Color("425664"))
		bar(x-14,143,29,3,Color("9a9990"))
		path([x,68,x+45*s,14,x+108*s,0],NAVY,8)
		path([x,64,x+45*s,12,x+107*s,0],BRONZE,2)
		for n in 48:
			var dx := roll(2,99)
			var y := roll(-17,46)-dx/4
			oval(x+dx*s,y,roll(5,18),roll(4,10),Color("244657") if n%2 else Color("356260"))
			oval(x+dx*s-2,y-3,5,3,Color("708553"))
		_lantern(x+35*s,63)
		_lantern(x+79*s,25)
		for i in 65:
			var a := roll(2,56)
			var y := h-1-roll(2,38)+a/2
			oval(x-15*s+a*s,y,roll(3,9),roll(2,5),Color("23474b"))
			oval(x-15*s+a*s,y-3,4,2,Color("4e7764") if i%3 else Color("789056"))
	for i in 38:
		var x := roll(0,w)
		var y := roll(129,205)
		if absi(320-x)<125: continue
		bar(x,y,3,1,Color("af613f"))
		bar(x+1,y-1,3,1,GOLD)


func _lantern(x: int, y: int) -> void:
	bar(x,0,1,y,NAVY)
	bar(x-1,y+11,3,11,BRONZE)
	bar(x,y+12,1,12,GOLD)
	oval(x,y,9,13,Color("582337"))
	oval(x,y,8,12,Color("cc4336"))
	oval(x,y,5,11,Color("f47342"))
	oval(x,y,3,9,Color("ffd463"))
	bar(x-5,y-12,11,3,BRONZE)
	bar(x-5,y+10,11,3,BRONZE)
	bar(x-4,y+10,9,1,GOLD)
