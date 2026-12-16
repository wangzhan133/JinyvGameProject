extends RefCounted
## 场景、阴影和倒影从相同的脚点和纹理矩形批绘。透明图块按脚底纵坐标排序。
## 仅在有角色的深度处分段，解决单个 MultiMesh 无法和玩家交错的问题。
const Atlas := preload("res://tools/pixel/atlas.gd")
const Capital := preload("res://tools/capital.gd")
const Yard := preload("res://tools/world/yard.gd")
const Land := preload("res://tools/world/land.gd")
const VISIBLE := Rect2(-260,-92,1160,772)
const FLEX := ["flag","reeds","rush","flowers","fern","dry","home_flower"]
const LAMP := Vector2(0,-34)
const LIGHT_ZONE := Rect2(-61,-61,762,482)

var sheet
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
	_pack.size = Vector2.ONE
	for i in 3:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://tools/pixel/sprite.gdshader")
		mat.set_shader_parameter("pass_id",i)
		mat.set_shader_parameter("garden",_zone=="home")
		mat.set_shader_parameter("frost",sheet.winter)
		mat.set_shader_parameter("noise_map",ground.noise)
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


func _capital() -> void:
	const UI := preload("res://tools/harbor_ui.gd")
	for gate in Capital.GATES:
		var point: Vector2 = gate.at
		var base := Capital.base(gate)
		var building := _put(gate.title,base.get_center())
		building.building = true
		building.span = base.size.x
		building.depth = base.size.y
		var title: String = gate.title
		if gate.action=="wild": title += " · 出城"
		var width := maxf(50,title.length()*11+13)
		# Control 会把位置吸附到界面整格。用世界节点承接镜头的输出像素位移。
		var pin := Node2D.new()
		_frame.add_child(pin)
		var label := UI.label(pin,Rect2(0,0,width,17),title,10,Color("ffe8ac"),HORIZONTAL_ALIGNMENT_CENTER)
		label.add_theme_stylebox_override("normal",UI.box(Color("37232bed"),Color("d5ac63"),0))
		label.z_index = 3270
		DisplayConfig.adapt(label,Vector2(.5,.5))
		building.sign = label
		building.gate = point
		for side in [-1,1]:
			_put("lamp",point+Vector2(side*54,0))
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


func _sort_y(a: Dictionary,b: Dictionary) -> bool:
	return a.y < b.y


func project(lens,actors: Array) -> void:
	for m in _ink:
		m.set_shader_parameter("snow_cover",Weather.cover)
		m.set_shader_parameter("wind",Weather.wind)
		m.set_shader_parameter("clock",Weather._elapsed)
	_pan = lens.residual
	var player := _scene.get_node("Player")
	_player_feet = lens.project(player.visual_position()+Capital.FEET)
	var target: Node2D = player.locked_enemy
	_target_feet = lens.project(target.global_position+Capital.FEET) if target else Vector2(-1000,-1000)
	_ink[0].set_shader_parameter("traveler",_player_feet-Vector2(0,39)*lens.zoom)
	_ink[0].set_shader_parameter("opponent",_target_feet-Vector2(0,14)*lens.zoom)
	_ink[0].set_shader_parameter("magnification",lens.zoom)
	var side := posmod(roundi((lens.bearing-PI*.25)/(PI*.5)),4)
	var order: Array[int] = []
	_neighbors.clear()
	for actor in actors:
		var feet: Vector2 = actor.visual_position() if actor.is_in_group("player") else actor.global_position
		var p: Vector2 = lens.project(feet+Vector2(0,8))
		if _city: _neighbors.append(p)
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
		_project_item(item,lens,side)
	if _zone=="wild":
		_stream(lens)
		for k in _pages:
			var center: Vector2 = lens.project(Vector2(k*Land.CHUNK)+Vector2.ONE*Land.CHUNK*.5)
			if absf(center.x-320.)>320.+360.*lens.zoom or absf(center.y-180.)>180.+340.*lens.zoom:
				continue
			for item in _pages[k]:
				_project_item(item,lens,side)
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
			var art: Dictionary = sheet.item("home_"+id,0)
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
			for side: int in [-1,1]: batch.lamps.append(item.screen+Vector2(side*27,-9))
	for i in 3: _draw_range(batch.layers[i],0,_sorted.size(),i)


