extends "res://tools/pixel/garden_gate.gd"
## 门口固定在世界南面。四面从同一台基装配，转动镜头不会把门窗或招牌翻到背面。
const Capital := preload("res://tools/capital.gd")
const Bridge := preload("res://tools/pixel/stone_bridge.gd")
var lamp_sets: Array = []


func build(park_only := false) -> ArrayMesh:
	if not park_only: _city()
	var first := 0 if park_only else Capital.GATES.size()+2
	for n in 2:
		slot=first+n
		lamps.clear()
		if n==0: flower_gate()
		else: register_board()
		lamp_sets.append(lamps.duplicate())
	return compile()


func _city() -> void:
	for index in Capital.GATES.size():
		slot = index
		var gate: Dictionary = Capital.GATES[index]
		var half := Capital.footprint(gate.action)*.5
		side(0)
		lamps.clear()
		match gate.action:
			"map": _palace(half.x,half.y)
			"arch": _gate(half.x,half.y)
			"altar": _shrine(half.x,half.y)
			"notice": _notice(half.x,half.y)
			_: _hall(gate.action,half.x,half.y)
		lamp_sets.append(lamps.duplicate())
	Bridge.new().build(self,Capital.GATES.size())
	lamp_sets.append_array([[],[]])


func _palace(rx: float, ry: float) -> void:
	dais(rx,ry,20.,true)
	stair(ry,20.,35.,6,true)
	# 五开间正殿、汉白玉栏板、内槽朱门和两层金瓦。
	var x := rx-15.
	var y := ry-13.
	box(0,0,20.,(x-8.)*2.,(y-12.)*2.,96.,RED)
	for f in 4:
		side(f)
		var front := f%2==0
		var edge := x if front else y
		var wall := y if front else x
		var bays := 5 if front else 3
		var line := wall-(12. if front else 8.)
		var width := (edge-(8. if front else 12.))*2.
		var unit := width/bays
		for i in bays:
			var u := -width*.5+(i+.5)*unit
			if f==0 and i==2:
				gate_doors(0,line,20.,20.,74.,VERMILION,true)
			else:
				lattice(u,line,35.,unit-7.,47.,RED)
				panel(u,line+.3,24.,unit-9.,8.,DARK,TRIM)
		for i in range(bays+1):
			var at := lerpf(-edge,edge,float(i)/bays)
			if front or i>0 and i<bays: column(at,wall,20.,89.,5.,VERMILION,true)
		cornice(edge,wall,125.,bays,true)
		var outer := ry if front else rx
		var reach := rx if front else ry
		if f==0:
			for s: int in [-1,1]:
				lantern(s*36.,wall+9.,87.,16.,7.4)
				balustrade(minf(s*39.,s*(rx-4.)),maxf(s*39.,s*(rx-4.)),outer-2.,20.)
			plaque(wall+8.,82.,55.,22.)
		else: balustrade(-reach+5.,reach-5.,outer-2.,20.)
	side(0)
	roof(125.,rx+11.,ry+8.,28.,19.,Roof.HIP,TEMPLE,true)
	_upper(136.,71.,32.,42.,true)
	roof(181.,91.,50.,42.,19.,Roof.HIP,Color("de9535"),true)


func _upper(z: float, rx: float, ry: float, h: float, gold: bool) -> void:
	box(0,0,z,rx*2.-5.,ry*2.-5.,h-3.,RED)
	for f in 4:
		side(f)
		var r := rx if f%2==0 else ry
		var y := ry if f%2==0 else rx
		var bays := 5 if f%2==0 else 3
		var width := r*2./bays
		for j in bays:
			lattice(-r+width*(j+.5),y-2.,z+3.,width-7.,h-22.,VERMILION)
		for j in range(bays+1):
			box(-r+j*width,y,z,4.,5.,h-9.,VERMILION)
		cornice(r,y,z+h,bays,gold)
	side(0)


