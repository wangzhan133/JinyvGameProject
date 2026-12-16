class_name PetData
## 精灵族群、性格、成长和元素关系。

const GOOD_AGAINST := {"water": "fire", "fire": "grass", "grass": "rock", "rock": "water"}
const ELEMENT_NAMES := {"water": "水", "fire": "火", "grass": "草", "rock": "岩"}
const GROW := {"hp": 3.0, "atk": 1.2, "def": 1.0, "spd": 1.0}

static var _treant_frames: SpriteFrames
static var _families: Array = []
static var _natures: Array = []


static func families() -> Array:
	if _families.is_empty():
		var f := FileAccess.open("res://data/pets.json", FileAccess.READ)
		if f:
			_families = JSON.parse_string(f.get_as_text()).get("families", [])
	return _families


static func natures() -> Array:
	if _natures.is_empty():
		var f := FileAccess.open("res://data/natures.json", FileAccess.READ)
		if f:
			_natures = JSON.parse_string(f.get_as_text()).get("natures", [])
	return _natures


static func get_family(family_id: String) -> Dictionary:
	for fam in families():
		if fam["id"] == family_id:
			return fam
	return {}


static func get_combat(family_id: String) -> Dictionary:
	var fam := get_family(family_id)
	if fam.is_empty():
		return {}
	return fam.get("combat", {})


static func get_form(family_id: String, form_index: int) -> Dictionary:
	var fam := get_family(family_id)
	if fam.is_empty():
		return {}
	var forms: Array = fam["forms"]
	if form_index < 0 or form_index >= forms.size():
		return {}
	return forms[form_index]


static func get_nature(nature_id: String) -> Dictionary:
	for n in natures():
		if n["id"] == nature_id:
			return n
	return {"id": "renzhen", "name": "认真", "plus": null, "minus": null}


static func make_instance(family_id: String, form_index: int, level: int, nature_id: String) -> Dictionary:
	var form := get_form(family_id, form_index)
	if form.is_empty():
		return {}
	var nature := get_nature(nature_id)
	return {
		"family_id": family_id,
		"form_id": form["id"],
		"form_name": form["name"],
		"level": level, "exp": 0,
		"nature_id": nature["id"],
		"nature_name": nature["name"],
		"stats": calc_stats(form, level, nature),
	}


static func calc_stats(form: Dictionary, level: int, nature: Dictionary) -> Dictionary:
	var out := {}
	var base: Dictionary = form["base"]
	for key in ["hp", "atk", "def", "spd"]:
		var v: float = float(base[key]) + GROW[key] * float(level)
		var mult := 1.0
		if nature.get("plus", null) == key:
			mult += 0.10
		if nature.get("minus", null) == key:
			mult -= 0.10
		out[key] = int(round(v * mult))
	return out


static func form_index(inst: Dictionary) -> int:
	var forms: Array = get_family(str(inst.get("family_id", ""))).get("forms", [])
	for i in forms.size():
		if forms[i]["id"] == inst.get("form_id", ""):
			return i
	return 0


static func next_evolution(inst: Dictionary) -> Dictionary:
	var forms: Array = get_family(str(inst.get("family_id", ""))).get("forms", [])
	var i := form_index(inst)
	if i + 1 >= forms.size():
		return {}
	return {"name": forms[i + 1]["name"], "level": int(forms[i]["evolve_level"])}


static func evolve_ready(inst: Dictionary) -> bool:
	var next := next_evolution(inst)
	return not next.is_empty() and int(inst.get("level", 1)) >= next["level"]


## 旧档可能已越过多个进化等级。只向前进化，保留已获得的高阶形态。
static func refresh_growth(inst: Dictionary) -> void:
	var family := get_family(str(inst.get("family_id", "")))
	if family.is_empty():
		return
	var forms: Array = family["forms"]
	var level := maxi(1, int(inst.get("level", 1)))
	var i := form_index(inst)
	while i + 1 < forms.size() and level >= int(forms[i]["evolve_level"]):
		i += 1
	var form: Dictionary = forms[i]
	var nature := get_nature(str(inst.get("nature_id", "renzhen")))
	inst["level"] = level
	inst["exp"] = maxi(0, int(inst.get("exp", 0)))
	inst["form_id"] = form["id"]
	inst["form_name"] = form["name"]
	inst["nature_name"] = nature["name"]
	inst["stats"] = calc_stats(form, level, nature)
	inst.erase("evolved_flash")


static func element(family_id: String) -> String:
	return str(get_family(family_id).get("element", ""))


static func multiplier(attacker: String, defender: String) -> float:
	if attacker.is_empty() or defender.is_empty():
		return 1.0
	if GOOD_AGAINST.get(attacker) == defender:
		return 1.5
	if GOOD_AGAINST.get(defender) == attacker:
		return 0.67
	return 1.0


## 树妖动画仅在本次游戏第一次需要时构建，野怪与同伴共用只读帧资源。
static func treant_frames() -> SpriteFrames:
	if _treant_frames:
		return _treant_frames
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for animation in ["idle", "walk", "attack"]:
		var count: int = {"idle":31, "walk":30, "attack":81}[animation]
		frames.add_animation(animation)
		frames.set_animation_speed(animation, 24.0)
		frames.set_animation_loop(animation, animation != "attack")
		const Art = preload("res://tools/tide_art.gd")
		for i in count:
			if animation == "attack":
				var body := Art.Fauna.new(38,1,0)
				frames.add_frame(animation,ImageTexture.create_from_image(body.pose("treant",i)))
			else:
				frames.add_frame(animation,Art.gait("treant",0,32)[(i / 4) % 6])
	_treant_frames = frames
	return frames