func _project_item(item: Dictionary,lens,side: int) -> void:
	var p: Vector2 = lens.project(item.at)
	var zoom: float = lens.zoom
	if not VISIBLE.grow(220.*maxf(0.,zoom-1.)).has_point(p):
		if item.building:
			item.sign.hide()
		return
	var art: Dictionary = sheet.item(item.kind,side%2 if item.building else item.slot)
	var alpha := 1.0
	var z := p.y
	if item.building:
		# 只转建筑的基座中心，保证从一个立面切换到另一个时屋顶不会横跳。
		var offset := float(item.span-item.depth)*.5
		p += lens.snap_pixel(Vector2(offset if side%2==0 else -offset,(item.span+item.depth)*.25)*zoom)
		# 台基是两条 1:2 的斜线。按玩家所在横坐标下的实际边缘排序，
		# 不能用整栋房子的最近角，否则站在门外的人也会被屋顶遮挡。
		z = p.y-(item.span+item.depth)*.25*zoom
		for foot in _neighbors:
			var dx := (foot.x-p.x)/zoom
			if dx < -art.anchor.x-4. or dx > art.size.x-art.anchor.x+4.:
				continue
			if foot.y>=floorf(p.y-(absf(dx)*.5+3.)*zoom):
				z = minf(z,foot.y)
		var signpost: Label = item.sign
		var front: Vector2 = lens.project(item.gate)
		var label_at: Vector2 = lens.snap_pixel(front-Vector2(signpost.size.x/2.,(127. if item.depth>100. else 107.)*zoom))
		var proximity := Rect2(_player_feet-Vector2(25,84)*zoom,Vector2(50,92)*zoom)
		if Rect2(label_at,signpost.size).intersects(proximity):
			label_at.y = _player_feet.y-86*zoom-signpost.size.y
		signpost.get_parent().position = label_at
		signpost.visible = not GameState.bag_open and label_at.y>=29. and label_at.y<336. \
			and label_at.x>1. and label_at.x+signpost.size.x<639.
		_light(front+Vector2(0,-24)*zoom,46.*zoom,.73)
	if item.kind=="lamp":
		_light(p+LAMP*zoom*(1.5 if _city else 1.),65.*zoom,1.)
	var dims: Vector2 = art.size
	var base: Vector2 = art.anchor
	var object_scale := 1.
	if item.kind in ["seller","keeper"]: object_scale = 1.24
	if item.kind=="lamp" and _city: object_scale = 1.5
	var rect := Rect2(p-base*zoom*object_scale,dims*zoom*object_scale)
	if not art.parts.is_empty():
		rect = rect.grow_individual(84.*zoom,64.*zoom,84.*zoom,1.)
	if not rect.intersects(Rect2(0,0,640,360).grow(8.*zoom)) and not Rect2(0,0,640,360).grow(92.*zoom).has_point(p):
		return
	if z>_player_feet.y and rect.grow(46.*zoom).has_point(_player_feet-Vector2(0,39)*zoom):
		alpha = .12 if item.building else (.06 if not art.parts.is_empty() else .27)
	var flip := -1. if item.flip else 1.
	item.screen = p
	item.y = z
	item.art = art
	item.scale = Vector2(flip,1.) * object_scale * zoom
	var covers_target := z>_target_feet.y and rect.grow(27.*zoom).has_point(_target_feet-Vector2(0,14)*zoom)
	item.tint = Color(item.flex,item.seed,float(covers_target),alpha)
	if not art.parts.is_empty():
		item.wave = (item.at.x - item.at.y*.37) * .012
	_sorted.append(item)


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
			# 家园的短投影落在建筑所在田格附近。
			var skew := Vector2(-.20,-.20) if _zone=="home" else Vector2(-.33,-.31)
			basis.y = skew*item.scale.y
		basis.origin = item.screen if pass_id==0 else item.screen-_pan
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
