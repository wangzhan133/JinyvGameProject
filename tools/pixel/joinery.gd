extends "res://tools/pixel/tiled_roof.gd"
## 开间用同一套木作拼装，所有位置相对当前立面。转到背面时看见后窗和山墙。
const DARKEST := Color("201924")
const FROST := Color("85c0aa")
const FIRE := Color("ff7a32")
const CLAY := Color("ad5a3c")
const LEAF := Color("548349")
const LAMP_RED := Color("e04426")

var lamps: Array[Vector3] = []


func dais(rx: float, ry: float, height: float, marble := false) -> void:
	var light := MARBLE if marble else STONE
	var stone := STONE if marble else BASE
	box(0,0,0,rx*2.,ry*2.,2.,INK)
	box(0,0,2.,rx*2.-2.,ry*2.-2.,height-4.,stone,BRICK)
	if height>13.:
		box(0,0,2.,rx*2.+1.,ry*2.+1.,3.,light)
		box(0,0,height-6.,rx*2.+1.,ry*2.+1.,2.,light.darkened(.1))
	box(0,0,height-3.,rx*2.+2.,ry*2.+2.,3.,light)
	box(0,0,height-.8,rx*2.+.5,ry*2.+.5,1.,light.lightened(.12))


func stair(y: float, h: float, half: float, count: int, imperial := false) -> void:
	var step := h/count
	var run := 17./count
	for j in count:
		var at := y+run*(j+.5)
		var z := h-j*step
		box(0,at,0.,half*2.+1.,run+.1,z,STONE if imperial else BASE)
		box(0,at+.35,z-1.3,half*2.+1.7,run+.6,1.5,MARBLE if imperial else STONE)
	if imperial:
		quad(Vector3(-8,y+18.,1.),Vector3(8,y+18.,1.),Vector3(8,y,h+1.),
			Vector3(-8,y,h+1.),Color("c1ad85"),TRIM,Vector4(0,0,16,6),Vector3(0,.55,.84))
	for s: int in [-1,1]:
		rail(Vector3(half*s,y,h+3),Vector3(half*s,y+17.,2.5),5.,MARBLE if imperial else STONE)
		box(half*s,y+16,0,5.,5.,5.,STONE)


func balustrade(left: float, right: float, y: float, z: float, pale := true) -> void:
	var width := right-left
	var tone := MARBLE if pale else VERMILION
	var back := STONE if pale else DARK
	var count := maxi(1,roundi(width/17.))
	for layer in [1.,10.]:
		box((left+right)*.5,y,z+layer,width,2.6,2.5,back)
		box((left+right)*.5,y,z+layer+1.7,width,3.,1.4,tone)
	for j in range(count+1):
		var x := lerpf(left,right,float(j)/count)
		box(x,y,z,4.,4.,15.,tone)
		box(x,y,z+13.,5.,5.,1.5,back)
		post(x,y,z+14.,4.,2.7,tone if pale else GILT,.8,6)
		if j<count:
			box(x+width/(count*2.),y,z+2.,2.4,2.4,10.,tone)


func column(x: float,y: float,z: float, height: float, r: float, paint: Color, rich := false) -> void:
	box(x,y,z,2.5*r,2.5*r,3.,BASE)
	post(x,y,z+3.,4.,1.32*r,STONE,1.07*r)
	post(x,y,z+6.,height-7.,r,paint,r*.91)
	for k in [8.,height-12.]:
		post(x,y,z+k,2.,r*1.07,DARK)
		post(x,y,z+k+1.3,1.1,r*1.08,GILT if rich else BRONZE)
	box(x,y,z+height-5.,r*2.45,r*2.5,5.,BEAM)


func bracket(x: float, y: float, top: float, rich: bool) -> void:
	var back := TEAL if rich else DARK
	var rim := JADE if rich else TIMBER
	# 栌斗、华栱与两层横栱朝不同方向伸出。柱顶留出连续的额枋。
	box(x,y,top-16.,8.,8.,5.,back)
	box(x,y+2.,top-13.,15.,6.,3.,rim)
	box(x,y+4.,top-11.,5.,15.,5.,back)
	for i: int in [-1,1]:
		box(x+6*i,y+3.,top-10.,5.,7.,4.,rim)
		box(x+6*i,y+6.,top-7.,6.,12.,3.,back)
	box(x,y+10.,top-6.,21.,5.,3.,rim)
	box(x,y+11.,top-4.,23.,5.,3.,back)
	box(x,y+12.,top-10.,4.,2.,4.,GILT if rich else BRONZE)
	if rich:
		box(x,y+13.,top-5.,15.,1.,1.2,FROST)


