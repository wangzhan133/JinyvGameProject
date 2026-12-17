extends RefCounted
## 场景、阴影和倒影从相同的脚点和纹理矩形批绘。透明图块按脚底纵坐标排序。
## 仅在有角色的深度处分段，解决单个 MultiMesh 无法和玩家交错的问题。
const Atlas := preload("res://tools/pixel/atlas.gd")
const Bridge := preload("res://tools/pixel/stone_bridge.gd")
const Park := preload("res://tools/world/garden.gd")
const Halls := preload("res://tools/pixel/halls.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const Capital := preload("res://tools/capital.gd")
const Yard := preload("res://tools/world/yard.gd")
const Land := preload("res://tools/world/land.gd")
const VISIBLE := Rect2(-260,-92,1160,772)
const FLEX := ["flag","reeds","rush","flowers","fern","dry","home_flower","saffron","bluebell","azalea"]
const LAMP := Vector2(0,-34)
const LIGHT_ZONE := Rect2(-61,-61,762,482)

var sheet
var _halls: Halls
var _sun_basis := Transform2D.IDENTITY
var lights := PackedVector4Array()
var _ink: Array[ShaderMaterial] = []
var _planes: Array[MultiMeshInstance2D] = []
var _reflection: MultiMeshInstance2D
var _shadow: MultiMeshInstance2D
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


func project(lens,actors: Array) -> void:
	for m in _ink:
		m.set_shader_parameter("snow_cover",Weather.cover)
		m.set_shader_parameter("wind",Weather.wind)
		m.set_shader_parameter("clock",Weather._elapsed)
	_pan = lens.residual
	var player := _scene.get_node("Player")
	_local_foot = player.visual_position()+Capital.FEET
	_player_feet = Capital.project_feet(lens,_local_foot) if _city else lens.project(_local_foot)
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
		_halls.project(lens.bearing, Weather.cover, maxf(Weather._night, Weather.warmth*.63))
		_sun_basis.x = lens.world_to_view.x/Halls.SUN_SCALE
		_sun_basis.y = lens.world_to_view.y/Halls.SUN_SCALE
	var facing := Vector2(lens.world_to_view.x.y,lens.world_to_view.y.y).normalized()
	var order: Array[int] = []
	_neighbors.clear()
	for actor in actors:
		var feet: Vector2 = actor.visual_position() if actor.is_in_group("player") else actor.global_position
		var foot := feet+Capital.FEET
		var p: Vector2 = Capital.project_feet(lens,foot) if _city else lens.project(foot)
		if _halls and (_city or actor.is_in_group("player") or actor==target): _neighbors.append(foot)
		var index := clampi(int(p.y),-150,640)
		actor.z_index = -1650+index*2
		if index not in order:
			order.append(index)
	if _zone=="home":
		_garden(lens)
		return
	order.sort()
	lights.clear()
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
	_sorted.sort_custom(_sort_y)
	_draw_range(_reflection,0,_sorted.size(),1)
	_draw_range(_shadow,0,_sorted.size(),2)
	var start := 0
	var used := 0
	for border in order+[1024]:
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
		_draw_range(batch,start,stop,0)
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
	lights.clear()
	for depth in _yard_batches:
		for p in _yard_batches[depth].lamps:
			_light(p,38.,.92)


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
	for i in 3: _draw_range(batch.layers[i],0,_sorted.size(),i)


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
	var art: Dictionary = item.art if item.building else sheet.item(item.kind,item.slot)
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
			if source.y*facing.y < -2.: continue
			var lamp: Vector2 = lens.project(item.at+Vector2(source.x,source.y))-Vector2(0,source.z)*zoom
			_light(lamp,45.*zoom,.84)
	if item.kind=="lamp":
		_light(p+LAMP*zoom*(1.5 if _city else 1.),65.*zoom,1.)
	var dims: Vector2 = art.size
	var base: Vector2 = art.anchor
	var object_scale := 1.
	if item.kind in ["seller","keeper"]: object_scale = 1.24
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
	if not art.parts.is_empty():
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
		for x: float in [-Bridge.RAIL,Bridge.RAIL]:
			for y: float in [-Bridge.LAMP_Y,Bridge.LAMP_Y]:
				_light(lens.project(item.at+Vector2(x,y))-Vector2(0,Bridge.LAMP_Z)*zoom,55.*zoom,.94)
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


func _light(p: Vector2, radius: float, power: float) -> void:
	if lights.size()<32 and LIGHT_ZONE.grow(maxf(0.,radius-61.)).has_point(p):
		lights.append(Vector4(p.x,p.y,radius,power))


func _draw_range(plane: MultiMeshInstance2D, start: int, end: int, pass_id: int) -> void:
	var mm := plane.multimesh
	var count := end-start
	for i in range(start,end):
		count += _sorted[i].art.parts.size()
	if count>mm.instance_count:
		mm.instance_count = maxi(count,mm.instance_count*2)
	mm.visible_instance_count = count
	var index := 0
	for i in range(start,end):
		var item: Dictionary = _sorted[i]
		var basis := Transform2D.IDENTITY
		basis.x.x = item.scale.x
		basis.y.y = item.scale.y
		if pass_id==1:
			basis.y.y *= -1.
		elif pass_id==2:
			if _halls and item.building:
				basis = _sun_basis
			else:
				# 家园的短投影落在建筑所在田格附近。
				var skew := Vector2(-.20,-.20) if _zone=="home" else Vector2(-.33,-.31)
				basis.y = skew*item.scale.y
		basis.origin = item.screen if pass_id==0 else item.screen-_pan
		if _halls and item.building and pass_id==2:
			basis.origin += basis.basis_xform(Vector2(Halls.ANCHOR)-Vector2(Halls.SLOT)*.5)
		_instance(mm,index,basis,item.art,item.tint)
		index += 1
		for leaf in item.art.parts:
			var tint: Color = item.tint
			var phase: float = item.wave + leaf.center.x*signf(item.scale.x)*.037 + leaf.center.y*.011
			tint.r = .35 if item.flip else .65
			tint.g = fposmod(phase/TAU,1.)
			_instance(mm,index,basis,leaf,tint)
			index += 1


static func _instance(mm: MultiMesh, index: int, basis: Transform2D, art: Dictionary, tint: Color) -> void:
	var size: Vector2 = art.size
	basis.origin += basis.basis_xform(size*.5-Vector2(art.anchor))
	basis.x *= size.x
	basis.y *= size.y
	mm.set_instance_transform_2d(index,basis)
	mm.set_instance_color(index,tint)
	mm.set_instance_custom_data(index,art.uv)
