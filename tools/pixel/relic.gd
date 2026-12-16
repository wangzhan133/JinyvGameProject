extends "res://tools/pixel/brush.gd"
## 鲸域器物。潮石、铜边、织物与英雄的发饰及护腕共用色阶。
const JADE := [Color("1a314a"),Color("235769"),Color("30858e"),Color("55bdb5"),Color("a1efd4")]
const BRASS := [Color("613334"),Color("8e4936"),Color("bb713f"),Color("e9a852"),Color("ffe897")]
const PEARL := [Color("4e386f"),Color("73509c"),Color("a077c8"),Color("dfa9e1"),Color("ffe5f3")]
const INDIGO := [Color("131f38"),Color("233961"),Color("385580"),Color("557cac"),Color("80b7cf")]
const IVORY := Color("fff6d4")
const SEA := Color("91ebdf")


func _init(width := 26, height := 26) -> void:
	super(width,height)


func icon(id: String) -> Image:
	match id:
		"wood_armor","reef_mail":
			var colors := BRASS if id == "wood_armor" else JADE
			poly([3,8,7,4,10,4,13,8,16,4,19,4,23,8,21,12,19,11,20,21,13,23,6,21,7,11,4,12],colors[0])
			for k in 3:
				var y := 15-k*4
				poly([6,y,13,y+2,19,y,19,y+4,13,y+6,7,y+4],colors[2])
				path([7,y,13,y+2,19,y],colors[4])
				line(10,y+2,10,y+4,colors[3])
				line(16,y+1,16,y+3,colors[1])
			for s in [-1,1]:
				dome(13+int(s)*8,8,4,3,colors)
			path([8,5,13,10,18,5],BRASS[4],2)
			bar(12,9,3,4,BRASS[3])
			dot(13,10,IVORY)
		"reef_boots":
			for i in 2:
				var x := 5+i*8
				var y := 4+i*3
				bar(x,y,7,12,JADE[1])
				bar(x-1,y,9,3,JADE[3])
				path([x,y+2,x+3,y+4,x+7,y+2],BRASS[4])
				bar(x,y+9,10,5,JADE[2])
				bar(x-1,y+13,12,2,BRASS[2])
				bar(x+2,y+5,2,7,JADE[3])
		"reef_helm":
			dome(13,12,8,8,JADE)
			bar(7,14,13,8,INDIGO[0])
			for k in [1,-1]:
				var d := int(k)
				poly([13+d*6,11,13+d*11,6,13+d*9,16,13+d*5,21],JADE[3])
				line(13+d*9,10,13+d*7,16,JADE[4])
			path([5,12,13,15,21,12],BRASS[4],2)
			bar(12,8,3,9,BRASS[3])
			oval(13,11,1,2,SEA)
		"coin","compass","ball","jelly","guard","tide":
			var c := BRASS if id in ["coin","compass"] else PEARL if id=="jelly" else JADE
			dome(13,13,10,10,c)
			if id=="coin":
				oval(13,13,7,7,BRASS[1])
				dome(13,13,6,6,BRASS)
				bar(10,10,6,6,BRASS[4])
				bar(11,11,4,4,BRASS[0])
			elif id=="ball":
				poly([4,14,22,14,20,19,16,22,10,22,6,19],IVORY)
				bar(3,12,21,3,INK)
				oval(13,13,4,4,INK)
				dome(13,13,2,2,BRASS)
			elif id=="compass":
				oval(13,13,7,7,JADE[0])
				poly([8,19,13,11,18,7,15,14],IVORY)
				poly([8,19,13,11,15,14],Color("e26142"))
				dot(13,13,BRASS[3])
			elif id=="guard":
				poly([6,8,13,6,20,8,18,16,13,20,8,16],BRASS[4])
				poly([8,10,13,8,18,10,16,15,13,17,10,15],JADE[1])
			else:
				path([7,10,9,7,13,6],IVORY,2)
				path([9,16,13,18,18,14,20,11],c[4])
				dot(8,14,IVORY)
		"sandcrab","power":
			poly([3,20,5,9,11,3,11,11,17,4,22,9,20,16,13,22],BRASS[1])
			poly([5,18,8,9,13,13,20,8,17,17,11,20],Color("df663c"))
			poly([7,19,11,13,13,16,16,12,15,18,12,21],BRASS[4])
		"fruit":
			dome(13,15,8,7,[Color("782f40"),Color("b84346"),Color("e46446"),Color("fe9553"),Color("ffd275")])
			line(13,10,15,4,BRASS[1],2)
			dome(10,6,4,2,JADE)
			bar(8,12,3,2,IVORY)
		"bag","skills":
			bar(4,8,18,14,BRASS[1])
			bar(5,9,16,11,BRASS[2])
			bar(4,7,18,6,BRASS[3])
			bar(4,7,18,1,BRASS[4])
			if id=="bag":
				path([9,8,9,4,17,4,17,8],BRASS[1],3)
				bar(11,12,5,5,BRASS[4])
				bar(12,13,3,3,JADE[1])
			else:
				for i in [5,14]:
					bar(i,5,8,14,IVORY)
					for j in 4:
						bar(i+1,8+j*2,5,1,BRASS[2])
				bar(12,5,2,17,Color("c74f46"))
		"fin":
			poly([12,22,12,16,6,13,2,6,8,7,13,11,18,7,23,5,21,12,15,16,15,22],JADE[2])
			path([3,7,9,10,13,14,18,10,22,7],JADE[4])
			bar(11,19,5,2,BRASS[4])
		"bell":
			oval(13,6,2,3,BRASS[2])
			dome(13,14,7,7,BRASS)
			bar(5,17,17,2,BRASS[4])
			oval(13,21,2,1,BRASS[2])
			dot(10,11,IVORY)
	return finish()


