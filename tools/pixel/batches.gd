extends RefCounted
## 场景、阴影和倒影从相同的脚点和纹理矩形批绘。透明图块按脚底纵坐标排序。
## 仅在有角色的深度处分段，解决单个 MultiMesh 无法和玩家交错的问题。
const Atlas := preload("res://tools/pixel/atlas.gd")
const Bridge := preload("res://tools/pixel/stone_bridge.gd")
const Park := preload("res://tools/world/garden.gd")
const Halls := preload("res://tools/pixel/halls.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const Clock := preload("res://tools/sky_clock.gd")
const Lamps := preload("res://tools/pixel/lamps.gd")
const Targeting := preload("res://tools/combat/targeting.gd")
const Capital := preload("res://tools/capital.gd")
const Yard := preload("res://tools/world/yard.gd")
const Land := preload("res://tools/world/land.gd")
const VISIBLE := Rect2(-260,-92,1160,772)
const FLEX := ["flag","reeds","rush","flowers","fern","dry","home_flower","saffron","bluebell","azalea"]
const LAMP := Vector2(0,-34)
# 灯池半径、灯芯高度均为 1× 画幅像素，功率以独立灯柱为 1。安澜居按固定画幅计。
const LAMP_RADIUS := 65.
const BRIDGE_RADIUS := 56.
const BRIDGE_POWER := .94
const EAVE_RADIUS := 45.
const EAVE_POWER := .84
const WINDOW_RADIUS := 62.
const WINDOW_HEIGHT := 52.
const WINDOW_POWER := .46
const HOME_RADIUS := 38.
const HOME_POWER := .92
const BURST_RADIUS := 52.
const BURST_HEIGHT := 20.
const BURST_POWER := .62
const TIDE_RADIUS := 67.
const TIDE_HEIGHT := 19.
const FIRE_RADIUS := 38.
const FIRE_HEIGHT := 13.
const STRIKE_FADE := .18 # 秒，接触前后短促照亮，只取已有动作相位。
const TIDE_FADE := .35 # 剩余秒数，随涨潮和燃烧各自的状态结束而熄灭。
const FIRE_FADE := .22
const SNAP_MINUTES := 3. # 跳时、读档时直接在新时间选灯，不重演过渡。
const SUN_STEP := 1. # 游戏分钟。最高处每次约移动一个高度图像素，避免 60 Hz 重绘整张屋架。
const HAZE_STEP := .01 # 云雨过渡的采样步长。
const YARD_CAST := .52 # 固定俯视院落的像素高度换算，控制台基附近的投影距离。
const TRAVELER_HEIGHT := 52. # 世界单位，只取身体重心以下，避免武器把影子拉过墙。
const SPIRIT_HEIGHT := 22.
const BODY_RADIUS := 7.
const BRIDGE_INSET := 1. # 与石栏内侧留一单位的余量。
const RAIL_X := [-Bridge.RAIL,Bridge.RAIL]
const LAMP_Y := [-Bridge.LAMP_Y,Bridge.LAMP_Y]
const VENDORS := ["seller","keeper"]

## 每棵树的静态叶簇只解算一次。正面、倒影和投影共用局部锚点和行波相位。
class Crown:
	var local: Array[Transform2D] = []
	var style := PackedColorArray()
	var uv := PackedColorArray()

	func _init(item: Dictionary) -> void:
		for leaf in item.art.parts:
			var size: Vector2 = leaf.size
			local.append(Transform2D(Vector2(size.x,0),Vector2(0,size.y),size*.5-Vector2(leaf.anchor)))
			var phase: float = item.wave + leaf.center.x*signf(item.scale.x)*.037 + leaf.center.y*.011
			style.append(Color(.35 if item.flip else .65,fposmod(phase/TAU,1.),0.,1.))
			uv.append(leaf.uv)

	func project(mm: MultiMesh,index: int,basis: Transform2D,tint: Color) -> int:
		for j in local.size():
			var c := style[j]
			c.b = tint.b
			c.a = tint.a
			mm.set_instance_transform_2d(index,basis*local[j])
			mm.set_instance_color(index,c)
			mm.set_instance_custom_data(index,uv[j])
			index+=1
		return index

var sheet
var _halls: Halls
var _sun_basis := Transform2D.IDENTITY
var _cast_basis := Transform2D.IDENTITY
var _yard_basis := Transform2D.IDENTITY
var sunlight := Vector3.ZERO
var lamps := Lamps.new()
var lights: PackedVector4Array:
	get: return lamps.lights
var _last_minute := -INF
var _last_bearing := 0.
var _last_zoom := 1.
var _last_focus := Vector2.INF
var _ink: Array[ShaderMaterial] = []
var _planes: Array[MultiMeshInstance2D] = []
var _reflection: MultiMeshInstance2D
var _shadow: MultiMeshInstance2D
var _bodies: MultiMeshInstance2D
var _deck: MultiMeshInstance2D
var _body_ink := ShaderMaterial.new()
var _body_keys := PackedVector4Array()
var _deck_keys := PackedVector4Array()
var _last_ground := Transform2D.IDENTITY
var _last_density := Vector2.ZERO
var _last_cast := Vector2.INF
var _frame: Node2D
var _items: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _zone: String
var _player_feet := Vector2.ZERO
var _target_feet := Vector2.ZERO
var _neighbors := PackedVector2Array()
var _yard_layers: Array[Node] = []
var _yard_batches := {}
var _dirty_rows := {}
var _pan := Vector2.ZERO
var _pack := QuadMesh.new()
var _city: bool
var _local_foot := Vector2.ZERO
var _companion_foot := Vector2.INF
var _scene: Node2D
var _sorted: Array[Dictionary] = []
var _pages := {}
var _last_key := Vector2i.MAX
var _radius := 0
var _order: Array[int] = []
var _prior_order: Array[int] = []
var _prior_neighbors := PackedVector2Array()
var _prior_target := Vector2.INF


func _init(frame: Node2D, ground, scene: Node2D, mirror: SubViewport, floor_view: SubViewport) -> void:
	_frame = frame
	_scene = scene
	_zone = ground.zone
	_city = _zone=="city"
	sheet = Atlas.get_sheet(_city)
	if _city or _zone=="garden":
		_halls = Halls.new(_zone=="garden")
		_frame.add_child(_halls)
	_pack.size = Vector2.ONE
	for i in 3:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://tools/pixel/sprite.gdshader")
		mat.set_shader_parameter("pass_id",i)
		mat.set_shader_parameter("garden",_zone=="home")
		mat.set_shader_parameter("frost",sheet.winter)
		mat.set_shader_parameter("noise_map",ground.noise)
		if _halls:
			mat.set_shader_parameter("halls", _halls.mirror.get_texture() if i==1 else _halls.get_texture())
			mat.set_shader_parameter("hall_shadows", _halls.sun.get_texture())
		_ink.append(mat)
	_rng.seed = 3186+ground.ZONES.find(_zone)
	_populate(ground)
	_body_ink.shader = preload("res://tools/pixel/actor_shadow.gdshader")
	_bodies = _batch(floor_view,2,0)
	_bodies.material = _body_ink
	if _city:
		_deck = _batch(frame,2,0)
		_deck.material = _body_ink
	if _zone=="home":
		_scene.row_changed.connect(_mark_row)
		for at in _scene._occupied: _mark_row(at.y)
		_yard_layers = [_frame,mirror,floor_view]
		return
	_reflection = _batch(mirror,1,0)
	_shadow = _batch(floor_view,2,0)


func _batch(parent: Node,pass_id: int,z: int) -> MultiMeshInstance2D:
	var plane := MultiMeshInstance2D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = _pack
	mm.instance_count = 16
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-200,-260,-1),Vector3(1080,900,2))
	plane.multimesh = mm
	plane.texture = sheet.dry
	plane.material = _ink[pass_id]
	plane.name = ["Scenery","InvertedScenery","CastShadows"][pass_id]
	plane.z_index = z
	parent.add_child(plane)
	return plane