func _gate(rx: float, ry: float) -> void:
	# 拱券由两侧城台和弧形内壁组成，原通道 50 单位宽，全深度贯穿。
	for s: int in [-1,1]:
		var x := s*(rx+25.)*.5
		box(x,0,0,rx-25.,ry*2.,89.,Color("797b78"),BRICK)
		box(x,0,0,rx-25.,ry*2.+2.,6.,BASE)
		box(x,0,6,rx-25.,ry*2.+2.,2.,STONE)
	var prior := Vector3(25.,ry,52.)
	for i in 20:
		var a := (i+1)*PI/20.
		var here := Vector3(25.*cos(a),ry,52.+25.*sin(a))
		var top := Vector3(prior.x,ry,89.)
		var end := Vector3(here.x,ry,89.)
		var back := Vector3(0,ry*2.,0)
		quad(prior,here,end,top,BASE,SOLID,Vector4.ZERO,Vector3.UP)
		quad(prior-back,here-back,end-back,top-back,BASE,SOLID,Vector4.ZERO,Vector3.DOWN)
		quad(prior,here,here-back,prior-back,INK,SHADE)
		prior=here
	box(0,0,88.,rx*2.+4.,ry*2.+4.,4.,STONE)
	box(0,0,92.,rx*2.+4.,ry*2.+4.,3.,BRONZE)
	for f in 4:
		side(f)
		var r := rx if f%2==0 else ry
		var y := ry if f%2==0 else rx
		# 城堞压在离地九十五单位的石台上。
		var count := 12 if f%2==0 else 7
		for j in count:
			box(lerpf(-r,r,(j+.5)/count),y-2.,95.,10.,6.,7.,STONE)
		box(0,y,83.,2.*r,3.,4.,INK)
		if f%2==0:
			var center := Vector3(0,y+1.,52.)
			ring(center,33.,25.,STONE,24,0.,PI)
			ring(center+Vector3.UP*.3,33.8,31.8,INK,24,0.,PI)
			ring(center+Vector3.UP*.5,27.,25.,MARBLE,24,0.,PI)
			for s: int in [-1,1]:
				box(s*29.,y+1.,0.,7.8,4.,52.,STONE,BRICK)
				box(s*29.,y+2.,50.,10.,6.,4.,MARBLE)
				box(s*26.,y+3.,0.,2.,2.,50.,MARBLE)
				# 两侧包木门框贴在拱券外侧，净宽仍为 50。
				panel(s*28.,y+3.1,5.,3.,42.,RED)
				for row in 3:
					box(s*28.,y+3.5,12.+row*13.,3.,1.,2.,BRONZE)
				box(s*42.,y+5.,75.,3.,13.,3.,DARK)
				lantern(s*42.,y+9.,60.,12.,7.)
				_banner(s*72.,y+2.,79.,18.,49.,VERMILION)
		else:
			# 城台侧面的箭窗、角石和腰线绕两面延续，巷口没有侧门。
			for s: int in [-1,1]:
				box(s*(r-6.),y+.4,7.,10.,2.,74.,BASE,BRICK)
			for u in [-29.,0.,29.]:
				panel(u,y+.2,45.,9.,24.,STONE,BRICK)
				panel(u,y+.4,47.,4.,20.,INK)
				box(u,y+1.,44.,13.,4.,3.,STONE)
				box(u,y+1.,69.,12.,4.,2.,MARBLE)
			box(0,y+.5,20.,r*2.,2.,2.,BASE)
			box(0,y+.5,22.,r*2.,2.,1.3,STONE)
	side(0)
	_upper(95.,76.,37.,57.,true)
	for f in [0,2]:
		side(f)
		plaque(49.,112.,61.,20.)
		balustrade(-79.,79.,48.,96.,false)
	side(0)
	roof(155.,100.,56.,40.,21.,Roof.HIP_GABLE,VERMILION_TILE,true)


func _banner(x: float,y: float,z: float,w: float,h: float,tint: Color) -> void:
	box(x,y,z-.5,w+5.,3.,2.2,BRONZE)
	panel(x,y,z-h,w,h,tint)
	for s: int in [-1,1]:
		panel(x+(w*.5-1.6)*s,y+.4,z-h,1.2,h,GILT)
		rail(Vector3(x+s*(w*.5-2.),y+.7,z-h*.33),Vector3(x,y+.7,z-h*.51),2.,GOLD)
		rail(Vector3(x+s*(w*.5-2.),y+.7,z-h*.33),Vector3(x,y+.7,z-h*.18),2.,GOLD)
	quad(Vector3(x-w*.5,y,z-h),Vector3(x+w*.5,y,z-h),Vector3(x,y,z-h-6),Vector3(x,y,z-h-6),tint,SOLID,Vector4.ZERO,Vector3.UP)


