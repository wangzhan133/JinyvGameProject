extends RefCounted
## 游戏和图鉴共用的像素配方缓存。每个形态只在首次出现时生成。
const Equipment := preload("res://tools/pixel/equipment.gd")
const Traveler := preload("res://tools/pixel/traveler.gd")
const Stride := preload("res://tools/pixel/stride.gd")
const Fauna := preload("res://tools/pixel/fauna.gd")
const Cottage := preload("res://tools/pixel/cottage.gd")
const Grove := preload("res://tools/pixel/grove.gd")
const Relic := preload("res://tools/pixel/relic.gd")
const DIRECTIONS := ["S","SE","E","NE","N","NW","W","SW"]

static var _direction_sets := {}
static var _pictures := {}
static var _gaits := {}


static func region(sheet: Texture2D, area: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = area
	texture.filter_clip = true
	return texture


static func traveler_cell(index: int) -> Texture2D:
	if not _pictures.has(index):
		var sheet: Texture2D = load("res://assets/pixel/traveler.png")
		_pictures[index] = region(sheet, Traveler.area(index))
	return _pictures[index]


static func hero_frame(row: int, column: int, layer := Traveler.UNARMED) -> Texture2D:
	return traveler_cell(Traveler.cell(row, column, layer))


static func lance_frame(index: int, flash := false) -> Texture2D:
	var key := Vector2i(index, int(flash))
	if not _pictures.has(key):
		var sheet: Texture2D = load("res://assets/pixel/lance_flash.png" if flash else "res://assets/pixel/lance_body.png")
		var tile := Vector2i(index % 8, index / 8) * Traveler.ATTACK_SIZE
		_pictures[key] = region(sheet, Rect2i(tile, Traveler.ATTACK_SIZE))
	return _pictures[key]


static func hero_frames(view_offset := 0, lance := false) -> SpriteFrames:
	var key := Vector2i(view_offset, int(lance))
	if _direction_sets.has(key):
		return _direction_sets[key]
	var _hero_frames := SpriteFrames.new()
	_direction_sets[key] = _hero_frames
	_hero_frames.remove_animation("default")
	for i in DIRECTIONS.size():
		var direction := posmod(i+view_offset,8)
		var row := mini(direction,8-direction)
		for clip in Stride.CLIPS:
			var name: String = clip + "_" + DIRECTIONS[i]
			_hero_frames.add_animation(name)
			_hero_frames.set_animation_speed(name, Stride.FPS[clip])
			_hero_frames.set_animation_loop(name, clip in Stride.LOOP)
			for col in Stride.CLIPS[clip]:
				_hero_frames.add_frame(name, hero_frame(row, col, int(lance)))
	return _hero_frames


## 将同一身体的 6 个实时构造姿态合并到一块显存，便于多只同族精灵批绘。
static func gait(family: String, stage: int, span: int) -> Array[AtlasTexture]:
	var key := "%s_%d_%d" % [family,stage,span]
	if not _gaits.has(key):
		var canvas := Image.create_empty(span * 6,span,false,Image.FORMAT_RGBA8)
		for i in 6:
			var body := Fauna.new(span,stage,i)
			canvas.blit_rect(body.pose(family),Rect2i(0,0,span,span),Vector2i(span*i,0))
		var atlas := ImageTexture.create_from_image(canvas)
		var poses: Array[AtlasTexture] = []
		for i in 6:
			poses.append(region(atlas,Rect2(i*span,0,span,span)))
		_gaits[key] = poses
	return _gaits[key]


static func portrait(family: String, stage := 0) -> Texture2D:
	if family not in Fauna.FAMILIES:
		return null
	stage = clampi(stage,0,2)
	return gait(family,stage,26+stage*7)[0]


static func set_companion(sprite: Sprite2D, family: String, stage: int, span: float) -> void:
	if family not in Fauna.FAMILIES:
		return
	sprite.texture = gait(family,clampi(stage,0,2),roundi(span))[0]
	sprite.scale = Vector2.ONE
	sprite.position.y = 8.0 - floorf(span*.5)


static func equipment_icon(id: String) -> Texture2D:
	if not _pictures.has(id):
		var icon: Image
		match id:
			"tide_core": icon = Relic.new(28,34).crystal()
			"water_bolt","glow_bubble","seed_bolt": icon = Relic.new(14,14).projectile(id)
			"wood_bow": icon = Equipment.new().bow()
			"tide_sword": icon = Equipment.new().sword()
			"twin_lance": icon = Equipment.new().lance()
			"vista": icon = Relic.new(276,115).vista()
			"seller","keeper": return traveler_cell(Traveler.NPC_START + int(id == "keeper"))
			"farm","growing","ripe": icon = Relic.new(8,14).plot(id)
			"house":
				var house := home_icon("house").get_image()
				icon = house.get_region(house.get_used_rect())
			"fence": icon = Relic.new(8,12).fence()
			"flower","tree","lamp":
				var item := Grove.new(4).grow({"tree":"fir","flower":"flowers"}.get(id,id))
				icon = item.get_region(item.get_used_rect())
			_: icon = Relic.new().icon(id)
		_pictures[id] = ImageTexture.create_from_image(icon)
	return _pictures[id]


static func home_icon(id: String, style := 0) -> Texture2D:
	if id=="house":
		var key := "cottage_%d" % style
		if not _pictures.has(key):
			_pictures[key] = ImageTexture.create_from_image(Cottage.new().build(style))
		return _pictures[key]
	if id=="tree":
		if not _pictures.has("garden_fir"):
			_pictures.garden_fir = ImageTexture.create_from_image(Grove.new(4).grow("fir"))
		return _pictures.garden_fir
	return equipment_icon(id)


static func harbor_icon(id: String) -> Texture2D:
	return equipment_icon(id)


static func home_anchor(id: String, size: Vector2i) -> Vector2i:
	var baseline := size.y-1
	match id:
		"farm","growing","ripe": baseline = 10
		"house": return Cottage.ANCHOR
		"tree": return Grove.ROOT
		"fence": baseline = 9
	return Vector2i(size.x/2,baseline)


static func whale(frame := 0) -> Texture2D:
	var id := "whale%d" % frame
	if not _pictures.has(id):
		_pictures[id] = ImageTexture.create_from_image(Relic.new(146,86).whale(frame))
	return _pictures[id]