func projectile(kind: String) -> Image:
	var ramp := [Color("414927"),Color("658336"),Color("8aba41"),Color("cff06e"),IVORY]
	if kind == "water_bolt" or kind == "glow_bubble":
		ramp = [Color("134d83"),Color("268eb8"),Color("5bcae6"),Color("89eeeb"),Color("d8fbff")]
	dome(7,7,5,5,ramp)
	dome(7,7,2,2,BRASS if kind=="glow_bubble" else ramp,.22)
	bar(4,4,3,1,IVORY)
	dot(4,5,IVORY)
	return finish()


func crystal() -> Image:
	# 潮核悬在圆环上方，正反两层切面绕着内部的微光。
	poly([14,2,25,16,14,31,3,16],BRASS[4])
	poly([14,4,23,16,14,29,5,16],INDIGO[2])
	poly([14,4,23,16,14,19,5,16],JADE[3])
	poly([14,4,14,19,5,16],JADE[4])
	path([6,14,14,4,10,14,14,18],IVORY)
	path([6,16,14,20,22,16],JADE[2])
	path([15,23,19,19,15,26],JADE[3])
	bar(13,12,3,5,IVORY)
	bar(12,14,5,1,IVORY)
	return finish()


## 田格在固定视口上正好 8×8 格。院栏横向铺接时共用一道立柱。
func fence() -> Image:
	for y in [4,8]:
		bar(0,y,8,3,Color("542331"))
		bar(0,y,8,2,Color("bb4630"))
		bar(0,y,8,1,Color("e88342"))
	bar(1,2,3,10,Color("542331"))
	bar(1,3,2,8,Color("992e2c"))
	bar(1,3,1,8,Color("d85a36"))
	bar(0,10,5,2,Color("5d5556"))
	bar(0,10,4,1,Color("d5c395"))
	bar(0,1,5,2,JADE[0])
	bar(1,0,3,2,BRASS[3])
	bar(1,0,2,1,BRASS[4])
	return image