func _hall(kind: String,rx: float,ry: float) -> void:
	var residential := kind=="home" or kind=="herb"
	var workshop := kind=="smith"
	var official := kind=="arena" or kind=="pc"
	var market := kind=="shop" or kind=="herb"
	var wood := TIMBER if residential else (DARK if workshop else RED)
	var tile: Color = {"shop":KINGFISHER,"herb":Color("547852"),"pc":SLATE,"home":ECHO,
		"smith":Color("4e5157"),"arena":Color("434b68")}[kind]
	var cap: float = {"shop":105.,"herb":99.,"pc":119.,"home":99.,"smith":92.,"arena":114.}[kind]
	var form := Roof.HIP_GABLE
	if workshop or kind=="herb": form = Roof.GABLE
	if kind=="home": form = Roof.FIREWALL
	if kind=="pc": form = Roof.HIP
	var z := 13. if official else 8.
	var x := rx-11.
	var y := ry-12.
	var wall := y-5.
	dais(rx,ry,z,kind=="arena")
	stair(ry,z,24.,4 if official else 3)
	var plaster := CHALK if not workshop else Color("948678")
	box(0,0,z,2.*x,2.*wall,cap-z-8.,plaster,BRICK if workshop else PLASTER)
	box(0,0,z,2.*x+3.,2.*wall+3.,11.,BASE,BRICK)
	box(0,0,z+11.,2.*x+4.,2.*wall+4.,2.,wood)
	for f in 4:
		side(f)
		var front := f%2==0
		var r := x if front else wall
		var d := wall if front else x
		var face := y+3. if f==0 else d
		var bays := 3 if front else (2 if official else 1)
		var col := x+2. if front else y+3.
		cornice(col,face,cap,bays,not workshop and not residential)
		for i in range(bays+1):
			var u := lerpf(-col,col,float(i)/bays)
			if front or (official and i==1):
				column(u,face,z,cap-z-12.,3.8,wood if residential else VERMILION,official)
		if not front and not official:
			for s: int in [-1,1]:
				box(s*23.,d+1.,z+10.,3.,3.,cap-z-23.,wood)
		if f==0:
			if kind=="home":
				_moon_door(d,z)
			elif workshop:
				gate_doors(0,d,z,17.,51.,TIMBER)
			else:
				gate_doors(0,d,z,19.,cap-z-27.,wood if residential else VERMILION,official)
			for s: int in [-1,1]:
				if workshop and s == 1:
					side(0,Vector3(44,0,0))
					_furnace(d,z)
					side(0)
				elif market:
					_counter(s*44.,d,z,kind=="herb")
				else:
					lattice(s*44.,d,z+19.,29.,cap-z-50.,wood,PAPER if residential else LATTICE)
				var l := 39. if not market else 55.
				if workshop and s==1: continue
				lantern(s*l,face+10.,cap-36.,19.,5.8,kind=="herb")
			plaque(face+9.,cap-43.,62. if kind=="shop" else 56.,19.)
		elif not front and not official:
			moon_window(d+1.,z+38.,16.,wood)
			if workshop: _woodpile(d+3.,z)
			if kind=="herb": _herbs(d,z)
			if kind=="shop":
				var edge := -22. if f==1 else 22.
				box(edge,d+6.,z+63.,3.,16.,3.,BEAM)
				_banner(edge,d+12.,z+63.,15.,41.,JADE)
		else:
			for j in bays:
				var u := (2.*(j+.5)/bays-1.)*r
				if f==2 and j==1 and not official:
					moon_window(d+1.,z+38.,15.,wood)
				else:
					lattice(u,d,z+19.,2.*r/bays-12.,cap-z-52.,wood,PAPER if residential else LATTICE)
		if f==2:
			if residential:
				for s: int in [-1,1]: _planter(44.*s,d+7.,z,false)
			elif kind=="pc":
				_crates(43.,ry-8.,z)
			elif kind=="shop":
				for s: int in [-1,1]: _jar(46.*s,d+7.,z,7.,PINE if s>0 else CLAY)
	side(0)
	if kind=="pc":
		_crates(-49.,ry-7.,z)
	elif workshop:
		_anvil(-45.,ry-6.,z)
	elif market:
		for s: int in [-1,1]: _planter(s*66.,ry-6.,z,kind=="herb")
	elif kind=="arena":
		_drums(rx,ry,z)
	elif residential:
		for s: int in [-1,1]:_planter(s*53.,ry-7.,z,s<0)
	if kind=="home":
		roof(cap,x+2.,ry+6.,38.,2.,form,tile)
		_end_walls(x,cap)
	else:
		roof(cap,rx+11.,ry+12.,43. if not workshop else 33.,18. if official else 13.,form,tile)
	if workshop: _chimney()


func _herbs(y: float,z: float) -> void:
	# 竹架上的晾药匾和檐下倒挂的药草，独立于窗格。
	for s: int in [-1,1]:
		box(16.*s,y+5.,z,2.5,3.,13.,TIMBER)
		var hook := Vector3(23.*s,y+6.,z+62.)
		rail(hook,hook+Vector3(0,-6,0),2.6,BEAM)
		rail(hook,hook-Vector3.BACK*8.,1.5,BRONZE)
		for k in range(-2,3):
			var end := hook+Vector3(k*2.5,1.,-22.+absi(k)*1.6)
			rod(hook-Vector3.BACK*6.,end,1.,PINE if k%2 else LEAF,2.3,5)
		box(hook.x,hook.y,z+52.,7.,4.,2.,GILT)
	box(0,y+5.,z+11.,42.,10.,2.,BEAM)
	for i in range(-1,2):
		post(13.*i,y+6.,z+13.,2.2,5.,BRONZE,6.,8)
		post(13.*i,y+6.,z+15.,2.,5.,[LEAF,GILT,CLAY][i+1],3.,8)


func _counter(x: float,y: float,z: float,herbs: bool) -> void:
	var paint := MALACHITE if herbs else RED
	panel(x,y+.25,z+14.,34.,44.,DARKEST)
	for shelf in 2:
		var top := z+20.+shelf*15.
		box(x,y+2.,top,34.,6.,2.,TIMBER)
		for i in 4:
			var a := x-12.+i*8.
			if herbs:
				box(a,y+3.,top+2.,7.,3.,11.,TIMBER,BOARD)
				box(a,y+5.,top+6.,3.,1.,2.3,GILT)
			else:
				_jar(a,y+4.,top+2.,3.1,[PINE,CLAY,CREAM,JADE][(i+shelf)%4])
	box(x,y+10.,z,34.,13.,17.,BEAM,BOARD)
	box(x,y+10.,z+16.,36.,15.,3.,TIMBER)
	for i in 3: _jar(x-10.+i*10.,y+12.,z+19.,3.8,CHALK if herbs else [JADE,SLATE,CLAY][i])
	# 绸布遮阳棚，末端各有一道滚金边和流苏。
	for i in 5:
		var a := x-19.+i*7.6
		var top := z+64.
		var tint := paint.lightened(.14) if i%2==0 else paint
		var inner := Vector3(a,y+3.,top)
		var outer := Vector3(a,y+22.,top-9.)
		quad(inner,inner+Vector3.RIGHT*7.6,outer+Vector3.RIGHT*7.6,outer,tint)
		var tail := 9. if i==2 else 6.
		panel(a+3.8,y+22.,top-9.-tail,7.6,tail,tint)
		panel(a+3.8,y+22.1,top-8.-tail,7.5,1.3,GILT)


func _jar(x: float,y: float,z: float,r: float,paint: Color) -> void:
	post(x,y,z,r*1.48,r*.72,paint,r)
	post(x,y,z+r*1.48,r*.55,r,paint,r*.55)
	post(x,y,z+r*2.,1.8,r*.65,paint.lightened(.15))
	post(x,y,z+r*2.+1.85,.7,r*.48,DARK)


func _planter(x: float,y: float,z: float,bloom: bool) -> void:
	post(x,y,z,10.,5.,JADE,7.)
	post(x,y,z+9.,2.4,8.,TEAL)
	post(x,y,z+11.,1.,7.,BRONZE)
	for i in 5:
		var a := Vector3(x,y,z+11.)
		var b := a+Vector3((i-2)*4.,2.*sin(i*3.1),11.+(i*17+slot)%9)
		rail(a,b,1.5,LEAF)
		rod(b-Vector3.BACK*5.,b+Vector3(0,1,2),3.,PINE if i%2 else LEAF,1.,5)
		if bloom and i%2==0:
			rod(b,b+Vector3(0,0,3.6),2.8,Color("e27b72"),1.7,6)
			box(b.x,b.y,b.z+3.6,2.,2.,1.,GOLD)


func _crates(x: float,y: float,z: float) -> void:
	for i in 3:
		var cx := x+(i-1)*12.
		var base := z+16.*int(i==1)
		box(cx,y,base,21.,16.,16.,TIMBER,BOARD)
		for s: int in [-1,1]:
			box(cx+s*7.,y,base,2.4,17.,17.,BRONZE)
		box(cx,y,base+12.,22.,16.5,2.,BEAM)
		box(cx,y+9.,base+9.,3.,2.,4.,GILT)


