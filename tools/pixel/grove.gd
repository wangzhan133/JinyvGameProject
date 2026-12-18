extends "res://tools/pixel/canopy.gd"
## 植物只生成一次。游戏按叶簇批绘，菜单图标使用相同配方的静止合成。
const ROCK := [Color("30303a"),Color("444854"),Color("616569"),Color("808476"),Color("a4a489"),Color("c9c6a1")]
const VARIANTS := {
	"pine":4, "fir":3, "cypress":2, "oak":5, "birch":4, "jungle":4, "palm":3, "cactus":4,
	"shrub":5, "fern":4, "dry":3, "rock":4, "reeds":3, "lotus":3, "log":2,
	"shells":2, "star":1, "flowers":5, "mushroom":3, "lamp":1,
	"post":1, "fence":1, "flag":2, "boulder":3, "rush":4, "peach":4, "saffron":3, "bluebell":3, "azalea":3
}


func grow(kind: String, split := false) -> Image:
	match kind:
		"pine","fir","cypress": _conifer(kind)
		"oak","birch","jungle","peach": _deciduous(kind)
		"saffron","bluebell","azalea": _garden_blossom(kind)
		"palm": _palm()
		"cactus": _cactus()
		"shrub":
			_ramp = PINE if roll(0,1) else LEAF
			oval(X,Y-4,15,4,_ramp[0])
			for i in 4:
				_tuft(X+roll(-10,10),Y-roll(7,11)-i*3,roll(10,13),roll(7,12),i/2-1)
		"fern": _grass(kind,JADE)
		"dry": _grass(kind,STRAW)
		"rock", "boulder": _stones(kind == "boulder")
		"log": _log()
		"reeds","rush","flowers": _grass(kind,LEAF)
		"lotus": _lotus()
		"shells","star": _shells(kind == "star")
		"mushroom":
			for i in 4:
				var x := X+roll(-11,11)
				var y := Y-roll(4,12)
				bar(x-1,y,3,Y-y,Color("d6bc90"))
				dome(x,y,5,4,[Color("6d2836"),Color("b24435"),Color("e75c42"),Color("f59254")])
				bar(x-2,y-2,2,2,Color("fff2cd"))
		"lamp": _lamp()
		"fence", "post", "flag": _wood(kind)
	if not parts.is_empty():
		if not split:
			for part in parts:
				image.blend_rect(part.image,Rect2i(Vector2i.ZERO,part.image.get_size()),part.at)
		return image
	return finish(Color("1e2d27") if kind in ["fern","rush","flowers","reeds","lotus","dry"] else Color("171923"))


func _garden_blossom(kind: String) -> void:
	var colors: Array = {"saffron":[Color("d96929"),Color("ffb838"),Color("fff48c")],
		"bluebell":[Color("453a87"),Color("9991f9"),Color("d7e4ff")],
		"azalea":[Color("af3351"),Color("ff718a"),Color("ffd6c4")]}[kind]
	for j in 24:
		var x := X+roll(-17,17)
		var y := Y+roll(-5,2)
		var tip := Vector2i(x+roll(-5,5),y-roll(6,17))
		line(x,y,tip.x,tip.y,LEAF[roll(2,5)],2)
		line(x,y-1,x+roll(-7,7),y-7,JADE[roll(3,6)],2)
		if j%2==0:
			var t := tip.y
			var u := tip.x
			bar(u-3,t,7,3,colors[0])
			bar(u-3,t-1,7,2,colors[1])
			bar(u-1,t-3,3,6,colors[1])
			bar(u-2,t-2,2,1,colors[2])
			bar(u-1,t,2,1,Color("fff3a3"))


func _grass(kind: String, ramp: Array) -> void:
	var petals: Color = [Color("ffbe5e"),Color("fff0cb"),Color("f48268"),Color("93aff4")][roll(0,3)]
	var ht: int = {"reeds":29,"flowers":16,"rush":11,"fern":21,"dry":14}[kind]
	var span := 15 if ht>15 else 10
	for j in 15:
		var x := X+roll(-span,span)
		var tip := x+roll(1,9)*signi(x-X)
		var y := Y-roll(ht/2,ht)
		var c := clampi(roll(1,4)+int(tip<X),1,6)
		line(x,Y-1,tip,y,ramp[c],2)
		line(x-1,Y-4,tip,y,ramp[c+1])
		if kind=="reeds" and j%3==0:
			line(tip,y,tip+1,y-6,Color("a66035"),3)
			line(tip,y-1,tip,y-6,Color("f6b653"))
		if kind=="flowers" and j%2==0:
			bar(tip-2,y,5,2,petals)
			bar(tip-1,y-1,2,4,petals)
			bar(tip-1,y,2,1,Color("ffd777"))
		if kind=="fern":
			for n in range(2,Y-y-2,4):
				var off := roundi(lerpf(tip,x,float(n)/(Y-y)))
				line(off-4,y+n-2,off,y+n,ramp[c],2)
				line(off,y+n,off+4,y+n-2,ramp[c+1],2)