func _put(kind: String, at: Vector2, flip := false, variant := -1) -> Dictionary:
	var index := _rng.randi_range(0,999) if variant<0 else variant
	var item := {"kind":kind,"at":at,"flip":flip,"slot":index,
		"flex":float(kind in FLEX),"seed":_rng.randf(),"building":false}
	_items.append(item)
	return item


func _populate(ground) -> void:
	match _zone:
		"wild":
			var deck: Rect2 = ground.deck
			for y in [deck.position.y+1,deck.end.y-1]:
				for i in 8:
					var pos := Vector2(lerpf(deck.position.x+1,deck.end.x-1,float(i)/7.),y)
					_put("lamp" if i%7==0 else "post",pos)
			return
		"home":
			# 围墙以内不预置装饰树。整块草场均由玩家布置。
			return
		"city":
			_capital()
			_portal(Capital.NORTH,Capital.BOARD)
			for side in [-1,1]:
				_put("peach",Vector2(960+side*219,138))
				for i in 3:
					_put("azalea" if i%2 else "saffron",Vector2(960+side*(232+i*29),139+i*6))
			_put("peach",Vector2(816,157))
			_put("flowers",Vector2(837,179))
		"garden":
			_portal(Park.GATE,Park.BOARD)
			_meadow()


func _stream(lens) -> void:
	var key := Land.key(lens.focus)
	# 最低倍率及斜转视角的四角外，再给可探入画面的树冠预留空间。
	var radius := ceili((360./lens.zoom+156.)/Land.CHUNK)
	if _last_key==key and radius==_radius:
		return
	_last_key = key
	_radius = radius
	var keep := {}
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var k := key+Vector2i(x,y)
			keep[k] = true
			if _pages.has(k):
				continue
			var items: Array[Dictionary] = []
			for prop in _scene.land.props(k):
				var item: Dictionary = prop.duplicate()
				item.flex = float(prop.kind in FLEX)
				item.building = false
				items.append(item)
			_pages[k] = items
	for k in _pages.keys():
		if not keep.has(k):
			_pages.erase(k)
	keep.merge(_scene.chunks)
	_scene.land.trim(keep)