func _woodpile(y: float,z: float) -> void:
	for i in 3:
		for j in range(5-i):
			var at := Vector3(-12.+i*3.+j*6.,y+3.,z+3.+i*5.)
			rod(at+Vector3.DOWN*6.,at+Vector3.UP*2.,3.,TIMBER,-1.,7)
			rod(at+Vector3.UP*2.,at+Vector3.UP*2.6,2.2,BRONZE,-1.,7)


func _furnace(y: float,z: float) -> void:
	box(0,y+4.,z,39.,12.,47.,Color("554841"),BRICK)
	box(0,y+5.,z+44.,43.,17.,4.,BASE)
	box(0,y+2.,z+48.,25.,13.,21.,Color("544440"),BRICK)
	var o := Vector3(0,y+11.,z+20.)
	ring(o,16.,0.,INK,18,0.,PI)
	panel(0,y+11.,z,32.,20.,INK)
	ring(o+Vector3.UP,15.,12.,CLAY,18,0.,PI)
	panel(0,y+12.,z+5.,24.,12.,LAMP_RED,LANTERN)
	for j in range(-3,4):
		var a := Vector3(j*3.,y+13.,z+9.)
		rod(a,a+Vector3(1,0,9.+6.*cos(2.*j)),3.,FIRE,.0,6,LIGHT)
		box(j*3.,y+14.,z+7.,3.,2.,4.+3.*sin(j),GOLD,LIGHT)
	lamps.append(Vector3(0,y+17.,z+15.))
	box(0,y+13.,z+3.,28.,5.,4.,INK)


func _chimney() -> void:
	box(44.,15.,93.,16.,16.,68.,Color("665957"),BRICK)
	for band in [145.,155.,166.]:
		box(44.,15.,band,20.,20.,3.,INK)
	for s: int in [-1,1]:
		box(44.+s*6.,15.,161.,2.,10.,6.,BASE)
	box(44.,15.,169.,17.,17.,2.,SLATE)


func _anvil(x: float,y: float,z: float) -> void:
	post(x,y,z,14.,11.,BEAM,9.,10)
	post(x,y,z+11.,2.,10.,INK,10.,10)
	box(x,y,z+14.,18.,10.,3.,SLATE)
	box(x,y,z+17.,11.,8.,6.,INK)
	box(x,y,z+23.,21.,10.,5.,SLATE)
	box(x,y,z+28.,21.,10.,1.,STONE)
	rod(Vector3(x+10,y,z+26), Vector3(x+18,y,z+28),3.,BASE,.5,6)


func _moon_door(y: float,z: float) -> void:
	var c := Vector3(0,y+2.,z+24.)
	ring(c,23.,0.,DARK,32)
	ring(c+Vector3.UP*.45,21.,0.,Color("153034"),32)
	panel(0,y+2.,z,18.,6.,DARK)
	ring(c+Vector3.UP,24.,21.,SLATE,32)
	ring(c+Vector3.UP*1.2,22.,20.,MARBLE,32)
	for i in 5:
		box(0,y+3.8,z+2.+i*1.8,19.-i*2.,1.,1.5,BASE if i%2==0 else STONE)
	rail(c+Vector3(-14,2,-10),c+Vector3(-12,2,11),2.,LEAF)
	for i in 3:
		rod(c+Vector3(-13,2,i*6),c+Vector3(-7-2*i,2,i*6+4),2.,PINE,.2,5)


func _end_walls(x: float,z: float) -> void:
	# 马头墙从屋脊向两侧分三叠，每层压两道黛瓦。
	for f in [1,3]:
		side(f)
		for i in 3:
			var half := 53.-i*17.
			var at := z+16.+i*15.
			var bottom := z-14. if i==0 else at-15.
			box(0,x+4.,bottom,2.*half,6.,at-bottom,CHALK,PLASTER)
			box(0,x+4.,at-2.,2.*half+3.,8.,3.,INK)
			box(0,x+4.,at+1.,2.*half+5.,9.,2.8,SLATE,ROUND_TILE)
			for s: int in [-1,1]:
				box(s*(half+1.),x+4.,at+2.,3.,7.,4.,ECHO)
				box(s*(half-1.),x+7.,at-6.,5.,2.,4.,BASE)
	side(0)


