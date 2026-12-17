extends RefCounted
## 榫木、砖石与瓦面共用同一组世界坐标。局部 +Y 朝向街道，Z 为离地高度。
## 每个构件都有真实厚度，四面共用几何数据。只在初次进入皇城时装配。
enum { SOLID, TILE, BRICK, BOARD, LATTICE, PAPER, LANTERN, PLASTER, TRIM, SIGN, LIGHT, SHADE, ROUND_TILE, MURAL, FLAGSTONE }
const VERMILION := Color("b4412d")
const RED := Color("8d302b")
const DARK := Color("3c2022")
const BEAM := Color("612f26")
const TIMBER := Color("8b4831")
const JADE := Color("327c78")
const MALACHITE := Color("23605c")
const TEAL := Color("133a41")
const BRONZE := Color("b77a38")
const GILT := Color("e9ad55")
const GOLD := Color("ffcd72")
const INK := Color("20212b")
const SLATE := Color("42566a")
const STONE := Color("a6a493")
const BASE := Color("787a72")
const MARBLE := Color("ded4b8")
const CHALK := Color("e1d6b9")
const CREAM := Color("f1ce8d")
const VERMILION_TILE := Color("bc5d38")
const TEMPLE := Color("ce8532")
const KINGFISHER := Color("327579")
const PINE := Color("417669")
const ECHO := Color("35445b")

var slot := 0
var _space := Transform3D.IDENTITY
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _coords := PackedVector2Array()
var _labels := PackedVector2Array()
var _index := PackedInt32Array()


## 以当前立面为基准。X 是开间方向，Y 往外挑出，Z 往上。
func side(quarter: int, origin := Vector3.ZERO) -> void:
	var axis: Vector3 = [Vector3.RIGHT, Vector3.UP, Vector3.LEFT, Vector3.DOWN][posmod(quarter,4)]
	_space = Transform3D(Basis(axis, Vector3(-axis.y,axis.x,0), Vector3.BACK), origin)


func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,paint: Color,material := SOLID,
		uv := Vector4.ZERO, normal := Vector3.ZERO) -> void:
	var n := normal
	if n == Vector3.ZERO:
		n = (b-a).cross(d-a).normalized()
	if uv == Vector4.ZERO and material != SOLID:
		uv = Vector4(0,0,a.distance_to(b),a.distance_to(d))
	n = _space.basis * n
	var start := _points.size()
	_points.append(_space * a)
	_points.append(_space * b)
	_points.append(_space * c)
	_points.append(_space * d)
	_coords.append(Vector2(uv.x,uv.y))
	_coords.append(Vector2(uv.z,uv.y))
	_coords.append(Vector2(uv.z,uv.w))
	_coords.append(Vector2(uv.x,uv.w))
	var meta := Vector2(slot,material)
	for i in 4:
		_normals.append(n)
		_colors.append(paint)
		_labels.append(meta)
	_index.append(start)
	_index.append(start+1)
	_index.append(start+2)
	_index.append(start)
	_index.append(start+2)
	_index.append(start+3)


## 底面位于 z，上沿位于 z + height。正面与背面的 UV 均从左下起算。
func box(x: float,y: float,z: float,width: float,depth: float,height: float,paint: Color,mat := SOLID) -> void:
	var a := Vector3(x-width*.5,y-depth*.5,z)
	var b := a + Vector3(width,0,0)
	var c := b + Vector3(0,depth,0)
	var d := a + Vector3(0,depth,0)
	var up := Vector3(0,0,height)
	quad(a,b,b+up,a+up,paint,mat)
	quad(b,c,c+up,b+up,paint,mat)
	quad(c,d,d+up,c+up,paint,mat)
	quad(d,a,a+up,d+up,paint,mat)
	quad(a+up,b+up,c+up,d+up,paint)
	quad(d,c,b,a,paint)


## 贴在指定立面上的门扇、窗纸和匾心，背面由木框封住。
func panel(x: float,y: float,z: float,width: float,height: float,paint: Color,mat := SOLID) -> void:
	var a := Vector3(x-width*.5,y,z)
	var b := a + Vector3(width,0,0)
	var up := Vector3(0,0,height)
	quad(a,b,b+up,a+up,paint,mat,Vector4(0,0,width,height),Vector3.UP)


func rod(a: Vector3,b: Vector3,r: float,paint: Color,r2 := -1.,sides := 6,mat := SOLID) -> void:
	if r2 < 0.: r2 = r
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.BACK if absf(axis.z)<.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var last := u
	for j in range(1,sides+1):
		var angle := j*TAU/sides
		var next := u*cos(angle)+v*sin(angle)
		quad(a+last*r, a+next*r, b+next*r2, b+last*r2,paint,mat)
		quad(b,b+last*r2,b+next*r2,b,paint,mat,Vector4.ZERO,axis)
		quad(a,a+next*r,a+last*r,a,paint,mat,Vector4.ZERO,-axis)
		last=next


func post(x: float,y: float,z: float,height: float,r: float,paint: Color,top := -1.,sides := 8,mat := SOLID) -> void:
	rod(Vector3(x,y,z),Vector3(x,y,z+height),r,paint,top,sides,mat)


func rail(a: Vector3,b: Vector3,width: float,paint: Color) -> void:
	rod(a,b,width*.5,paint,-1.,4)


func ring(center: Vector3, outer: float, inner: float, paint: Color, steps := 20, start := 0., arc := TAU) -> void:
	var from := Vector3(cos(start),0,sin(start))
	for j in range(1,steps+1):
		var a := start+arc*j/steps
		var to := Vector3(cos(a),0,sin(a))
		quad(center+from*inner,center+from*outer,center+to*outer,center+to*inner,paint,SOLID,Vector4.ZERO,Vector3.UP)
		from = to


func compile() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_points
	data[Mesh.ARRAY_NORMAL]=_normals
	data[Mesh.ARRAY_COLOR]=_colors
	data[Mesh.ARRAY_TEX_UV]=_coords
	data[Mesh.ARRAY_TEX_UV2]=_labels
	data[Mesh.ARRAY_INDEX]=_index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh
