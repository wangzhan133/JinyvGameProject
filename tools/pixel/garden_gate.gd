extends "res://tools/pixel/joinery.gd"
## 精灵花园的月洞门与双面告示。前后两面都能见到匾额、告示纸和灯芯。
const Park := preload("res://tools/world/garden.gd")
const FLOWER := Color("f48b98")
const PEACH := Color("ffd3ba")


func flower_gate() -> void:
	side(0)
	var r := Park.CLEAR*.5
	var rx := Park.GATE_SIZE.x*.5
	var d := Park.GATE_SIZE.y*.5-6.
	for s: int in [-1,1]:
		var x := s*(rx+r)*.5
		box(x,0,0,rx-r,d*2.,89.,CHALK,PLASTER)
		box(x,0,0,rx-r,d*2.+5.,8.,BASE,BRICK)
		box(x,0,8.,rx-r,d*2.+5.,2.,STONE)
		box(s*(rx-2.),0,0,5.,25.,90.,TIMBER)
	# 从两侧起拱，拱腹与墙面相接。保留物理通道全宽。
	var prior := Vector3(r,d,48.)
	for i in 24:
		var angle := (i+1)*PI/24.
		var here := Vector3(r*cos(angle),d,48.+r*sin(angle))
		var a := Vector3(prior.x,d,89.)
		var b := Vector3(here.x,d,89.)
		var back := Vector3(0,d*2.,0)
		quad(prior,here,b,a,CHALK,PLASTER,Vector4.ZERO,Vector3.UP)
		quad(here-back,prior-back,a-back,b-back,CHALK,PLASTER,Vector4.ZERO,Vector3.DOWN)
		quad(prior,here,here-back,prior-back,SLATE,SHADE)
		prior=here
	box(0,0,88.,2.*rx,22.,35.,TEAL)
	for f in [0,2]:
		side(f)
		var at := Vector3(0,d+1.,48.)
		ring(at,r+7.,r,TEAL,32,0.,PI)
		ring(at+Vector3.UP*.6,r+3.8,r+2.1,GILT,32,0.,PI)
		for s: int in [-1,1]:
			var x := s*(r+3.5)
			box(x,d+1.,0,7.,2.,48.,TEAL)
			box(x,d+2.,0,1.8,1.,48.,GILT)
			column(s*66.,d+1.,4.,101.,3.3,VERMILION,true)
			side(f,Vector3(s*(53. if f==0 else -53.),0,0))
			moon_window(d+.3,39.,9.,JADE)
			side(f)
			lantern(s*53.,d+9.,80.,21.,6.3)
			_flowering_branch(s*68.,d+6.,33.,-s)
			panel(s*49.,d+1.2,91.,20.,9.,JADE,TRIM)
		cornice(rx,d,123.,4,true)
		plaque(d+7.,82.,65.,19.)
	side(0)
	roof(123.,90.,29.,23.,14.,Roof.HIP_GABLE,Color("377878"),true)
	for s: int in [-1,1]:
		rail(Vector3(s*42.,0,150.),Vector3(s*49.,0,157.),3.,GILT)
		_blossom(Vector3(s*47.,0,154.),4.5)


func _flowering_branch(x: float,y: float,z: float,dir: int) -> void:
	var last := Vector3(x,y,z)
	for i in 6:
		var to := Vector3(x+dir*(i*2.+sin(i*1.7)*4.),y+i*.45,z+i*6.+6.)
		rail(last,to,2.6-.2*i,DARK)
		var side_tip := to+Vector3(dir*(6. if i%2 else -5.),1.,3.)
		rail(to,side_tip,1.3,TIMBER)
		_blossom(side_tip,3.+i%2)
		if i%2: _blossom(to+Vector3(0,1.,0),3.5)
		last=to


func _blossom(at: Vector3,r: float) -> void:
	for k in 5:
		var ang := TAU*k/5.
		var c := at+Vector3(cos(ang),0,sin(ang))*r*.68
		post(c.x,c.y,c.z-r*.48,r,r*.53,PEACH if k%2 else FLOWER,-1.,5)
	post(at.x,at.y+1.,at.z-r*.35,r*.7,r*.49,GOLD,-1.,6)


func register_board() -> void:
	side(0)
	for x in [-38.,38.]:
		box(x,0,0,13.,15.,7.,STONE)
		box(x,0,7.,10.,12.,3.,MARBLE)
		box(x,0,10.,6.,9.,75.,TIMBER)
		box(x,0,59.,8.,10.,4.,GILT)
	box(0,0,18.,76.,6.,59.,DARK)
	box(0,0,16.,86.,10.,4.,TEAL)
	for f in [0,2]:
		side(f)
		panel(0,3.1,22.,67.,32.,TIMBER,BOARD)
		for k in 4:
			var x := (k-1.5)*15.
			var y := 24.+float(k%3)
			panel(x,3.5,y,13.,21.+(k%2)*3.,CHALK if k%2 else CREAM,MURAL)
			box(x+3.,4.1,y+3.,3.,1.,3.,VERMILION)
			box(x,4.1,y+19.,3.,1.,1.5,BRONZE)
		plaque(6.,50.,59.,17.)
		for s in [-1,1]:
			lantern(s*41.,8.,54.,15.,4.6,true)
			box(s*36.,6.,17.,4.,4.,58.,RED)
	side(0)
	roof(84.,55.,17.,13.,7.,Roof.GABLE,Color("475771"))