func _drums(rx: float, ry: float,z: float) -> void:
	for s: int in [-1,1]:
		var x := s*(rx-32.)
		box(x,ry-1.,z,22.,10.,5.,DARK)
		for d: int in [-1,1]:
			box(x+8.*d,ry-1.,z+4.,3.,5.,21.,RED)
		var c := Vector3(x,ry-7.,z+25.)
		rod(c,c+Vector3.UP*12.,11.,RED,-1.,12)
		rod(c+Vector3.UP*12.,c+Vector3.UP*13.,10.,CREAM,-1.,12)
		ring(c+Vector3.UP*13.5,9.,8.,BRONZE,24)
		ring(c+Vector3.UP*13.8,4.,2.,RED,14)
		# 旗杆置于阶前自立的石座，旗面朝街道。
		var at := s*(rx-13.)
		box(at,ry+13.,0.,9.,9.,7.,BASE)
		post(at,ry+13.,7.,105.,1.8,BEAM)
		_banner(at-s*9.,ry+14.,108.,16.,46.,Color("bb362c"))
		post(at,ry+13.,112.,7.,2.7,GOLD,.2)


func _notice(rx: float, ry: float) -> void:
	# 双面木榜置于有顶廊内，两面各有一组公告和压纸朱印。
	dais(rx,ry,8.)
	stair(ry,8.,25.,3)
	for f in 4:
		side(f)
		var r := (rx if f%2==0 else ry)-10.
		var d := (ry if f%2==0 else rx)-10.
		cornice(r,d,103.,3 if f%2==0 else 2)
		if f%2==1:
			balustrade(-r+2.,r-2.,d,8.,false)
			continue
		for s: int in [-1,1]:
			column(s*r,d,8.,83.,4.,VERMILION)
			lantern(s*(r-2.),d+7.,65.,19.)
		box(0,4.,21.,112.,4.,2.,BRONZE)
		for j in 7:
			var x := (j-3)*15.
			var h := 17.+(j*11+f)%9
			panel(x,5.2,23.+(j*3)%7,13.,h,CREAM if j%2 else CHALK,MURAL)
			box(x+3.,6.,25.+(j*3)%7,2.5,1.,3.,VERMILION)
		plaque(d+7.,60.,56.,20.)
	side(0)
	rail(Vector3(-62,0,8),Vector3(-62,0,94),7.,TIMBER)
	rail(Vector3(62,0,8),Vector3(62,0,94),7.,TIMBER)
	box(0,0,15.,118.,7.,49.,DARK)
	box(0,0,15.,124.,9.,4.,TIMBER)
	box(0,0,62.,124.,9.,4.,TIMBER)
	roof(103.,rx+9.,ry+1.,29.,14.,Roof.GABLE,SLATE)


func _shrine(rx: float,ry: float) -> void:
	dais(rx,ry,14.,true)
	stair(ry,14.,25.,5,true)
	for f in 4:
		side(f)
		var front := f%2==0
		var x := (rx if front else ry)-12.
		var y := (ry if front else rx)-12.
		cornice(x,y,127.,3 if front else 2,true)
		if front:
			for s: int in [-1,1]:
				column(s*x,y,14.,100.,4.,RED,true)
				column(s*28.,y,14.,100.,4.,VERMILION,true)
				lantern(s*47.,y+7.,89.,18.,5.6,true)
		else:
			balustrade(-x,x,y+4.,14.)
			_banner(0,y+4.,111.,22.,31.,JADE)
		if f==0:plaque(y+6.,87.,50.,18.)
	side(0)
	# 四面通透的坛心，碧色灵珠置于莲瓣形铜座上。
	post(0,0,14.,6.,34.,STONE,32.,12)
	post(0,0,20.,4.,27.,MARBLE,27.,12)
	post(0,0,24.,6.,16.,JADE,12.,10)
	post(0,0,30.,4.,21.,GILT,21.,12)
	for j in 12:
		var n := Vector3(cos(TAU*j/12.),sin(TAU*j/12.),0)
		rod(n*12.+Vector3.BACK*30.,n*19.+Vector3.BACK*42.,5.,GOLD,.4)
	post(0,0,35.,10.,2.,Color("38b7ac"),12.,8,LIGHT)
	post(0,0,45.,15.,12.,Color("8eeed7"),.3,8,LIGHT)
	roof(127.,rx+10.,ry+9.,30.,22.,Roof.HIP,JADE,true)
	_upper(140.,35.,26.,34.,true)
	roof(176.,49.,41.,39.,17.,Roof.PAVILION,KINGFISHER,true)
