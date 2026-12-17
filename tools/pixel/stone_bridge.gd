extends RefCounted
## 望潮桥。桥身和远栏一起投影，近栏在旅人和精灵前单独合成。
## 桥孔从两侧贯穿，水面、拱腹和桥面各自保留实际高度。
const Timber := preload("res://tools/pixel/timber.gd")
const Capital := preload("res://tools/capital.gd")
const HALF := Capital.BRIDGE.size.y*.5
const WIDTH := Capital.BRIDGE.size.x*.5
const RAIL := 51.
const LAMP_Y := 116.
const LAMP_Z := 36.
const ASH := Color("60696a")
const JOINT := Color("485452")
const GRANITE := Color("90938a")
const LIMESTONE := Color("c9c6af")
const WHITE := Color("e2dcc4")
const JADE := Color("386562")
const GILT := Color("cb9650")
const VERMILION := Color("9d3929")
const SLATE := Color("2e4851")
const WICK := Color("ffd47d")

var m: Timber


func build(model: Timber, index: int) -> void:
	m = model
	m.side(0)
	m.slot = index
	for i in range(-int(HALF),int(HALF),2):
		_span(i,i+2.)
	m.slot = index+1
	for sign_x: float in [-1.,1.]:
		_balustrade(sign_x*RAIL)
	m = null


static func _soffit(y: float) -> float:
	# 大券与一对小券之间保留整段桥墩。
	var d := absf(y)
	if d<60.: return 20.*sqrt(1.-pow(d/60.,2.))
	if d>70. and d<98.: return 7.*sqrt(1.-pow((d-84.)/14.,2.))
	return 0.


func _span(a: float,b: float) -> void:
	var za := Capital.rise(a)
	var zb := Capital.rise(b)
	var va := _soffit(a)
	var vb := _soffit(b)
	var n := Vector3(0,za-zb,b-a).normalized()
	m.quad(Vector3(-WIDTH,a,za),Vector3(WIDTH,a,za),Vector3(WIDTH,b,zb),Vector3(-WIDTH,b,zb),
		LIMESTONE,Timber.FLAGSTONE,Vector4.ZERO,n)
	m.quad(Vector3(-WIDTH,b,vb),Vector3(WIDTH,b,vb),Vector3(WIDTH,a,va),Vector3(-WIDTH,a,va),
		ASH,Timber.SHADE,Vector4.ZERO,Vector3(0,vb-va,a-b).normalized())
	for s: float in [-1.,1.]:
		var x := WIDTH*s
		var out := Vector3(s,0,0)
		var low_a := Vector3(x,a,va)
		var low_b := Vector3(x,b,vb)
		var high_a := Vector3(x,a,za)
		var high_b := Vector3(x,b,zb)
		m.quad(low_a,low_b,high_b,high_a,GRANITE,Timber.BRICK,Vector4(a,va,b,zb),out)
		# 券石从水线一路包住弧口，顶心用略深的合龙石。
		if va>0. or vb>0.:
			var first := low_a+out*.25
			var last := low_b+out*.25
			var ring_a := Vector3(0,0,minf(za-va,4.))
			var ring_b := Vector3(0,0,minf(zb-vb,4.))
			var stone := LIMESTONE if floori(a/6.)%2==0 else WHITE
			if absf(a+1.)<4.: stone=GILT
			m.quad(first,last,last+ring_b,first+ring_a,stone,Timber.SOLID,Vector4.ZERO,out)
			m.quad(first,last,last+Vector3.BACK,first+Vector3.BACK,JOINT,Timber.SOLID,Vector4.ZERO,out)
		var edge_a := high_a-Vector3(0,0,minf(za,3.))
		var edge_b := high_b-Vector3(0,0,minf(zb,3.))
		var offset := out*.55
		m.quad(edge_a+offset,edge_b+offset,high_b+offset,high_a+offset,
			WHITE if posmod(int(a),14)>0 else GRANITE,Timber.SOLID,Vector4.ZERO,out)
		m.quad(high_a,high_a+offset,high_b+offset,high_b,WHITE,Timber.SOLID,Vector4.ZERO,n)


func _balustrade(x: float) -> void:
	for i in 9:
		var y := lerpf(-LAMP_Y,LAMP_Y,float(i)/8.)
		var top := Capital.rise(y)
		var end := i==0 or i==8
		var r := 9. if end else 7.
		m.box(x,y,top-1.,r+1.,r+1.,4.,GRANITE)
		m.box(x,y,top+3.,r,r,19.,LIMESTONE)
		m.box(x,y,top+20.,r+1.,r+1.,2.,JADE)
		m.box(x,y,top+22.,r+2.,r+2.,2.,WHITE)
		if end:
			_lantern(x,y)
		else:
			m.post(x,y,top+24.,2.,3.5,GILT,2.6)
			m.post(x,y,top+26.,4.,3.8,WHITE,.7)
		if i==8: continue
		var a := Vector3(x,y,top)
		var b := Vector3(x,y+29.,Capital.rise(y+29.))
		# 留空的石栏和回纹栏心，水平方向始终随桥坡变化。
		m.rail(a+Vector3.BACK*4.,b+Vector3.BACK*4.,5.,GRANITE)
		m.rail(a+Vector3.BACK*17.,b+Vector3.BACK*17.,4.2,WHITE)
		m.rail(a+Vector3.BACK*15.,b+Vector3.BACK*15.,2.2,JADE)
		var center := a.lerp(b,.5)
		for sign_y: float in [-1.,1.]:
			var joint := center+(b-a)*(.26*sign_y)
			m.rail(joint+Vector3.BACK*10.,center+Vector3.BACK*15.,2.6,LIMESTONE)
			m.rail(joint+Vector3.BACK*10.,center+Vector3.BACK*5.,2.6,LIMESTONE)
		m.box(x,center.y,center.z+8.,3.4,4.,4.,GILT)


func _lantern(x: float,y: float) -> void:
	# 桥头石灯四面透光。青瓦攒尖，朱棂和铜刹呼应城楼。
	m.box(x,y,LAMP_Z-9.,12.,12.,3.,SLATE)
	m.box(x,y,LAMP_Z-6.,10.,10.,12.,WICK,Timber.LANTERN)
	for sx: float in [-1.,1.]:
		for sy: float in [-1.,1.]:
			m.box(x+sx*5.,y+sy*5.,LAMP_Z-6.,1.5,1.5,12.,VERMILION)
	m.box(x,y,LAMP_Z+6.,13.,13.,2.,GILT)
	for i in 4:
		m.side(i,Vector3(x,y,LAMP_Z+8.))
		m.quad(Vector3(-10,10,1),Vector3(10,10,1),Vector3(2,2,7),Vector3(-2,2,7),
			SLATE,Timber.TILE,Vector4(0,0,18,9),Vector3(0,.6,.8))
		m.rail(Vector3(-10,10,1),Vector3(-2,2,7),1.7,JADE)
		m.rail(Vector3(-10,10,1),Vector3(10,10,1),1.6,GILT)
	m.side(0)
	m.post(x,y,LAMP_Z+14.,5.,2.5,GILT,.5)
