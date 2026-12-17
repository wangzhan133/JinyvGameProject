extends "res://tools/pixel/timber.gd"
## 屋檐从四边向正脊收分。庑殿收至脊端，歇山收至半坡后立山花。
enum Roof { HIP, GABLE, HIP_GABLE, PAVILION, FIREWALL }
const BAYS := 20
const ROWS := 8

var _width: float
var _depth: float
var _ridge: float
var _eave: float
var _rise: float
var _lift: float
var _apex: float


func _slope(u: float, t: float, flank: bool) -> Vector3:
	var x := lerpf(_width,_ridge,minf(t/_apex,1.))
	var y := _depth*(1.-t)
	var lift := _lift*pow(absf(u),4.)*(.10*t+.90*pow(1.-t,2.))
	var z := _eave+_rise*t*(.29+.71*t)+lift
	return Vector3(u*y,x,z) if flank else Vector3(u*x,y,z)


func roof(z: float, rx: float, ry: float, rise: float, lift: float, form: int, glaze: Color,
		official := false, center := Vector2.ZERO) -> void:
	_width=rx
	_depth=ry
	_eave=z
	_rise=rise
	_lift=lift
	_apex=.5 if form==Roof.HIP_GABLE else 1.
	_ridge=maxf(4.,rx-ry*.84)
	if form==Roof.HIP_GABLE: _ridge=rx-ry*.41
	if form in [Roof.GABLE, Roof.FIREWALL]: _ridge=rx
	if form==Roof.PAVILION: _ridge=0.
	var origin := Vector3(center.x,center.y,0)
	var trim := GILT if official else glaze.lightened(.24)
	for face in 4:
		side(face,origin)
		var flank := face%2==1
		if flank and form==Roof.FIREWALL:
			continue
		if flank and form==Roof.GABLE:
			_gable(.0,glaze,official)
			continue
		_slope_face(flank,glaze,trim,official)
		if flank and form==Roof.HIP_GABLE:
			_gable(_apex,glaze,official)
	if form==Roof.FIREWALL:
		# 硬山屋面在封火墙内收头，正脊两端不再穿出墙身。
		side(0,origin)
		box(0,0,z+rise-1.,rx*2.,5.,4.,glaze.darkened(.33))
		box(0,0,z+rise+2.,rx*2.,4.,1.5,glaze.lightened(.29))
		side(0)
		return
	# 四根斜脊沿角梁延伸，四隅各有一只挑起的檐角。
	for face in [0,2]:
		side(face,origin)
		for s: int in [-1,1]:
			_corner(s,glaze,trim,official)
	side(0,origin)
	if form==Roof.PAVILION:
		_spire(z+rise,official)
	else:
		_crest(glaze,trim,official)
	side(0)


func _slope_face(flank: bool, glaze: Color, trim: Color, official: bool) -> void:
	var length := _depth if flank else _width
	var panels := 12 if flank else BAYS
	var rows := roundi(_apex*ROWS) if flank else ROWS
	var course := (_depth+_rise*.31) if not flank else (_width-_ridge)/_apex+_rise*.35
	for i in panels:
		var u := float(i)*2./panels-1.
		var v := float(i+1)*2./panels-1.
		var a := _slope(u,0.,flank)
		var b := _slope(v,0.,flank)
		# 檐椽、封檐板和瓦当分出厚度。最下沿饰细铜线。
		_fascia(a,b,0.,3.4,glaze.lightened(.14),ROUND_TILE)
		_fascia(a,b,3.4,5.,trim)
		_fascia(a,b,5.,8.4,DARK)
		_fascia(a,b,8.4,10.,MALACHITE if official else BEAM)
		var down := Vector3(0,0,-10.)
		var lip := Vector3(0,-minf(24.,length*.35),-11.)
		quad(a+down,b+down,b+lip,a+lip,TEAL if official else DARK,SHADE)
		for row in rows:
			var t := float(row+1)/ROWS
			var c := _slope(v,t,flank)
			var d := _slope(u,t,flank)
			var n := (d-a).cross(b-a).normalized()
			# 板瓦沿着下坡方向铺，筒瓦在每道瓦缝上方保持相同瓦距。
			quad(a,b,c,d,glaze,TILE,Vector4(a.x+length,course*row/ROWS,b.x+length,course*t),n)
			_coords[-2].x=c.x+length
			_coords[-1].x=d.x+length
			a=d
			b=c


func _fascia(a: Vector3,b: Vector3,start: float,stop: float,paint: Color,kind := SOLID) -> void:
	var lo := Vector3(0,0,stop)
	var hi := Vector3(0,0,start)
	quad(a-lo,b-lo,b-hi,a-hi,paint,kind,Vector4(a.x,0,b.x,stop-start),Vector3.UP)


