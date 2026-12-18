extends RefCounted
## 双网格地形。逻辑格心存水岸距离和地表种类，采样网格错开半格。
## 四角共享同一份数据，拼接内凹、外凸和对角岸线时也没有分块缝隙。
const Brush := preload("res://tools/pixel/brush.gd")
const Capital := preload("res://tools/capital.gd")
const Land := preload("res://tools/world/land.gd")
const Yard := preload("res://tools/world/yard.gd")
const WindowGrid := preload("res://tools/world/surface_window.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const Court := preload("res://tools/pixel/courtyard.gd")
const Park := preload("res://tools/world/garden.gd")
const TILE := 16
const SAMPLE := 4
const ZONES := ["wild","city","home","arena","garden"]
const BASE := [Color("6b9b4c"),Color("cdb88a"),Color("798b85"),Color("c1d5df")]
const SHADES := [
	[Color("52813f"),Color("5e9043"),Color("79a44d"),Color("8fb352")],
	[Color("b9a375"),Color("bba87e"),Color("d9c896"),Color("e5d2a0")],
	[Color("556c69"),Color("6f827d"),Color("859790"),Color("95a49b")],
	[Color("92acbf"),Color("aec8d9"),Color("d3e5ed"),Color("e7f1f5")]
]

static var grain: Texture2D
static var noise: Texture2D
static var basins: Texture2D
static var _basin_image: Image
static var _surfaces := {}
var grid: Image
var terrain: Texture2D
var window: WindowGrid
var courtyard: Texture2D
var size := Vector2i(960,640)
var zone: String
var deck := Rect2()
var _home: Node
var _tiles: MultiMeshInstance2D
var _last_angle := INF
var _last_sun := Vector3.INF


func _init(area: String, scene: Node) -> void:
	zone = area
	if not noise:
		_materials()
	match area:
		"wild":
			window = WindowGrid.new(scene.land)
			size = Vector2i.ONE * window.SIZE * Land.SAMPLE
			deck = Land.BRIDGE_RECT
			grid = window.pixels
			terrain = window.texture
			return
		"city":
			size = Vector2i(Capital.SIZE)
			deck = Capital.BRIDGE
		"home":
			size = Vector2i(Yard.SIZE)
			_home = scene
		"arena": size = Lens.FRAME
		"garden": size = Vector2i(Park.SIZE)
	if not _surfaces.has(zone):
		_build_grid()
		terrain = ImageTexture.create_from_image(grid)
		if zone=="city": courtyard=_palace_walls()
		elif zone!="garden": courtyard=ImageTexture.create_from_image(Court.new().paint(zone))
		_surfaces[zone] = [grid,terrain,courtyard]
	var cached: Array = _surfaces[zone]
	grid = cached[0]
	terrain = cached[1]
	courtyard = cached[2]


static func _materials() -> void:
	var field := FastNoiseLite.new()
	field.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.seed = 317
	field.frequency = .018
	field.fractal_octaves = 4
	field.fractal_gain = .54
	_noise_image = field.get_seamless_image(512,512,false,false,.12)
	noise = ImageTexture.create_from_image(_noise_image)
	# 洼地的尺度大于草叶和水中碎光，单独一张缓坡图，避免细粒噪声割裂倒影。
	field.seed = 756
	field.frequency = .0056
	field.fractal_octaves = 2
	field.fractal_gain = .25
	_basin_image = field.get_seamless_image(512,512,false,false,.16)
	basins = ImageTexture.create_from_image(_basin_image)
	var paper := Brush.new(512,512,8071)
	for n in 4:
		var ox := 256*(n%2)
		var oy := 256*(n/2)
		paper.bar(ox,oy,256,256,BASE[n])
		var shades: Array = SHADES[n]
		for i in range(740 if n == 1 else 440):
			var x := ox + paper.roll(5,250)
			var y := oy + paper.roll(4,252)
			var tone := paper.roll(0,3)
			paper.bar(x,y,paper.roll(3,4),2 if n!=1 else 1,shades[tone])
			if i%3==0:
				paper.bar(x-2,y+1,2,1,shades[mini(3,tone+1)])
		if n == 0 or n == 3:
			for i in 125:
				var x := ox+paper.roll(5,249)
				var y := oy+paper.roll(6,250)
				var r := paper.roll(0,2)
				paper.bar(x-2,y,6,1,shades[1])
				paper.line(x,y,x-1,y-2,shades[r])
				paper.line(x+1,y,x+3,y-3,shades[r])
				paper.bar(x+3,y-3,2,1,shades[3])
	grain = ImageTexture.create_from_image(paper.image)


## 直接从碰撞矩形栅格化台基和花坛。先拼连所有区域，再画外边缘，避免分段接缝。
func _palace_walls() -> Texture2D:
	var mask := Image.create_empty(size.x,size.y,false,Image.FORMAT_L8)
	for area in Capital.MASONRY:
		mask.fill_rect(Rect2i(area),Color.WHITE)
	return ImageTexture.create_from_image(mask)


## 皇城 R 为月池岸高、B 为铺装。家园与竞技场没有天然水域，A 标记排水区。
func _build_grid() -> void:
	grid = Image.create_empty(size.x/SAMPLE+1,size.y/SAMPLE+1,false,Image.FORMAT_RGBA8)
	grid.fill(Color(1.,1.,1.,1.))
	if zone=="arena": return
	for row in grid.get_height():
		var y := row*SAMPLE
		for col in grid.get_width():
			var x := col*SAMPLE
			var p := Vector2(x,y)
			if zone=="garden":
				# R 是莲池边界，G 为园径距离，B 标记园路，A 为可活动的草地。
				var pond := Park.water_distance(p)
				var trail := Park.on_trail(p)
				grid.set_pixel(col,row,Color(clampf(.5+pond/64.,0.,1.),clampf(.5+trail/80.,0.,1.),
					float(trail<0.),float(Park.BOUNDS.has_point(p))))
				continue
			if zone=="home":
				var dry := not Yard.grass_at(p) or p.y<84. or minf(minf(p.x,size.x-p.x),size.y-p.y)<30.
				grid.set_pixel(col,row,Color(1.,1.,0.,float(dry)))
				continue
			var q := (p-Capital.CENTER).abs()
			var avenue := q.x<103. or absf(q.y-126.)<45.
			var court := q.length()<152. or absf(q.y-245.)<62.
			var side := absf(q.x-358.)<49. or absf(q.x-690.)<49.
			var paving := float((avenue or court or side) and y>180 and y<1110 \
				or y>=1110 and y<Capital.QUAY and q.x<lerpf(102.,54.,smoothstep(1100.,1172.,y)))
			# 北御道从承天殿两侧绕到花园门，入口与告示前均留出石路。
			if y<276 and q.x<166. and y>=123: paving=1.
			if y>=216 and y<464 and absf(q.x-144.)<26.: paving=1.
			var shore := _box(q,Vector2(524,0),Vector2(137,45))
			var edge := 1.
			if y>Capital.QUAY-48.:
				# 北岸齐整，南岸接自然河滩。桥脚两边留实地，远处再随河湾起伏。
				var bank := Capital.BANK + smoothstep(67.,202.,q.x)*(sin(x*.036)*12.+cos(x*.012)*19.)
				shore = maxf(Capital.QUAY-y,y-bank)
				if y>Capital.BRIDGE_CENTER.y:
					edge = smoothstep(5.,27.,shore)
			grid.set_pixel(col,row,Color(clampf(.5+shore/64.,0.,1.),edge,paving,0.))


static func _box(p: Vector2, center: Vector2, extent: Vector2) -> float:
	var q := (p-center).abs()-extent
	return q.max(Vector2.ZERO).length()+minf(maxf(q.x,q.y),0)


func bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("field_map",terrain)
	if zone=="city": mat.set_shader_parameter("depth_map",courtyard)
	elif courtyard: mat.set_shader_parameter("court_map",courtyard)
	mat.set_shader_parameter("land_size",Vector2(size))
	mat.set_shader_parameter("zone",ZONES.find(zone))
	mat.set_shader_parameter("bridge",Vector4(deck.position.x,deck.position.y,deck.end.x,deck.end.y))
	mat.set_shader_parameter("grain_map",grain)
	mat.set_shader_parameter("noise_map",noise)
	mat.set_shader_parameter("basin_map",basins)


func wet(point: Vector2, level: float, rain: float) -> bool:
	if deck.has_point(point):
		return false
	if window:
		var d := _height_at(point)
		if d < (level-.55)*20.: return true
	elif zone in ["city","garden"]:
		var cell := Vector2i((point/SAMPLE).round()).clamp(Vector2i.ZERO,grid.get_size()-Vector2i.ONE)
		var edge := point.min(Vector2(size)-point)
		var dist := (grid.get_pixelv(cell).r-.5)*64.
		if zone=="city" and point.y<Capital.BRIDGE_CENTER.y and minf(edge.x,edge.y)<0.:
			dist = minf(dist,minf(edge.x,edge.y)+7.)
		if dist<(level-.55)*20.: return true
	return rain > .01 and puddle_at(point,rain) and not drains_to_water(point)


func _height_at(point: Vector2) -> float:
	if window.covers(point):
		return (window.read(point.floor()).r-.5)*192.
	return (window.land.climate(point.x,point.y).r-.5)*192.


## 水位在脚底之上多少个原画像素。雨洼只反光，不会淹没靴子。
func immersion(p: Vector2, level: float) -> float:
	if not window or deck.has_point(p): return 0.
	var d := (level-.55)*20.-_height_at(p)
	if d<=0.: return 0.
	return roundf(smoothstep(0.,24.,d)*(12.+10.*level))


func drains_to_water(p: Vector2) -> bool:
	p = p.floor()
	if not window:
		var cell := Vector2i((p/SAMPLE).round()).clamp(Vector2i.ZERO,grid.get_size()-Vector2i.ONE)
		if zone in ["city","garden"]:
			var edge := p.min(Vector2(size)-p)
			return minf(edge.x,edge.y)<20. or (grid.get_pixelv(cell).r-.5)*64.<26.
		return grid.get_pixelv(cell).a>.5
	if deck.grow(18.).has_point(p) or _height_at(p)<48.: return true
	for offset in [Vector2(-26,0),Vector2(26,0),Vector2(0,-26),Vector2(0,26),
			Vector2(-18,-18),Vector2(18,-18),Vector2(-18,18),Vector2(18,18)]:
		if _height_at(p+offset)<18.: return true
	return false


func foot_material(p: Vector2, level: float, rain: float, cover: float) -> String:
	# 只在落脚时读取世界坐标，不随视角、屏幕缩放或图块切换改变取样位置。
	p = p.floor()
	if zone == "arena":
		return "stone"
	if wet(p, level, rain):
		return "wade" if wet(p, level, 0.) else "puddle"
	if cover > 0. and _snow_at(p, cover):
		return "snow"
	if deck.has_point(p):
		return "stone" if zone=="city" else "wood"
	if zone=="city" and Capital.LANDING.has_point(p):
		return "dirt" if absf(p.x-Capital.BRIDGE_CENTER.x)<36. else "grass"
	if window:
		return _wild_footing(p, level)
	if zone=="garden":
		if p.distance_to(Park.CENTER)<57.: return "stone"
		return "dirt" if Park.on_trail(p)<0. and Park.water_distance(p)>14. else "grass"
	if zone == "home":
		return "dirt" if is_instance_valid(_home) and _home._is_plot(Yard.cell_at(p)) else "grass"
	var cell := Vector2i((p/SAMPLE).round()).clamp(Vector2i.ZERO,grid.get_size()-Vector2i.ONE)
	return "stone" if grid.get_pixelv(cell).b > .5 else "grass"


## 与 surface.gdshaderinc 的 field() 一致，在重复纹理上做双线性取样。
static func _field_at(p: Vector2) -> float:
	var q := p.posmod(512.)
	var a := Vector2i(q.floor())
	var b := (a + Vector2i.ONE) % 512
	var f := q - Vector2(a)
	var top := lerpf(_noise_image.get_pixelv(a).r, _noise_image.get_pixel(b.x, a.y).r, f.x)
	var bottom := lerpf(_noise_image.get_pixel(a.x, b.y).r, _noise_image.get_pixelv(b).r, f.x)
	return lerpf(top, bottom, f.y)


static func _snow_at(p: Vector2, cover: float) -> bool:
	# 与 snow_mask() 共用 2×2 雪斑，融雪时允许相邻的两步踩在不同地表。
	var s := (p / 2.).floor() * 2.
	var r := Vector3(s.x, s.y, s.x) * Vector3(.1031, .11369, .13787)
	r -= r.floor()
	r += Vector3.ONE * r.dot(Vector3(r.y, r.z, r.x) + Vector3.ONE * 19.19)
	var speck := fposmod((r.x + r.y) * r.z, 1.)
	return _field_at(s * 1.43) * .71 + _field_at(s * 6.) * .24 + speck * .05 >= 1.02 - cover * .97


func _wild_footing(p: Vector2, level: float) -> String:
	var c := window.read(p) if window.covers(p) else window.land.climate(p.x, p.y)
	var height := (c.r - .5) * 192.
	# 低潮时露出的石沿和后面的沙滩是两种声音。坡面宽度不依赖镜头朝向。
	if c.a > .5 and height < 51.:
		var dx := _height_at(p + Vector2(4,0)) - _height_at(p - Vector2(4,0))
		var dy := _height_at(p + Vector2(0,4)) - _height_at(p - Vector2(0,4))
		var slope := clampf(Vector2(dx,dy).length() / 8., .70, 3.2)
		var lip := 7.8 + floorf(_field_at(p * 2.7) * 4.) - level * 1.9
		if height - (level - .55) * 20. < lip * slope:
			return "stone"
	if height < lerpf(58., 40., c.a):
		return "sand"
	# soil.gdshader 按湿度与噪声混合沙丘、弯曲土路和林地。
	var mass := _field_at(p * .59) * .64 + _field_at(p * 1.9) * .14 + _basin_at(p) * .22
	var moisture := c.g + (mass - .5) * .10
	if (1. - smoothstep(.414, .465, moisture)) * smoothstep(.50, .55, c.b) > .5:
		return "sand"
	var center := 30. * sin((p.x + 227.) * .008) * smoothstep(-180., 40., p.x)
	var width := 12. - (mass - .5) * 28. - smoothstep(280., 680., absf(p.x)) * 36.
	if p.x > -860. and p.x < 694. and absf(p.y - center) < width:
		return "dirt"
	return "leaves" if moisture > .5475 else "grass"


func bed_mix(p: Vector2) -> Vector2:
	if zone=="garden":
		return Vector2(.55,.48*(1.-smoothstep(8.,170.,Park.water_distance(p))))
	if zone=="city" and p.y>Capital.QUAY-130.:
		var river := 1.-smoothstep(100.,242.,absf(p.y-Capital.BRIDGE_CENTER.y))
		return Vector2(.09+.44*smoothstep(Capital.BRIDGE_CENTER.y,Capital.BANK+50.,p.y),river*.72)
	if not window:
		return Vector2(.21 if zone=="home" else .09,0.)
	var c := window.land.climate(p.x,p.y)
	var trees := smoothstep(.504,.602,c.g)
	var water := 1.-smoothstep(.3,.88,c.r)
	return Vector2(trees*(1.-water),water*lerpf(1.,.54,c.a))


static var _noise_image: Image


static func _basin_at(point: Vector2) -> float:
	var uv := Vector2i(point.floor().posmod(512))
	return _basin_image.get_pixelv(uv).r * .67 + _noise_image.get_pixelv(uv).r * .33


static func puddle_at(point: Vector2, rain: float) -> bool:
	return _basin_at(point) >= .89 - .215*rain


func make_tiles(parent: Node) -> void:
	if zone!="city": return
	# 铺装高光和格心共用一组朝向。静态格序上传一次，转镜时不再逐个回写 11520 个实例。
	var tile := QuadMesh.new()
	tile.size = Vector2(32,16)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.use_custom_data = true
	batch.mesh = tile
	var columns := size.x/TILE
	batch.instance_count = columns*(size.y/TILE)
	var extent := ceilf(Vector2(size).length()*Lens.SCALE)+TILE
	batch.custom_aabb = AABB(Vector3(-extent,-extent,-1),Vector3(extent*2.,extent*2.,2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4984
	for i in batch.instance_count:
		var center := Vector2i(i%columns,i/columns)*TILE+Vector2i.ONE*(TILE/2)
		var data := grid.get_pixelv(center/SAMPLE)
		batch.set_instance_transform_2d(i,Transform2D.IDENTITY)
		batch.set_instance_custom_data(i,Color(rng.randf(),data.g,data.b,data.r))
	_tiles = MultiMeshInstance2D.new()
	_tiles.name = "LogicalDiamonds"
	_tiles.multimesh = batch
	var m := ShaderMaterial.new()
	m.shader = preload("res://tools/pixel/diamonds.gdshader")
	m.set_shader_parameter("zone",ZONES.find(zone))
	m.set_shader_parameter("columns",columns)
	m.set_shader_parameter("tile",float(TILE))
	_tiles.material = m
	parent.add_child(_tiles)


func project(lens,source: Vector3) -> void:
	if window:
		window.project(lens.focus,lens.zoom)
		return
	if not _tiles: return
	var t: Transform2D = lens.world_to_view
	_tiles.position = t.origin.round()
	_tiles.scale = Vector2.ONE * lens.zoom
	var rotated := not is_equal_approx(lens.bearing,_last_angle)
	if rotated:
		_last_angle = lens.bearing
		_tiles.material.set_shader_parameter("east",t.x/lens.zoom)
		_tiles.material.set_shader_parameter("south",t.y/lens.zoom)
	if rotated or source!=_last_sun:
		_last_sun = source
		# 在未压缩的地面上计算迎光棱，格心仍按原镜头的俯角显示。
		var ray := t.basis_xform(Vector2(source.x,source.y))
		ray.y /= Lens.PITCH
		ray = ray.normalized()/Lens.SCALE
		_tiles.material.set_shader_parameter("key_light",Vector3(ray.x,ray.y,source.z))
