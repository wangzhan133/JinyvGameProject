extends SubViewport
## 单独绘制屋架，再作为像素图供游戏的正面、倒影、遮挡和投影共用。
## 不在游戏主视口启用 3D。几何仅装配一次，转向、积雪及暮色变化时才重绘。
const Model := preload("res://tools/pixel/pavilion.gd")
const Capital := preload("res://tools/capital.gd")
const SLOT := Vector2i(432,424)
const ANCHOR := Vector2i(216,310)
const COLUMNS := 5
const SIGN := Vector2i(144,48)
const SUN_SCALE := .90
static var _mesh: ArrayMesh
static var lamps: Array
static var _park_mesh: ArrayMesh
static var _park_lamps: Array
var _park := false
var _titles: Array[String] = []
var sun := SubViewport.new()
var mirror := SubViewport.new()
var _shader := ShaderMaterial.new()
var _reflected := ShaderMaterial.new()
var _shadow := ShaderMaterial.new()
var _sunlight := Vector3.INF
var _last := Vector3.INF


func _init(park_only := false) -> void:
	name = "CityHalls"
	_park=park_only
	if not _park:
		for gate in Capital.GATES: _titles.append(gate.title)
		_titles.append_array(["",""]) # 石桥两格无匾
	_titles.append("鲸阙皇城" if _park else Capital.GARDEN.title)
	_titles.append(Capital.REGISTER.title)
	size = SLOT * Vector2i(mini(COLUMNS,_titles.size()),ceili(float(_titles.size()) / COLUMNS))
	transparent_bg = true
	world_3d = World3D.new()
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _ready() -> void:
	var sign := SubViewport.new()
	sign.name = "Calligraphy"
	sign.size = Vector2i(SIGN.x,SIGN.y*_titles.size())
	sign.transparent_bg = true
	sign.disable_3d = true
	sign.gui_disable_input = true
	sign.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sign)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["KaiTi", "STKaiti", "Microsoft YaHei", "Noto Serif CJK SC"])
	font.font_weight = 700
	for i in _titles.size():
		if _titles[i].is_empty(): continue
		var line := Label.new()
		line.text = _titles[i]
		line.add_theme_font_override("font",font)
		line.add_theme_font_size_override("font_size",32)
		line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		line.position = Vector2(0,i*SIGN.y)
		line.size = SIGN
		sign.add_child(line)
	if _park and not _park_mesh:
		var small := Model.new()
		_park_mesh=small.build(true)
		_park_lamps=small.lamp_sets
	elif not _park and not _mesh:
		var model := Model.new()
		_mesh = model.build()
		lamps = model.lamp_sets
	# 日照方向只由天时决定，屋檐自遮挡和地面投影共用同一张高度图。
	_layer(sun, "RoofShadow")
	_set_view(sun,_shadow)
	_shadow.set_shader_parameter("sun_view",true)
	# 从水面下方再看一次屋架，让倒影里的檐底、廊柱和台阶仍对准陆地。
	_layer(mirror, "WaterReflection")
	_set_view(mirror,_reflected)
	_reflected.set_shader_parameter("reflected",true)
	_set_view(self,_shader)
	for layer: ShaderMaterial in [_shader, _reflected]:
		layer.set_shader_parameter("names",sign.get_texture())
		layer.set_shader_parameter("name_count",float(_titles.size()))
		layer.set_shader_parameter("sun_map",sun.get_texture())


func _layer(view: SubViewport, title: String) -> void:
	view.name = title
	view.size = size
	view.transparent_bg = true
	view.world_3d = World3D.new()
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)


func _set_view(view: SubViewport, material: ShaderMaterial) -> void:
	material.shader = preload("res://tools/pixel/pavilion.gdshader")
	material.set_shader_parameter("extent",Vector2(size))
	material.set_shader_parameter("slot_size",Vector2(SLOT))
	material.set_shader_parameter("anchor",Vector2(ANCHOR))
	material.set_shader_parameter("sun_scale",SUN_SCALE)
	material.set_shader_parameter("columns",COLUMNS)
	material.set_shader_parameter("bridge_slot",float(Capital.GATES.size()))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 900.
	camera.position.z = 500.
	camera.far = 1200.
	view.add_child(camera)
	var halls := MeshInstance3D.new()
	halls.mesh = _park_mesh if _park else _mesh
	halls.material_override = material
	halls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halls.ignore_occlusion_culling = true
	view.add_child(halls)


func site_lamps(index: int) -> Array:
	return _park_lamps[index] if _park else lamps[index]


static func tile(index: int) -> Dictionary:
	var p := Vector2i(index%COLUMNS,index/COLUMNS)*SLOT
	return {"uv":Color(p.x,p.y,SLOT.x,SLOT.y),"parts":[],"anchor":Vector2(ANCHOR),"size":Vector2(SLOT)}


func project(bearing: float,cover: float,evening: float,light: Vector3) -> void:
	var state := Vector3(bearing,snappedf(cover,.02),snappedf(evening,.025))
	if _last == state and _sunlight==light:
		return
	# 用同一世界斜率投三个面。平移、缩放、转镜和单纯的强度变化不重画高度图。
	if _sunlight.x!=light.x or _sunlight.y!=light.y:
		var source := Vector3(light.x,light.y,1.)
		_shadow.set_shader_parameter("SUN",source)
		_shader.set_shader_parameter("SUN",source)
		_reflected.set_shader_parameter("SUN",source)
		sun.render_target_update_mode = SubViewport.UPDATE_ONCE
	_sunlight = light
	_last = state
	var direction := Vector2.from_angle(bearing)*sqrt(2.)
	if direction.abs().is_equal_approx(Vector2.ONE):
		direction = direction.round()
	_illuminate(_shader,direction)
	_illuminate(_reflected,direction)
	mirror.render_target_update_mode = SubViewport.UPDATE_ONCE
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _illuminate(layer: ShaderMaterial,direction: Vector2) -> void:
	layer.set_shader_parameter("direction",direction)
	layer.set_shader_parameter("snow",_last.y)
	layer.set_shader_parameter("evening",_last.z)
	layer.set_shader_parameter("direct",_sunlight.z)