func _gable(start: float, glaze: Color, official: bool) -> void:
	var x := _ridge-2.
	var sill := _slope(1.,start,false).z-5.
	var half := _depth*(1.-start)
	var top := _eave+_rise
	var height := top-sill
	var paint := RED if official else CHALK
	box(0,x-3.,sill-13.,2.*half-1.,5.,14.,BEAM)
	panel(0,x,sill-9.,half*2.,7.,JADE if official else TIMBER,TRIM)
	for s: int in [-1,1]:
		for j in range(roundi(start*ROWS),ROWS):
			var a := _slope(s,float(j)/ROWS,true)
			var b := _slope(s,float(j+1)/ROWS,true)
			a.y=x
			b.y=x
			quad(Vector3(a.x,x,sill),Vector3(b.x,x,sill),b,a,paint,SOLID,Vector4.ZERO,Vector3.UP)
			rail(a,b,5.,DARK)
			rail(a+Vector3(0,1,0),b+Vector3(0,1,0),2.4,glaze.lightened(.24))
		var at := Vector3(0,x+.5,top-3.)
		rail(Vector3(s*half*.54,x+.5,sill),at,3.,VERMILION if official else TIMBER)
	box(0,x+.4,sill,3.5,2.5,height-1.,BEAM)
	if height>19.:
		ring(Vector3(0,x+2.,sill+height*.36),height*.18,height*.105,BRONZE,14)
		box(0,x+.7,sill+height*.16,half*1.33,2.,1.7,BEAM)


func _corner(s: int, glaze: Color, trim: Color, official: bool) -> void:
	var tip := _slope(s,0.,false)
	var spine := glaze.darkened(.42)
	var a := tip
	for i in range(1,ROWS+1):
		var b := _slope(s,float(i)/ROWS,false)
		rail(a,b,5.,spine)
		rail(a+Vector3(0,0,2.),b+Vector3(0,0,2.),2.7,trim)
		if official and _ridge>0. and i<=3:
			post(b.x,b.y,b.z+1,4.,2.,BRONZE,1.2,5)
			box(b.x+s,b.y+1.,b.z+5.,2.8,2.,1.8,GOLD)
		a=b
	var nose := tip+Vector3(s*5,5,6)
	rail(tip,nose,5.,spine)
	rail(tip+Vector3.BACK*2.,nose+Vector3.BACK*2.,2.8,trim)
	rail(nose,nose+Vector3(s,1,5),2.6,trim)
	if official or _lift>=18.:
		# 檐角垂铎的铜铃和流苏。
		var z := tip.z-21.
		var x := tip.x-s*1.5
		post(x,tip.y,z+6.,10.,.65,DARK)
		post(x,tip.y,z+1.,5.,3.,BRONZE,1.4,6)
		post(x,tip.y,z,1.7,3.,GOLD)
		post(x,tip.y,z-6.,6.,.85,VERMILION)


func _crest(glaze: Color,trim: Color,official: bool) -> void:
	var top := _eave+_rise+_lift*.08
	var r := _ridge
	var center := Vector3(0,0,top)
	box(0,0,top-2.,r*2.+4.,6.,6.,glaze.darkened(.32))
	box(0,0,top+1.,r*2.+3.,6.4,2.,trim)
	box(0,0,top+4.,r*2.+4.,4.,2.,glaze.lightened(.32))
	for s: int in [-1,1]:
		var x := s*r
		var y := 0.
		var k := 1.23 if official else .93
		# 鸱吻先向外翻，再回首咬住正脊。
		var a := center+Vector3(x-s*5.,y,3.)
		var b := a+Vector3(s*7,0,6)*k
		var c := b+Vector3(s*2,0,7)*k
		var d := c+Vector3(-s*4,0,4)*k
		rod(a,b,4.*k,glaze.darkened(.24),4.1*k)
		rod(b,c,4.*k,glaze,2.4*k)
		rod(c,d,2.4*k,trim,.7*k)
		rail(a+Vector3(0,0,2.8),b+Vector3(0,0,2.7),2.,trim)
		rod(b+Vector3(0,-4,0),b+Vector3(0,4,0),1.2*k,GOLD,-1.,5)
		if official:
			box(x-s*7.,0,top+4,6,5,4,BRONZE)
			post(x-s*7.,0,top+8,3.,1.65,GOLD,.3)
	if official:
		post(0,0,top+3.,5.,4.5,BRONZE,3.,8)
		post(0,0,top+8.,6.,3.2,GOLD,.4,8)


func _spire(top: float, official: bool) -> void:
	for r in [9.,7.,5.]:
		post(0,0,top-1.,4.,r,BRONZE if official else JADE,r*.75,8)
		post(0,0,top+2.5,2.,r, GOLD if official else GILT,r,8)
		top+=4.
	post(0,0,top,7.,3.,GILT,5.)
	post(0,0,top+7.,11.,5.,GOLD,.25)