func plot(id: String) -> Image:
	bar(0,6,8,8,Color("513236"))
	bar(0,6,7,7,Color("975032"))
	for y in range(6,13,2):
		bar(1,y,6,1,Color("bc7841"))
		bar(1+(y/2)%2,y,2,1,Color("dd9657"))
	if id!="farm":
		for k in [0,1]:
			var x: int = 2+k*3
			var y: int = 9+k*2
			bar(x,y-6,1,7,Color("29412c"))
			for side: int in [-1,1]:
				line(x,y-2,x+side*2,y-4,Color("264c2c"),2)
				line(x,y-3,x+side*2,y-5,Color("aac740"))
			if id=="ripe":
				oval(x,y-6,2,2,Color("843334"))
				oval(x,y-6,1,1,Color("fd7635"))
				bar(x-1,y-7,2,1,Color("ffdf7b"))
	return image


func whale(frame: int) -> Image:
	var dy: int = [0,-3,0,4][frame]
	# 弯尾、双鳍、腹部鲸须纹和浮空冠环。
	path([80,44,103,49+dy,119,38+dy,124,24+dy],INDIGO[1],15)
	path([86,41,103,46+dy,116,36+dy,123,23+dy],INDIGO[3],8)
	poly([123,31+dy,105,21+dy,102,10+dy,115,14+dy,124,22+dy,130,13+dy,141,8+dy,138,20+dy],INDIGO[2])
	path([104,14+dy,116,19+dy,123,27+dy,133,17+dy,139,15+dy],JADE[3],3)
	poly([57,31,82,12,81,24,88,32],JADE[2])
	dome(57,45,47,26,INDIGO)
	oval(37,49,32,21,INDIGO[2])
	poly([6,51,18,57,41,59,67,54,93,48,85,61,61,70,31,71,13,63],Color("a6cacb"))
	for i in range(7):
		var x := 14+i*7
		path([x,58,x+5,63,x+10,67],Color("6590a4"))
	path([6,51,19,56,39,58,65,53],INK,2)
	for i in 12:
		var x := 17+i*6
		var y := roundi(41+sin(i*.54)*6)
		oval(x,y,2 if i%3==0 else 1,1,SEA)
	oval(34,48,5,4,INK)
	bar(31,47,6,3,Color("feb64b"))
	bar(32,47,3,2,IVORY)
	path([26,44,32,42,39,44],BRASS[3],2)
	poly([57,50,76,48,94,72-dy,88,79-dy,72,72-dy],INDIGO[1])
	path([58,51,76,59,89,74-dy],JADE[3],3)
	line(67,55,79,61,SEA)
	for i in range(5):
		var x := 22+i*9
		var y := 28-absi(2-i)*-1
		poly([x-4,y,x,y-10+i%2*3,x+4,y],BRASS[3])
		line(x,y-7,x-2,y,BRASS[4])
	path([15,31,39,25,61,29],BRASS[4],2)
	oval(39,24,4,5,JADE[3])
	oval(38,22,2,2,IVORY)
	return finish()


func vista() -> Image:
	# 背包中旅人的港湾远景，天光、岸线、远帆、潮纹四层。
	for y in h:
		var c := Color("193447").lerp(Color("f7b974"),floorf(y/4.0)*4.0/74.0)
		if y>=73:
			c = Color("508883").lerp(Color("14283b"),floorf((y-73)/3.0)*3.0/(h-73))
		bar(0,y,w,1,c)
	oval(183,49,16,16,Color("ffe3a0"))
	for k in 3:
		var ridge := 0.0
		for x in w:
			ridge = ridge*.93 + rng.randf_range(-1.2,1.2)
			var y := 65+k*6 + roundi(6*sin(x*.04-k*3)+ridge+4*cos(x*.13+k))
			bar(x,y,1,77+k*2-y,[Color("926665"),Color("505065"),Color("223b4c")][k])
	for i in 140:
		var x := roll(0,w-1)
		var y := roll(80,h)
		bar(x,y,roll(2,16),1,Color("e1af73") if absi(x-180)<roll(5,26) else Color("487575"))
	for x in [63,212]:
		poly([x,85,x+12,65,x+12,85],Color("eed59e"))
		line(x+13,62,x+13,86,INK)
		line(x-4,86,x+19,86,INK,2)
	return image