func _sign(title: String) -> Label:
	const UI := preload("res://tools/harbor_ui.gd")
	var width := maxf(50,title.length()*11+13)
	# Control 会把位置吸附到界面整格。用世界节点承接镜头的输出像素位移。
	var pin := Node2D.new()
	_frame.add_child(pin)
	var label := UI.label(pin,Rect2(0,0,width,17),title,10,Color("ffe8ac"),HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_stylebox_override("normal",UI.box(Color("37232bed"),Color("d5ac63"),0))
	label.z_index = 3270
	DisplayConfig.adapt(label,Vector2(.5,.5))
	return label


func _capital() -> void:
	for i in Capital.GATES.size():
		var gate: Dictionary = Capital.GATES[i]
		var point: Vector2 = gate.at
		var base := Capital.base(gate)
		var building := _put(gate.title,base.get_center())
		building.building = true
		building.passable = gate.action == "arch"
		building.windows = gate.action not in ["arch","notice","altar"]
		building.art = Halls.tile(i)
		building.sources = Halls.lamps[i]
		building.span = base.size.x
		building.depth = base.size.y
		building.sign = _sign(gate.title)
		building.gate = point
		for side in [-1,1]:
			_put("lamp",point+Vector2(side*(base.size.x*.5-4.),5))
		if gate.action in ["shop","pc"]:
			_put("seller" if gate.action=="shop" else "keeper",point+Vector2(-32,21))
	for area in Capital.POOLS:
		for i in 8:
			var pos: Vector2 = area.position+Vector2(22+i*34,_rng.randi_range(13,86))
			_put("lotus" if i%3 else "reeds",pos)
		for side in [-1,1]:
			var x: float = area.get_center().x+side*152
			_put("birch",Vector2(x,area.position.y-13))
			_put("shrub",Vector2(x,area.end.y+5))
			_put("flowers",Vector2(x+19,area.end.y+12))
	for side in [-1,1]:
		for depth in [-1,1]:
			var p := Capital.CENTER + Vector2(side*134,depth*131)
			_put("lamp",p)
			_put("flag",p+Vector2(side*21,depth*12))
			_put("shrub",p+Vector2(side*37,depth*9))
			_put("flowers",p+Vector2(side*22,depth*23))
		for j in 4:
			var x: float = 960+side*(245+168*j)
			_put("cypress",Vector2(x,182))
			_put("birch" if j%2 else "oak",Vector2(x,1094))
			_put("flowers",Vector2(x+14,1100))
		for y in [300,471,625,792,955]:
			_put("cypress" if y%2 else "oak",Vector2(960+side*844,y))
			_put("shrub",Vector2(960+side*825,y+12))
		for y in [347,912]:
			_put("birch" if y==347 else "cypress",Vector2(960+side*178,y))
			_put("shrub",Vector2(960+side*194,y+14))
			_put("flowers",Vector2(960+side*167,y+13))
		for y in [260,855,1080]:
			_put("flag",Vector2(960+side*119,y))

	_bridge()


func _portal(gate: Vector2,board: Vector2) -> void:
	var first := Capital.GATES.size()+2 if _city else 0
	for n in 2:
		var doorway := n==0
		var title: String = (Capital.GARDEN.title if _city else "返回皇城") if doorway else Capital.REGISTER.title
		var point := gate if doorway else board
		var item := _put(title,point)
		item.building=true
		item.passable=doorway
		item.clearance=Park.CLEAR*.5
		item.art=Halls.tile(first+n)
		item.sources=_halls.site_lamps(first+n)
		var size: Vector2 = Park.GATE_SIZE if doorway else Park.BOARD_SIZE
		item.span=size.x
		item.depth=size.y
		item.sign=_sign(title)
		item.gate=point+Vector2(0,(size.y*.5+14.)*(1. if _city else -1.))


func _meadow() -> void:
	for lamp in Park.LAMPS: _put("lamp",lamp)
	for i in Park.BLOSSOMS.size():
		var point: Vector2 = Park.BLOSSOMS[i]
		_put("peach" if i%4!=0 else "oak",point)
		_put("shrub",point+Vector2(20,1))
		_put("azalea",point+Vector2(-17,9))
	for pond: Vector4 in Park.PONDS:
		for k in 15:
			var angle := TAU*k/15.
			var at := Vector2(pond.x,pond.y)+Vector2(cos(angle)*pond.z,sin(angle)*pond.w)*_rng.randf_range(.67,.92)
			if k%3!=0: _put("lotus" if k%2 else "reeds",at)
	for i in 42:
		var at := Vector2(_rng.randf_range(94.,1242.),_rng.randf_range(111.,845.))
		if Park.on_trail(at)<22. or Park.water_distance(at)<23. or at.distance_to(Park.SPAWN)<85.: continue
		var tone: String = ["azalea","saffron","bluebell"][i%3]
		for j in _rng.randi_range(2,5):
			_put(tone,at+Vector2(_rng.randf_range(-39.,39.),_rng.randf_range(-13.,13.)))
		if i%4==0: _put("rock",at+Vector2(22,7))
	for side in [-1.,1.]:
		for j in 5:
			var at := Park.GATE+Vector2((89.+j*25.)*side,2.+sin(j)*6.)
			_put("azalea" if j%2 else "saffron",at)
			_put("shrub",at+Vector2(0,10))
	# 林缘收住可行走边界，留出门前视野，草地向远处连续延伸。
	for i in 49:
		var span: Vector2 = Park.BOUNDS.size
		var edge := i*2.*(span.x+span.y)/49.
		var p := Park.BOUNDS.position
		if edge<span.x: p+=Vector2(edge,-8)
		elif edge<span.x+span.y: p+=Vector2(span.x+8.,edge-span.x)
		elif edge<2.*span.x+span.y: p+=Vector2(2.*span.x+span.y-edge,span.y+12.)
		else: p+=Vector2(-5.,2.*(span.x+span.y)-edge)
		p+=Vector2(_rng.randi_range(-8,8),_rng.randi_range(-8,8))
		if p.y>803. and (absf(p.x-Park.GATE.x)<260. or absf(p.x-Park.BOARD.x)<285.): continue
		_put(["oak","peach","birch","cypress"][i%4],p)
		_put("shrub",p+Vector2(15,10))
		_put("flowers",p-Vector2(8,-21))


func _bridge() -> void:
	for layer in 2:
		var item := _put(Capital.EXIT.title if layer==0 else "望潮桥石栏",Capital.BRIDGE_CENTER)
		item.building = true
		item.bridge = layer
		item.art = Halls.tile(Capital.GATES.size()+layer)
		item.gate = Capital.EXIT.at
		item.sign = _sign(Capital.EXIT.title+" · 出城") if layer==0 else null
	# 南岸留出清晰的远行官道，林缘与路标都在可行走区域以外。
	for side: float in [-1.,1.]:
		for j in 9:
			var dx := 222.+j*88.+_rng.randi_range(-13,13)
			var point := Vector2(960.+side*dx,Capital.BANK+56.+_rng.randi_range(0,26))
			_put(["birch","oak","cypress"][j%3],point)
			_put("shrub",point+Vector2(side*21.,14.))
			_put("flowers",point+Vector2(-side*17.,12.))
		for j in 7:
			var dx := 127.+j*118.+_rng.randi_range(-37,37)
			var north := Vector2(960.+side*dx,Capital.QUAY+_rng.randi_range(17,37))
			var south := Vector2(960.+side*(dx+36.),Capital.BANK-_rng.randi_range(22,51))
			_put("reeds" if j%3==1 else "lotus",north)
			_put("lotus" if j%2 else "reeds",south)
			if j%3==0: _put("reeds",south+Vector2(20*side,6))
			if j%2==1: _put("lotus",north-Vector2(22*side,-16))
		for j in 4:
			_put("shrub",Vector2(960.+side*(95.+j*22.),Capital.LANDING.position.y+40.+j*8.))
		_put("flowers",Vector2(960.+side*116.,Capital.LANDING.position.y+27.))
		_put("flag",Vector2(960.+side*79.,Capital.LANDING.position.y+22.))
		for row in 3:
			for j in 9:
				var dx := 134.+j*110.+_rng.randi_range(-16,21)
				var dy := 1620.+row*109.+_rng.randi_range(-32,32)
				_put(["oak","birch","cypress"][posmod(j+row,3)],Vector2(960.+side*dx,dy))


func _sort_y(a: Dictionary,b: Dictionary) -> bool:
	return a.y < b.y


## 纵轴指向光源，原画脚点以上的像素落在它的反方向。横轴也投影，侧光时树冠不塌成线。
static func cast_basis(lens: Lens,source: Vector2) -> Transform2D:
	var lateral := source.normalized().orthogonal()
	if lens.room_size==Vector2.ZERO: lateral /= Lens.SCALE
	var view := lens.world_to_view
	return Transform2D(view.basis_xform(lateral)/lens.zoom,view.basis_xform(source)/lens.zoom,Vector2.ZERO)


## 从脚点往外找第一面墙。先在世界平面裁掉影长，屋架透明时也不会穿过门柱。
static func clip_cast(foot: Vector2,ray: Vector2,walls: Array) -> float:
	var reach := 1.
	var bounds := Rect2(foot,ray).abs()
	for wall: Rect2 in walls:
		if not bounds.intersects(wall,true): continue
		var start := wall.position-foot
		var end := wall.end-foot
		var x := Vector2(start.x,end.x)/ray.x if absf(ray.x)>.0001 else Vector2(-1,2)
		var y := Vector2(start.y,end.y)/ray.y if absf(ray.y)>.0001 else Vector2(-1,2)
		var enter := maxf(minf(x.x,x.y),minf(y.x,y.y))
		if enter>=0. and enter<=minf(maxf(x.x,x.y),maxf(y.x,y.y)):
			reach = minf(reach,enter)
	return reach


func _prepare_bodies(plane: MultiMeshInstance2D,keys: PackedVector4Array,count: int,dirty: bool) -> void:
	var mm := plane.multimesh
	if count>mm.instance_count:
		mm.instance_count = maxi(count,mm.instance_count*2)
		dirty = true
	if keys.size()!=mm.instance_count:
		keys.resize(mm.instance_count)
		dirty = true
	if dirty: keys.fill(Vector4.INF)


func _body(lens: Lens,actor: Node2D,foot: Vector2,at: Vector2,deck: bool,index: int) -> void:
	var hero := actor.is_in_group("player")
	var radius := BODY_RADIUS if hero else 6.
	if actor.is_in_group("monsters"): radius = clampf(actor.hit_radius*.53,6.,18.)
	var height := TRAVELER_HEIGHT if hero else maxf(SPIRIT_HEIGHT,radius*2.5)
	var keys := _deck_keys if deck else _body_keys
	var key := Vector4(foot.x,foot.y,radius,height)
	if keys[index]==key: return
	keys[index]=key
	var ray := -Vector2(sunlight.x,sunlight.y)*height
	if deck:
		# 向两侧及桥头收束，两个端点各自采样拱高，不能按水面高度平移整段影子。
		var half := Capital.CLEAR_WIDTH*.5-BRIDGE_INSET
		radius = minf(radius,maxf(.5,half-absf(foot.x-Capital.BRIDGE_CENTER.x)))
		var span := Vector2(half,Capital.BRIDGE.size.y*.5)-Vector2.ONE*radius
		var delta := foot-Capital.BRIDGE_CENTER
		var limit := ((span-delta*ray.sign())/ray.abs().max(Vector2(.0001,.0001))).min_axis_index()
		ray *= clampf((span[limit]-delta[limit]*signf(ray[limit]))/maxf(absf(ray[limit]),.0001),0.,1.)
	elif _city or _zone=="garden":
		ray *= clip_cast(foot,ray,Capital.BLOCKS if _city else Park.WALLS)
	var end: Vector2 = Capital.project_feet(lens,foot+ray) if deck else at+lens.world_to_view.basis_xform(ray)
	var side := lens.world_to_view.basis_xform(ray.normalized().orthogonal())*radius*2.
	var back := at-(end-at).limit_length(radius*lens.zoom*.6)
	var center := (end+back)*.5
	if not deck: center -= _pan
	var plane := _deck if deck else _bodies
	plane.multimesh.set_instance_transform_2d(index,Transform2D(side,end-back,center))


func daylight() -> Vector3:
	var at := Clock.START if _zone=="arena" else snappedf(GameState.sky.minutes,SUN_STEP)
	return Clock.sunlight(at,snappedf(Weather.clouds,HAZE_STEP),
		snappedf(Weather._rain,HAZE_STEP),snappedf(Weather.snow,HAZE_STEP))


func project(lens,actors: Array,source: Vector3,dt := 0.) -> void:
	sunlight = source
	_cast_basis = cast_basis(lens,Vector2(sunlight.x,sunlight.y))
	_ink[2].set_shader_parameter("direct",sunlight.z)
	for m in _ink:
		m.set_shader_parameter("snow_cover",Weather.cover)
		m.set_shader_parameter("wind",Weather.wind)
		m.set_shader_parameter("clock",Weather._elapsed)
	_pan = lens.residual
	var player := _scene.get_node("Player")
	_local_foot = player.visual_position()+Capital.FEET
	_player_feet = Capital.project_feet(lens,_local_foot) if _city else lens.project(_local_foot)
	var evening := maxf(Weather._night,Weather.warmth*.63)
	var instant := absf(GameState.sky.minutes-_last_minute)>SNAP_MINUTES or absf(lens.zoom-_last_zoom)>.25 \
		or absf(angle_difference(_last_bearing,lens.bearing))>PI*.25 or _last_focus.distance_to(lens.focus)>128.
	lamps.begin(_player_feet,_pan,evening,dt,instant)
	_last_minute = GameState.sky.minutes
	_last_bearing = lens.bearing
	_last_zoom = lens.zoom
	_last_focus = lens.focus
	var target: Node2D = player.locked_enemy
	if _halls:
		# 和平地图优先为观赏目标或当前伙伴留出可见区域。
		target = _scene._watching if _zone=="garden" and is_instance_valid(_scene._watching) else _scene.get_node_or_null("Pet")
		if target and not target.is_visible_in_tree(): target = null
		_companion_foot = target.global_position + Capital.FEET if target else Vector2.INF
	_target_feet = Vector2(-1000,-1000)
	if target:
		_target_feet = Capital.project_feet(lens,_companion_foot) if _city else lens.project(target.global_position+Capital.FEET)
	_ink[0].set_shader_parameter("traveler",_player_feet-Vector2(0,39)*lens.zoom)
	_ink[0].set_shader_parameter("focus_target",_target_feet-Vector2(0,14)*lens.zoom)
	_ink[0].set_shader_parameter("magnification",lens.zoom)
	if _halls:
		_halls.project(lens.bearing, Weather.cover, evening,sunlight)
		_sun_basis.x = lens.world_to_view.x/Halls.SUN_SCALE
		_sun_basis.y = lens.world_to_view.y/Halls.SUN_SCALE
	var facing := Vector2(lens.world_to_view.x.y,lens.world_to_view.y.y).normalized()
	_order.clear()
	var cast := Vector2(sunlight.x,sunlight.y)
	# 窗口分辨率变化会改变 snap_pixel 的格距，即使相机的投影矩阵没变。
	var moved: bool = _last_ground!=lens.world_to_view or _last_density!=lens.density
	var dirty: bool = moved or _last_cast!=cast
	_last_ground = lens.world_to_view
	_last_density = lens.density
	_last_cast = cast
	_body_ink.set_shader_parameter("strength",sunlight.z)
	_prepare_bodies(_bodies,_body_keys,actors.size(),dirty)
	if _city: _prepare_bodies(_deck,_deck_keys,actors.size(),dirty)
	var low := 0
	var high := 0
	var bridge_z := 0
	var bounds := Rect2(Vector2.ZERO,Vector2(Lens.FRAME)).grow(64.*lens.zoom)
	_neighbors.clear()
	for actor in actors:
		var feet: Vector2 = actor.visual_position() if actor.is_in_group("player") else actor.global_position
		var foot := feet+Capital.FEET
		var p: Vector2 = Capital.project_feet(lens,foot) if _city else lens.project(foot)
		if _halls and (_city or actor.is_in_group("player") or actor==target): _neighbors.append(foot)
		var index := clampi(int(p.y),-150,640)
		actor.z_index = -1650+index*2
		if index not in _order:
			_order.append(index)
		if not bounds.has_point(p): continue
		if _zone=="wild" or _zone=="arena": _combat_light(actor,lens,foot,p)
		if _city and Capital.BRIDGE.has_point(foot):
			_body(lens,actor,foot,p,true,high)
			bridge_z = mini(bridge_z,actor.z_index)
			high+=1
		else:
			_body(lens,actor,foot,p,false,low)
			low+=1
	_bodies.multimesh.visible_instance_count = low
	if _city:
		_deck.multimesh.visible_instance_count = high
		_deck.z_index = bridge_z
	if _zone=="home":
		_garden(lens)
		for depth in _yard_batches:
			for p: Vector2 in _yard_batches[depth].lamps:
				var h := -float(Atlas.Art.Cottage.LAMP.y)
				lamps.offer(Vector3(p.x,p.y,h),p+Vector2(0,h),h,HOME_RADIUS,HOME_POWER)
		lamps.finish()
		return
	_order.sort()
	_order.append(1024)
	var key := _last_key
	var radius := _radius
	_sorted.clear()
	for item in _items:
		_project_item(item,lens,facing)
	if _zone=="wild":
		_stream(lens)
		for k in _pages:
			var center: Vector2 = lens.project(Vector2(k*Land.CHUNK)+Vector2.ONE*Land.CHUNK*.5)
			if absf(center.x-320.)>320.+360.*lens.zoom or absf(center.y-180.)>180.+340.*lens.zoom:
				continue
			for item in _pages[k]:
				_project_item(item,lens,facing)
	lamps.finish()
	# 叶簇行波、覆雪、色温都走材质。原地待机不用反复向 GPU 发送整片林冠的三个批次。
	moved = moved or key!=_last_key or radius!=_radius
	var depth_changed := moved or _prior_neighbors!=_neighbors or _prior_target!=_target_feet
	_sorted.sort_custom(_sort_y)
	if dirty or moved: _draw_range(_shadow,_sorted,0,_sorted.size(),2)
	if depth_changed: _draw_range(_reflection,_sorted,0,_sorted.size(),1)
	if not depth_changed and _order==_prior_order: return
	_prior_order.assign(_order)
	_prior_target = _target_feet
	var spare := _prior_neighbors
	_prior_neighbors = _neighbors
	_neighbors = spare
	var start := 0
	var used := 0
	for border in _order:
		var stop := start
		while stop<_sorted.size() and _sorted[stop].y<=border:
			stop+=1
		if stop==start:
			continue
		if used==_planes.size():
			_planes.append(_batch(_frame,0,0))
		var batch := _planes[used]
		batch.z_index = -1651+mini(640,border)*2
		if border==1024:
			batch.z_index = -360
		_draw_range(batch,_sorted,start,stop,0)
		batch.show()
		start = stop
		used+=1
	for i in range(used,_planes.size()):
		_planes[i].hide()


## 家园是固定镜头。每行的正面、影子和倒影只在建造、移除或作物变化后更新。
## 按地基前沿设 z_index；角色穿过田间时只需更新自身深度和遮挡着色器。
func _mark_row(row: int) -> void:
	_dirty_rows[row] = true


func _garden(lens) -> void:
	var cell := Yard.cell_at(_scene.get_global_mouse_position())
	var inspect: bool = (_scene._build_mode or _scene._is_plot(cell)) and not GameState.bag_open
	_ink[0].set_shader_parameter("plot_anchor",lens.project(Yard.center(cell)) if inspect else Vector2(-100,-100))
	if _cast_basis!=_yard_basis:
		_yard_basis = _cast_basis
		for depth in _yard_batches:
			var cached: Dictionary = _yard_batches[depth]
			_draw_range(cached.layers[2],cached.casters,0,cached.casters.size(),2)
	if _dirty_rows.is_empty(): return
	for row in _dirty_rows:
		_sorted.clear()
		var houses: Array[Dictionary] = []
		var y: int = roundi(lens.project(Yard.center(Vector2i(0,row))).y)
		for x in range(Yard.LAND.position.x,Yard.LAND.end.x):
			var sprite: Sprite2D = _scene._occupied.get(Vector2i(x,row))
			if not sprite: continue
			var id: String = sprite.get_meta("yard_item")
			var p: Vector2 = lens.project(sprite.position)
			var art: Dictionary = sheet.item("home_"+id,sprite.get_meta("house_style",0))
			var factor: float = 1. if id in Yard.NATIVE_ART else lens.zoom
			var front := y+18 if id=="house" else y
			var phase := (sprite.position.x-sprite.position.y*.37)*.012
			var item := {"kind":"home_"+id,"art":art,"flip":false,"scale":Vector2.ONE*factor,"screen":p,
				"wave":phase,"tint":Color(float(id=="flower"),fposmod(phase/TAU,1.),
					float(id in ["house","tree"]),front/360.)}
			if id=="house": houses.append(item)
			else: _sorted.append(item)
		_store_row(y)
		_sorted = houses
		_store_row(y+18)
	_sorted.clear()
	_dirty_rows.clear()


func _store_row(depth: int) -> void:
	if _sorted.is_empty() and not _yard_batches.has(depth): return
	if not _yard_batches.has(depth):
		var layers: Array[MultiMeshInstance2D] = []
		for i in 3:
			layers.append(_batch(_yard_layers[i],i,-1651+depth*2 if i==0 else 0))
		_yard_batches[depth] = {"layers":layers,"lamps":PackedVector2Array()}
	var batch: Dictionary = _yard_batches[depth]
	batch.lamps.clear()
	for item in _sorted:
		if item.kind=="home_house":
			var lamp := Atlas.Art.Cottage.LAMP
			for side: int in [-1,1]: batch.lamps.append(item.screen+Vector2(side*lamp.x,lamp.y))
	batch.casters = _sorted.duplicate()
	for i in 3: _draw_range(batch.layers[i],_sorted,0,_sorted.size(),i)


func _project_item(item: Dictionary,lens,facing: Vector2) -> void:
	var p: Vector2 = lens.project(item.at)
	var zoom: float = lens.zoom
	# 屋顶越出屏幕上沿时，水面里仍可能看到屋檐。两边都离开再剔除。
	var bounds := VISIBLE.grow(220.*maxf(0.,zoom-1.))
	if item.building:
		bounds = Rect2(Vector2.ZERO,Vector2(Lens.FRAME)).grow((Halls.ANCHOR.y+2)*zoom)
	if not bounds.has_point(p):
		if item.building and item.sign:
			item.sign.hide()
		return
	if item.has("bridge"):
		_project_bridge(item,lens,p,zoom,facing)
		return
	var art: Dictionary = item.art if item.has("art") else sheet.item(item.kind,item.slot)
	var alpha := 1.0
	var z := p.y
	if item.building:
		# 以地基中心挂接同一座屋架，沿真实朝向判断脚点是否在可见的外墙前。
		for foot in _neighbors:
			var delta: Vector2 = foot-item.at
			if delta.length_squared() > 260.*260.: continue
			if _in_front(delta,item,facing) and absf(lens.project(foot).x-p.x)<(item.span+38.)*zoom:
				z = minf(z, floorf(lens.project(foot).y))
		# 人和精灵先后经过拱券时，门楼仍在两者上方，各自在脚点附近透视。
		if item.passable:
			if _in_passage(_local_foot - item.at, item.depth,item.get("clearance",25.)):
				z = maxf(z, _player_feet.y + 1.)
			if _in_passage(_companion_foot - item.at, item.depth,item.get("clearance",25.)):
				z = maxf(z, _target_feet.y + 1.)
		_position_sign(item,lens,zoom)
		for source: Vector3 in item.sources:
			var visible_side := smoothstep(-.16,.22,facing.y*signf(source.y)) if source.y!=0. else 1.
			if visible_side>0.:
				_light(lens,item.at+Vector2(source.x,source.y),source.z,EAVE_RADIUS,EAVE_POWER*visible_side)
		if item.get("windows",false):
			var face := signf(facing.y)
			var amount := smoothstep(.12,.65,absf(facing.y))
			if amount>0.: _light(lens,item.at+Vector2(0,item.depth*.4*face),WINDOW_HEIGHT,WINDOW_RADIUS,WINDOW_POWER*amount)
	if item.kind=="lamp":
		_light(lens,item.at,-LAMP.y*(1.5 if _city else 1.),LAMP_RADIUS,1.,Lamps.MAIN)
	var dims: Vector2 = art.size
	var base: Vector2 = art.anchor
	var object_scale := 1.
	if item.kind in VENDORS: object_scale = 1.24
	if item.kind=="lamp" and _city: object_scale = 1.5
	if item.kind=="peach" and _zone=="garden" and item.at.y>680.: object_scale=.85
	var rect := Rect2(p-base*zoom*object_scale,dims*zoom*object_scale)
	if not art.parts.is_empty():
		rect = rect.grow_individual(84.*zoom,64.*zoom,84.*zoom,1.)
	if not item.building and not rect.intersects(Rect2(0,0,640,360).grow(8.*zoom)) and not Rect2(0,0,640,360).grow(92.*zoom).has_point(p):
		return
	if z>_player_feet.y and rect.grow(46.*zoom).has_point(_player_feet-Vector2(0,39)*zoom):
		alpha = .12 if item.building else (.06 if not art.parts.is_empty() else .27)
	var flip := -1. if item.flip else 1.
	item.screen = p
	item.y = z
	item.art = art
	item.scale = Vector2(flip,1.) * object_scale * zoom
	var covers_target := z>_target_feet.y and rect.grow(27.*zoom).has_point(_target_feet-Vector2(0,14)*zoom)
	item.tint = Color(.125 if item.building else item.flex,item.seed,float(covers_target),alpha)
	if not art.parts.is_empty() and not item.has("crown"):
		item.wave = (item.at.x - item.at.y*.37) * .012
	_sorted.append(item)


func _position_sign(item: Dictionary,lens,zoom: float) -> void:
	var signpost: Label = item.sign
	var front := Capital.project_feet(lens,item.gate)
	# 檐下已有实体匾。名称放在台阶外的路面，门前有人时避开角色。
	var label_at: Vector2 = lens.snap_pixel(front+Vector2(-signpost.size.x/2.,11.*zoom))
	var proximity := Rect2(_player_feet-Vector2(25,84)*zoom,Vector2(50,92)*zoom)
	if Rect2(label_at,signpost.size).intersects(proximity):
		if absf(front.x-_player_feet.x)>12.*zoom:
			label_at.x = proximity.end.x+3. if front.x>_player_feet.x else proximity.position.x-signpost.size.x-3.
		else:
			label_at.y = _player_feet.y+11.*zoom
	var companion := Rect2(_target_feet-Vector2(23,40)*zoom,Vector2(46,48)*zoom)
	if Rect2(label_at,signpost.size).intersects(companion):
		label_at.y = maxf(proximity.end.y,companion.end.y)+3.
	signpost.get_parent().position = label_at
	signpost.visible = not GameState.bag_open and label_at.y>=29. and label_at.y<336. and front.y>20. \
		and label_at.x>1. and label_at.x+signpost.size.x<639.


func _project_bridge(item: Dictionary,lens,p: Vector2,zoom: float,facing: Vector2) -> void:
	var near_rail: bool = item.bridge==1
	if not near_rail:
		_position_sign(item,lens,zoom)
		for x: float in RAIL_X:
			for y: float in LAMP_Y:
				_light(lens,item.at+Vector2(x,y),Bridge.LAMP_Z,BRIDGE_RADIUS,BRIDGE_POWER,Lamps.MAIN)
	# 按坡高排序，桥面垫在脚下，只有靠镜头的雕栏能遮住脚边。
	var z := p.y
	for foot in _neighbors:
		if not Capital.BRIDGE.has_point(foot): continue
		var y := Capital.project_feet(lens,foot).y
		if near_rail:
			z = maxf(z,ceilf(y)+1.)
		else:
			z = minf(z,floorf(y)-1.)
	if near_rail: z+=.1
	item.screen = p
	item.scale = Vector2.ONE*zoom
	item.y = z
	var covers_player := z>_player_feet.y and facing.dot(_local_foot-item.at)<103.
	var covers_pet := z>_target_feet.y and _companion_foot.is_finite()
	item.tint = Color(.125,item.seed,float(covers_pet),.42 if covers_player else 1.)
	_sorted.append(item)


static func _in_passage(relative: Vector2, depth: float, half_width: float) -> bool:
	return absf(relative.x) < half_width and absf(relative.y) <= depth * .5


static func _in_front(relative: Vector2, item: Dictionary, facing: Vector2) -> bool:
	# 正侧视时忽略近零分量，避免转过正北或正西的一帧误判背墙。
	return (absf(facing.x) > .001 and relative.x*signf(facing.x)>=item.span*.5) \
		or (absf(facing.y) > .001 and relative.y*signf(facing.y)>=item.depth*.5)


func _light(lens: Lens,foot: Vector2,height: float,radius: float,power: float,kind := Lamps.LANTERN) -> void:
	lamps.offer(Vector3(foot.x,foot.y,height),lens.project(foot),height*lens.zoom,radius*lens.zoom,power,kind)


func _combat_light(actor: Node2D,lens: Lens,foot: Vector2,p: Vector2) -> void:
	# 只读动作、涨潮和燃烧的既有状态。客机回放按自己的镜头投影，不为灯光发送事件。
	var zoom := lens.zoom
	var id := actor.get_instance_id() & 0xffffff
	if actor.is_in_group("player"):
		var pose: Node2D = actor.weapon_pose
		if pose.action==pose.SPECIAL:
			var pulse := 1.-smoothstep(.02,STRIKE_FADE,absf(pose.elapsed-pose.contact_time()))
			if pulse>0.:
				var extent := Targeting.reach(pose.weapon,true)*.69 if pose.weapon=="twin_lance" else 16.
				var strike := lens.project(foot+pose.aim*extent)
				var color := 1. if pose.weapon=="twin_lance" else -1.
				lamps.offer(Vector3(id,0,-1),strike,BURST_HEIGHT*zoom,BURST_RADIUS*zoom,color*pulse*BURST_POWER,Lamps.EFFECT)
		if actor.flood_t>0.:
			var tide := smoothstep(0.,TIDE_FADE,actor.flood_t)*(.31+.07*cos(actor.flood_t*4.))
			lamps.offer(Vector3(id,0,-2),p,TIDE_HEIGHT*zoom,TIDE_RADIUS*zoom,-tide,Lamps.EFFECT)
	elif actor.is_in_group("monsters") and actor.has_status("burn"):
		var fire := smoothstep(0.,FIRE_FADE,actor.statuses.burn)*(.47+.04*sin(Weather._elapsed*7.))
		lamps.offer(Vector3(id,0,-3),p,FIRE_HEIGHT*zoom,FIRE_RADIUS*zoom,fire,Lamps.EFFECT)


func _draw_range(plane: MultiMeshInstance2D, items: Array[Dictionary], start: int, end: int, pass_id: int) -> void:
	var mm := plane.multimesh
	var count := end-start
	for i in range(start,end):
		count += items[i].art.parts.size()
	if count>mm.instance_count:
		mm.instance_count = maxi(count,mm.instance_count*2)
	mm.visible_instance_count = count
	var index := 0
	for i in range(start,end):
		var item: Dictionary = items[i]
		var basis := Transform2D.IDENTITY
		basis.x.x = item.scale.x
		basis.y.y = item.scale.y
		if pass_id==1:
			basis.y.y *= -1.
		elif pass_id==2:
			if _halls and item.building:
				basis = _sun_basis
			else:
				basis.x = _cast_basis.x*item.scale.x
				basis.y = _cast_basis.y*item.scale.y
				if _zone=="home": basis.y *= YARD_CAST
				if item.kind=="home_house" or item.kind=="home_fence": basis.x = Vector2.RIGHT
		basis.origin = item.screen if pass_id==0 else item.screen-_pan
		if _halls and item.building and pass_id==2:
			basis.origin += basis.basis_xform(Vector2(Halls.ANCHOR)-Vector2(Halls.SLOT)*.5)
		_instance(mm,index,basis,item.art,item.tint)
		index += 1
		if not item.art.parts.is_empty():
			if not item.has("crown"): item.crown = Crown.new(item)
			var crown: Crown = item.crown
			index = crown.project(mm,index,basis,item.tint)


static func _instance(mm: MultiMesh, index: int, basis: Transform2D, art: Dictionary, tint: Color) -> void:
	var size: Vector2 = art.size
	basis.origin += basis.basis_xform(size*.5-Vector2(art.anchor))
	basis.x *= size.x
	basis.y *= size.y
	mm.set_instance_transform_2d(index,basis)
	mm.set_instance_color(index,tint)
	mm.set_instance_custom_data(index,art.uv)
