extends Node2D
## 鲸阙皇城。从鲸纹广场沿御道往返南北两门，横街贯通西市与东坊。
const Capital := preload("res://tools/capital.gd")
const Art := preload("res://tools/tide_art.gd")
const UI := preload("res://tools/harbor_ui.gd")
const PLAZA_VIEW := -106.0

var _hint: Label
var _toast: Label
var _btn: Button
var _pc_ui: Node
var _shop_ui: Node
var _guide: CanvasLayer
var _route: Label
var _toast_t := 0.0
var _showing_intro := false
var _spots: Array = []
var _spawn := Capital.SPAWN


func _ready() -> void:
	y_sort_enabled = true
	var dv := OS.get_environment("WL_SPAWN")
	if dv != "":
		var parts := dv.split(",")
		if parts.size() == 2:
			_spawn = Vector2(float(parts[0]), float(parts[1]))
	Capital.build(self)
	_build_spots()
	_build_uis()
	_build_actors()
	_build_hud()
	if not GameState.return_message.is_empty():
		_show_toast(GameState.return_message, 5.5)
		GameState.return_message = ""
	elif not Lan.active:
		_show_toast("西市补给与打造  ·  东坊精灵与家园  ·  %s 查看舆图  ·  Esc 联机" % InputConfig.primary_text("map_return"), 4.0)
		_showing_intro = true


func _build_spots() -> void:
	for gate in Capital.GATES:
		var pos: Vector2 = gate.at * Capital.SCALE - Capital.FEET
		_spots.append({"pos": pos, "label": gate.label, "action": gate.action})
		var title := str(gate.title)
		if gate.action == "forest":
			title += "  ↑ 树林"
		elif gate.action == "plain":
			title += "  ↓ 平原"
		var w := maxf(51.0, title.length() * 10.0 + 14.0)
		var xy: Vector2 = (gate.sign * Capital.SCALE - Vector2(w / 2, 9)).round()
		var plate := UI.label(self, Rect2(xy, Vector2(w, 18)), title, 10, Color("ffe7ac"), HORIZONTAL_ALIGNMENT_CENTER)
		plate.z_index = 4
		plate.add_theme_stylebox_override("normal", UI.box(Color("401b1aea"), Color("c49a5d"), 2))
		DisplayConfig.adapt(plate, Vector2(0.5, 0.5))
	for npc in Capital.ATTENDANTS:
		var sprite := Sprite2D.new()
		sprite.texture = Art.harbor_icon(npc)
		sprite.scale = Vector2.ONE * 32.0 / sprite.texture.get_height()
		sprite.position = Capital.ATTENDANTS[npc] * Capital.SCALE
		sprite.offset.y = -sprite.texture.get_height() * 0.5
		add_child(sprite)


func _build_uis() -> void:
	_guide = preload("res://tools/port_guide.gd").new()
	_guide.name = "PortGuide"
	add_child(_guide)

	var pc := CanvasLayer.new()
	pc.name = "PcUI"
	pc.set_script(load("res://tools/pc_ui.gd"))
	add_child(pc)
	_pc_ui = pc

	var shop_ui := CanvasLayer.new()
	shop_ui.name = "ShopUI"
	shop_ui.set_script(load("res://tools/shop_ui.gd"))
	add_child(shop_ui)
	_shop_ui = shop_ui

	add_child(load("res://scenes/bag_ui.tscn").instantiate())


func companion_start(origin: Vector2) -> Vector2:
	var feet := (origin + Capital.FEET) / Capital.SCALE
	for offset in [Vector2(-30, 8), Vector2(30, 8), Vector2.UP * 30, Vector2.DOWN * 30]:
		var end: Vector2 = feet + offset / Capital.SCALE
		var lane := Rect2(feet, Vector2.ZERO).expand(end)
		var clear := true
		for area in Capital.BLOCKS:
			if lane.intersects(area.grow(4.0), true):
				clear = false
				break
		if clear:
			return origin + offset
	return origin