func cornice(r: float, y: float, top: float, bays: int, rich := false) -> void:
	box(0,y-1.,top-16.,r*2.+7.,8.,10.,RED if rich else BEAM)
	box(0,y+2.,top-13.,r*2.+8.,5.,7.,TEAL if rich else DARK)
	panel(0,y+4.6,top-13.,r*2.+6.,6.,JADE if rich else TIMBER,TRIM)
	box(0,y+3.,top-17.,r*2.+7.,4.,1.8,BRONZE if rich else RED)
	box(0,y+3.,top-6.,r*2.+12.,12.,6.5,DARK)
	for j in range(bays+1):
		var x := lerpf(-r,r,float(j)/bays)
		bracket(x,y,top,rich)
		if j<bays and rich:
			var mid := x+r/bays
			box(mid,y+7.,top-9.,8.,7.,4.,JADE)
			box(mid,y+10.,top-6.,14.,6.,3.,MALACHITE)


func lattice(x: float, y: float, z: float, width: float, height: float, paint: Color, pattern := LATTICE) -> void:
	box(x,y,z,width+5.,3.6,height+5.,DARK)
	box(x,y+1.5,z+1.5,width+2.,2.,height+2.,paint)
	panel(x,y+2.65,z+2.5,width,height,CREAM,pattern)
	box(x,y+2.2,z-.5,width+7.,5.,2.,paint)
	box(x,y+2.,z+height+4.,width+6.,4.,2.5,DARK)
	if width>=29.:
		box(x,y+3.,z+2.,2.,1.6,height+2.,paint)


func moon_window(y: float,z: float,r: float,paint := TIMBER) -> void:
	var c := Vector3(0,y,z)
	ring(c,r,0.,DARK,28)
	ring(c+Vector3.UP*.5,r-1.,r-3.,paint,28)
	ring(c+Vector3.UP,r-3.,0.,Color("efd49d"),28)
	for i in range(-2,3):
		var x := float(i)*(r-4.)*.35
		var h := sqrt((r-3.)*(r-3.)-x*x)
		box(x,y+1.2,z-h,1.8,1.5,h*2.,paint)
		box(0,y+1.2,z+x-.8,2.*h,1.5,1.65,paint)
	box(0,y,z-r-1.5,2*r+4.,5.,2.5,BASE)


func gate_doors(x: float,y: float,z: float,r: float,h: float,paint: Color, studs := false) -> void:
	box(x,y,z,2.*r+8.,5.,h+4.,DARK)
	for s: int in [-1,1]:
		var middle := x+s*r*.5
		box(middle,y+2.,z+1.,r-1.,3.,h-1.,paint,BOARD)
		box(middle,y+4.,z+3.,r-1.,1.5,3.,BEAM)
		box(middle,y+4.,z+h-5.,r-1.,2.,3.,BRONZE if studs else TIMBER)
		if studs:
			for row in 5:
				for col in 3:
					var u := middle+(col-1)*r*.27
					box(u,y+4.,z+10.+row*(h-18.)*.25,1.8,1.7,1.7,GILT)
		else:
			var glass := h*.43
			panel(middle,y+3.7,z+h-glass-7.,r-5.,glass,CREAM,LATTICE)
			box(middle,y+4.,z+h-glass-9.,r-2.,2.,2.,DARK)
			panel(middle,y+3.7,z+7.,r-6.,h*.25,paint.darkened(.16))
		var handle := Vector3(x+s*5.,y+5.,z+h*.39)
		ring(handle,3.5,0.,BRONZE,10)
		ring(handle+Vector3(0,1.,-1.5),2.9,1.4,GOLD,10)
	box(x,y+3.,z,2.*r+5.,4.,2.,BRONZE)


func plaque(y: float,z: float,width := 64.,height := 22.) -> void:
	box(0,y,z,width+5.,4.,height+5.,DARK)
	box(0,y+2.5,z+1.3,width+2.,2.,height+2.,BRONZE)
	var a := Vector3(-width*.5,y+3.8,z+2.5)
	var right := Vector3.RIGHT*width
	var up := Vector3.BACK*height
	quad(a,a+right,a+right+up,a+up,TEAL,SIGN,Vector4(0,0,1,1),Vector3.UP)
	for s: int in [-1,1]:
		box(s*(width*.5+2.),y+2.,z+height*.5-1.,4.,4.,7.,GILT)


func lantern(x: float,y: float,z: float,rope := 9.,r := 6.,golden := false) -> void:
	# 坐标为光心，灯笼随挑梁转向，灯位也由这组坐标投影。
	lamps.append(_space * Vector3(x,y,z))
	var tint := Color("ffae3b") if golden else LAMP_RED
	post(x,y,z+r,rope,.8,DARK)
	post(x,y,z-r-1.,2.4,r*.7,BRONZE)
	post(x,y,z-r*.86,r*.52,r*.66,tint,r,10,LANTERN)
	post(x,y,z-r*.37,r*.84,r,tint,r,10,LANTERN)
	post(x,y,z+r*.46,r*.48,r,tint,r*.60,10,LANTERN)
	post(x,y,z+r*.89,2.,r*.72,BRONZE)
	post(x,y,z-1.,2.,r+.1,GOLD,-1.,10,LIGHT)
	post(x,y,z-r-7.,6.,.95,GILT)
	post(x,y,z-r-12.,5.,1.15,VERMILION,.58)