func _stone(x: int,y: int,r: int) -> void:
	var v := int(r*0.7)
	var peak := x-roll(0, r/2)
	poly([x-r,y, x-r+1,y-v+1, peak,y-v-2, x+r-2,y-v, x+r,y-1, x+r-3,y+1],ROCK[1])
	poly([x-r,y-1, x-r+1,y-v+1, peak,y-v-1, x+1,y-1],ROCK[3])
	poly([x-r+1,y-v+1, peak,y-v-2, x+r-2,y-v, x+1,y-v+3],ROCK[4])
	line(x-r+2,y-v+1,peak,y-v-1,ROCK[5])
	line(x+2,y-v+3,x+1,y-1,ROCK[2])
	for i in r/2:
		dot(x+roll(-r/2,r/2),y+roll(-v,0),ROCK[roll(1,4)])


func _stones(big: bool) -> void:
	var r := roll(13,19) if big else roll(7,12)
	_stone(X-3,Y-4,r)
	_stone(X+r-2,Y-3,roundi(r*.58))
	_stone(X-r,Y-2,maxi(3,r/3))
	if big:
		oval(X-r+5,Y-r+3,5,3,PINE[2])


func _log() -> void:
	path([X-12,Y-4,X+10,Y-8],BARK[0],9)
	line(X-12,Y-6,X+9,Y-10,BARK[3],4)
	line(X-9,Y-5,X+12,Y-9,BARK[2])
	line(X+2,Y-7,X+5,Y-14,BARK[1],3)
	oval(X-11,Y-5,3,4,BARK[4])
	oval(X-11,Y-5,2,2,BARK[2])
	oval(X+10,Y-11,4,2,PINE[2])


func _lotus() -> void:
	for i in 4:
		var x := X+roll(-7,8)
		var y := Y-3-roll(0,5)
		oval(x,y,6,2,Color("46734f"))
		line(x-4,y-1,x+2,y-2,Color("95ae62"))
	for i in 3:
		oval(X+i*3-3,Y-10+absi(i-1),2,3,Color("f0a5a6"))
		line(X+i*3-3,Y-12,X,Y-9,Color("ffe4cc"))
	bar(X-1,Y-9,3,2,Color("f6cc68"))


func _shells(star: bool) -> void:
	if star:
		for a in 5:
			var d := Vector2.from_angle(a*TAU/5-PI*.5)
			line(X,Y-5,X+roundi(d.x*6),Y-5+roundi(d.y*4),Color("de8058"),2)
			dot(X+roundi(d.x*3),Y-5+roundi(d.y*2),Color("ffe998"))
	else:
		for x in [X-5,X+3]:
			dome(x,Y-3,4,2,[Color("bc806c"),Color("efc093"),Color("fff2cd")])
			dot(x+1,Y-4,Color("be9272"))


func _lamp() -> void:
	bar(X-2,Y-32,5,32,BARK[1])
	bar(X-1,Y-32,1,30,BARK[4])
	bar(X-4,Y-3,9,4,ROCK[1])
	bar(X-3,Y-4,7,2,ROCK[4])
	bar(X-5,Y-40,11,12,BARK[0])
	bar(X-4,Y-39,9,9,Color("f99643"))
	bar(X-3,Y-38,7,6,Color("ffdb74"))
	bar(X-2,Y-38,4,5,Color("fff5bc"))
	line(X-3,Y-38,X-3,Y-30,BARK[3])
	line(X+3,Y-38,X+3,Y-30,BARK[2])
	poly([X-8,Y-40,X,Y-46,X+8,Y-40,X+5,Y-39,X-5,Y-39],Color("243640"))
	line(X-7,Y-41,X,Y-46,Color("568184"))
	bar(X-1,Y-48,3,3,Color("e6b654"))
	bar(X-4,Y-27,9,1,Color("c38848"))


func _wood(kind: String) -> void:
	if kind == "fence":
		for y in [Y-11,Y-5]:
			bar(X-12,y,24,3,BARK[2])
			bar(X-12,y,24,1,BARK[4])
	for x in ([-8,8] if kind == "fence" else [0]):
		var n := 44 if kind=="flag" else 14
		bar(X+x-2,Y-n,5,n,BARK[0])
		bar(X+x-1,Y-n,2,n,BARK[3])
		bar(X+x-2,Y-n,5,2,Color("d4a755"))
		dot(X+x,Y-6,Color("e4b55d"))
	if kind == "flag":
		bar(X-2,Y-39,20,2,BARK[4])
		var banner := Color("bc4d39") if roll(0,1) else Color("287674")
		poly([X+4,Y-38,X+16,Y-38,X+16,Y-16,X+10,Y-12,X+4,Y-16],banner)
		path([X+5,Y-19,X+10,Y-15,X+15,Y-19],Color("ecba61"))
		path([X+6,Y-29,X+10,Y-33,X+14,Y-29,X+10,Y-25,X+6,Y-29],Color("ffe79a"))