func _build_actors() -> void:
	add_child(_make_hero())

	var pet := CharacterBody2D.new()
	pet.name = "Pet"
	pet.position = _spawn + Vector2(-30, 10)
	pet.set_script(load("res://tools/pet.gd"))
	var ps := Sprite2D.new()
	ps.texture = load("res://assets/pixels/pet_watercat.png")
	pet.add_child(ps)
	pet.collision_layer = 0
	pet.collision_mask = 0
	add_child(pet)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(preload("res://tools/hud.gd"))
	var top := UI.card(hud, Rect2(8, 6, 624, 24), Color("102335ee"), UI.EDGE)
	DisplayConfig.adapt(top, Vector2(0.5, 0))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = UI.label(top, Rect2(10, 0, 305, 24), "", 11, UI.GOLD)
	_route = UI.label(top, Rect2(275, 0, 339, 24), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_toast = UI.label(hud, Rect2(78, 272, 484, 41), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(_toast, Vector2(0.5, 1))
	_toast.add_theme_stylebox_override("normal", UI.box(Color("0c2234f5"), UI.EDGE))
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.hide()
	_btn = UI.button(hud, Rect2(222, 320, 196, 30), "", _on_button, true)
	DisplayConfig.adapt(_btn, Vector2(0.5, 1))
	_btn.hide()
	add_child(hud)


func _physics_process(delta: float) -> void:
	# 南行时逐步把视野让给前方的门楼和两条侧路，避免交互按钮挡住城门。
	var south := clampf(($Player.position.y - Capital.SPAWN.y) / 125.0, 0.0, 1.0)
	$Player/Camera2D.position.y = lerpf(PLAZA_VIEW, -55.0, south)
	_toast_t = maxf(0.0, _toast_t - delta)
	_toast.visible = _toast_t > 0.0 and not (_showing_intro and Lan.active)
	if _toast.visible:
		_toast.position.y = 35 if Lan.active else 314 - _toast.size.y
	var near := _nearest($Player.position)
	_btn.visible = not near.is_empty()
	if _btn.visible and _showing_intro:
		_toast_t = 0.0
		_toast.hide()
	var key := InputConfig.primary_text("interact")
	if _btn.visible:
		_btn.text = "%s    %s" % [key, near.label]
	_hint.text = "鲸阙皇城    能量币 %d    捕捉球 %d    图鉴 %d/%d" % [
		GameState.gold, GameState.balls, GameState.dex_count(), PetData.families().size()
	]
	_route.text = "↑ 树林  ↓ 平原    %s 交互    %s 行囊    %s 皇城指南" % [
		key, InputConfig.primary_text("bag"), InputConfig.primary_text("map_return")
	]


func _unhandled_input(event: InputEvent) -> void:
	if GameState.bag_open or PauseMenu.is_open() or Lan.typing():
		return
	if InputConfig.pressed_event(event, "map_return"):
		get_viewport().set_input_as_handled()
		_guide.open("guide")
	elif InputConfig.pressed_event(event, "interact"):
		get_viewport().set_input_as_handled()
		_on_button()


func _nearest(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := 37.0
	for s in _spots:
		var d := pos.distance_to(s["pos"])
		if d < bd:
			bd = d
			best = s
	return best


func _do_action(action: String, _spot: Dictionary) -> void:
	if Lan.active and action in ["plain", "forest"]:
		Lan.travel(action)
		return
	if Lan.active and action in ["home", "arena"]:
		_show_toast("家园与竞技场为单人区域，请先在 Esc 菜单离开房间。", 3.0)
		return
	match action:
		"shop":
			if _shop_ui:
				_shop_ui.call("toggle")
		"pc":
			if _pc_ui:
				_pc_ui.call("toggle")
		"plain":
			get_tree().change_scene_to_file("res://scenes/plain.tscn")
		"forest":
			get_tree().change_scene_to_file("res://scenes/forest.tscn")
		"home":
			get_tree().change_scene_to_file("res://scenes/home.tscn")
		"map":
			_guide.open("map", true)
		"herb", "arena", "smith":
			_guide.open(action)
		"trial_notice":
			_show_toast("武英殿 · 试炼告示\n沿御道南行，向东到演武场。涨潮竞技场共五波，单人可选三档难度。", 6.0)
		"notice":
			_show_toast("每片野外有 6 只精灵。伙伴达到 12 级后，清图可继续追猎二阶精英。\n%s 标记目标让伙伴留血，%s 朝鼠标方向投球。" % [
				InputConfig.primary_text("mark"), InputConfig.primary_text("catch")], 6.0)
		"altar":
			var active := GameState.pet_inst
			var next := PetData.next_evolution(active)
			if active.is_empty():
				_show_toast("精灵在 12 级和 24 级自动进化。出战的伙伴可以获得经验。", 5.0)
			elif next.is_empty():
				_show_toast("%s 已达到最终形态。" % active.form_name, 5.0)
			else:
				_show_toast("%s  Lv.%d   ·   经验 %d / %d\n达到 %d 级后会自动进化为%s。" % [
					active.form_name, active.level, active.exp, GameState.exp_need(), next.level, next.name], 5.0)


func _on_button() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var near := _nearest(player.position)
	if not near.is_empty():
		_do_action(String(near["action"]), near)


func _show_toast(text: String, dur: float) -> void:
	if _toast == null:
		return
	_showing_intro = false
	_toast.text = text
	_toast.size.y = 41 if text.contains("\n") else 27
	_toast.position.y = 314 - _toast.size.y
	_toast_t = dur
	_toast.visible = true


# ---------------------------------------------------------------- 玩家

func _make_hero() -> CharacterBody2D:
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = _spawn
	player.set_script(load("res://tools/hero.gd"))
	player.set("peaceful", true)
	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	player.add_child(anim)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 6)
	shape.shape = rect
	shape.position = Vector2(0, 8)
	player.add_child(shape)
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.enabled = true
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(Capital.SIZE.x)
	cam.limit_bottom = int(Capital.SIZE.y)
	# 十字街向北留出视野，让出生时可以看见城门、御道和两侧店面。
	cam.position = Vector2(0, PLAZA_VIEW)
	cam.zoom = Vector2.ONE * 0.8
	var zs := OS.get_environment("WL_ZOOM")
	if zs != "":
		cam.zoom = Vector2(float(zs), float(zs))
	player.add_child(cam)
	return player
