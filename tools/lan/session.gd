extends Node
## 联机只在鲸阙皇城建立。房主运行物理、AI 和结算，客机只提交输入与出城配置。

signal changed
signal message(text: String)

const PORT := 24870
const BEACON_PORT := 24871
# 飞箭高度曲线与命中方向一并同步。旧版本没有对应的瞄准数据。
const PROTOCOL := "WhaleRealm/12"
const CAPACITY := 4
const MAPS := ["city", "wild", "garden"]
const TIMEOUT_MS := 8000
const LOAD_TIMEOUT_MS := 6000
const PART_BYTES := 1150
const MAX_BYTES := 65536

var active := false
var hosting := false
var connecting := false
var roster := {}
var local_id := 1
var nickname := ""
var port := PORT
var zone := "city"
var room_seed := 0
var world
var locations := {}
# 仅房主保存每张有队员的地图。world 始终指向本机正在操作的地图。
var rooms := {}
var _generations := {}
var chat: CanvasLayer
var _chat_after := {}
var _peer: ENetMultiplayerPeer
var _beacons: Array[PacketPeerUDP] = []
var addresses := PackedStringArray()
var _next_beacon := 0
var _deadline := 0
var _last_snapshot := 0
var _pending := {}
var _generation := 0
var _last_profile := []
var _next_tick := 0
var _last_buttons := 0
var _switching := false
var _loading := {}
var _frame := 0
var _parts := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_lost)
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_left)
	get_tree().scene_changed.connect(_scene_ready)
	chat = preload("res://tools/lan/chat.gd").new()
	add_child(chat)


func typing() -> bool:
	return chat != null and chat.editing


func in_field(map: Node = null) -> bool:
	return active and (map.get("field_name") != null if map else zone == "wild")


# SceneTree 的分组跨越所有物理空间。攻击、治疗、导航及网络快照都只能访问本图。
func members(source: Node, group: StringName) -> Array[Node]:
	var nodes := get_tree().get_nodes_in_group(group)
	if not hosting:
		return nodes
	var viewport := source.get_viewport()
	var local: Array[Node] = []
	for node in nodes:
		if node.get_viewport() == viewport and not node.is_queued_for_deletion():
			local.append(node)
	return local


func marks(map: Node) -> Node:
	if hosting and map and map.get_viewport() != get_viewport() and in_field(map):
		return map
	return GameState


func is_guest() -> bool:
	return active and not hosting


func at_port() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == "res://scenes/city.tscn"


func notify(text: String) -> void:
	message.emit(text)


static func lan_address(address: String) -> bool:
	if not address.is_valid_ip_address() or address.contains(":"):
		return false
	var octets := address.split(".")
	return octets.size() == 4 and (address.begins_with("10.") or address.begins_with("192.168.") \
		or address.begins_with("169.254.") or address.begins_with("127.") \
		or (octets[0] == "172" and int(octets[1]) >= 16 and int(octets[1]) <= 31))


static func clean_name(value: String) -> String:
	return value.strip_escapes().replace("|", "").strip_edges().left(8)


func _can_start(number: int) -> bool:
	if active or connecting:
		return false
	if not at_port():
		notify("请先回到鲸阙皇城再联机。")
		return false
	if number < 1024 or number > 65535 or number == BEACON_PORT:
		notify("端口请输入 1024–65535，24871 用于发现房间。")
		return false
	return true


func host(player_name: String, number := PORT) -> void:
	if not _can_start(number):
		return
	_peer = ENetMultiplayerPeer.new()
	# 预留一个握手位置，满房时也能向来访者明确说明原因。
	if _peer.create_server(number, CAPACITY) != OK:
		_peer = null
		notify("建房失败，请换一个空闲端口。")
		return
	port = number
	nickname = clean_name(player_name)
	if nickname.is_empty():
		nickname = "领航员"
	hosting = true
	room_seed = GameState.world_seed
	active = true
	roster = {1: nickname}
	locations = {1: zone}
	_generations = {1: 0}
	multiplayer.server_relay = false
	multiplayer.multiplayer_peer = _peer
	_open_beacons()
	_scene_ready()
	notify("房间已创建，等待队友加入。")


## Windows 的默认路由可能指向 VPN。分别从各个局域网地址广播，让有线和无线队友都能看到房间。
func _open_beacons() -> void:
	_next_beacon = 0
	for ip in IP.get_local_addresses():
		if not lan_address(ip) or ip.begins_with("127.") or ip in addresses:
			continue
		var beacon := PacketPeerUDP.new()
		if beacon.bind(0, ip) != OK:
			continue
		beacon.set_broadcast_enabled(true)
		beacon.set_dest_address("255.255.255.255", BEACON_PORT)
		_beacons.append(beacon)
		if ip.begins_with("192.168."):
			addresses.insert(0, ip)
		else:
			addresses.append(ip)


func join(player_name: String, address: String, number := PORT) -> void:
	if not _can_start(number):
		return
	address = address.strip_edges()
	if not lan_address(address):
		notify("请输入房主的局域网 IPv4 地址。")
		return
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(address, number) != OK:
		_peer = null
		notify("连接失败，请检查地址和端口。")
		return
	port = number
	nickname = clean_name(player_name)
	connecting = true
	_deadline = Time.get_ticks_msec() + TIMEOUT_MS
	multiplayer.multiplayer_peer = _peer
	changed.emit()
	notify("正在连接 %s:%d …" % [address, port])


func _connected() -> void:
	if connecting:
		_register.rpc_id(1, PROTOCOL, nickname)


func _failed() -> void:
	if connecting:
		leave("连接失败，请检查地址、端口和房间人数。")


func _lost() -> void:
	if is_guest() or connecting:
		leave("与房主的连接已断开。")


func _peer_connected(id: int) -> void:
	if hosting:
		var address := _peer.get_peer(id).get_remote_address().trim_prefix("::ffff:")
		if not lan_address(address):
			_peer.disconnect_peer(id)
			return
		_pending[id] = Time.get_ticks_msec() + TIMEOUT_MS


func _peer_left(id: int) -> void:
	_chat_after.erase(id)
	_pending.erase(id)
	_loading.erase(id)
	if not hosting or not roster.has(id):
		return
	var previous: String = roster[id]
	var area: String = locations[id]
	roster.erase(id)
	locations.erase(id)
	_generations.erase(id)
	_depart(id, area)
	_sync_roster.rpc(roster, locations, room_seed)
	changed.emit()
	notify(previous + " 离开了房间。")


func leave(reason := "已离开房间。") -> void:
	if not active and not connecting:
		return
	var return_home := zone != "city" or _switching
	if _peer and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		if hosting:
			_closed.rpc("房主已解散房间。")
		else:
			_goodbye.rpc_id(1)
		_peer.host.flush()
	for room in rooms.values():
		if room != world:
			room.close_map()
	rooms.clear()
	locations.clear()
	_generations.clear()
	if world:
		world.dispose()
		world = null
	active = false
	hosting = false
	room_seed = 0
	GameState.sky.remote_minutes = -1.0
	connecting = false
	chat.clear_room()
	_chat_after.clear()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _peer:
		_peer.close()
		_peer = null
	for beacon in _beacons:
		beacon.close()
	_beacons.clear()
	addresses.clear()
	zone = "city"
	_switching = false
	roster = {}
	_pending.clear()
	_loading.clear()
	_generation = 0
	_frame = 0
	_parts.clear()
	local_id = 1
	_last_profile = []
	if return_home:
		_close_panels()
		GameState.return_message = reason
		get_tree().call_deferred("change_scene_to_file", "res://scenes/city.tscn")
	elif PauseMenu.is_open() or GameState.bag_open:
		get_tree().paused = true
	changed.emit()
	notify(reason)


@rpc("any_peer", "reliable")
func _goodbye() -> void:
	if hosting:
		_peer.disconnect_peer(multiplayer.get_remote_sender_id())


@rpc("authority", "reliable")
func _closed(reason: String) -> void:
	if connecting or is_guest():
		leave(reason)


@rpc("any_peer", "reliable")
func _register(version: String, requested: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or not _pending.has(id):
		return
	if version != PROTOCOL:
		_closed.rpc_id(id, "游戏版本不同，请使用相同版本。")
		return
	if roster.size() >= CAPACITY:
		_closed.rpc_id(id, "房间已满。")
		return
	_pending.erase(id)
	var base := clean_name(requested)
	if base.is_empty():
		base = "探索者"
	var candidate := base
	var suffix := 2
	while candidate in roster.values():
		candidate = base.left(6) + str(suffix)
		suffix += 1
	roster[id] = candidate
	locations[id] = "city"
	_generations[id] = 0
	_loading[id] = Time.get_ticks_msec() + LOAD_TIMEOUT_MS
	_sync_roster.rpc(roster, locations, room_seed)
	changed.emit()
	notify(candidate + " 加入了房间。")


@rpc("authority", "reliable")
func _sync_roster(names: Dictionary, areas: Dictionary, world_id: int) -> void:
	if hosting or not (connecting or active):
		return
	local_id = multiplayer.get_unique_id()
	if not names.has(local_id):
		return
	for id in roster:
		if world and id != local_id and areas.get(id) != zone:
			world.remove_member(id)
		if not names.has(id):
			notify(str(roster[id]) + " 离开了房间。")
	if active:
		for id in names:
			if not roster.has(id):
				notify(str(names[id]) + " 加入了房间。")
	roster = names
	room_seed = world_id
	locations = areas
	if connecting:
		connecting = false
		active = true
		nickname = roster[local_id]
		_scene_ready()
		notify("已加入 %s 的房间。" % roster[1])
	changed.emit()


func _close_panels() -> void:
	chat.close_editor()
	if GameState.bag_open:
		GameState.close_panel(GameState.active_panel)
	PauseMenu.close_menu()


func _valid_route(area: String, destination: String) -> bool:
	return destination in MAPS and destination != area and (area == "city" or destination == "city")


func travel(destination: String, reason := "") -> void:
	if not active or not world or _switching or not _valid_route(zone, destination):
		return
	_switching = true
	if hosting:
		_move_host.call_deferred(destination, reason)
	else:
		_request_travel.rpc_id(1, _generation, destination)


@rpc("any_peer", "reliable")
func _request_travel(generation: int, destination: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and _generations.get(id) == generation and not _loading.has(id):
		_move_guest(id, destination, "")


func _depart(id: int, area: String) -> void:
	var room = rooms.get(area)
	if not room:
		return
	if id == 1:
		if area in locations.values():
			room.park()
	else:
		room.remove_member(id)
	if area not in locations.values():
		rooms.erase(area)
		room.close_map()
	else:
		check_party(room.scene)


func _move_guest(id: int, destination: String, reason: String) -> void:
	var previous: String = locations[id]
	if not _valid_route(previous, destination):
		return
	locations[id] = destination
	_generations[id] += 1
	_loading[id] = Time.get_ticks_msec() + LOAD_TIMEOUT_MS
	_depart(id, previous)
	_change_map.rpc_id(id, destination, _generations[id], reason)
	_sync_roster.rpc(roster, locations, room_seed)
	changed.emit()


@rpc("authority", "reliable")
func _change_map(destination: String, generation: int, reason: String) -> void:
	if not is_guest() or generation <= _generation or destination not in MAPS:
		return
	_close_panels()
	_switching = true
	_generation = generation
	_parts.clear()
	_frame = 0
	_last_profile = []
	if world:
		world.scene.process_mode = Node.PROCESS_MODE_DISABLED
	world = null
	zone = destination
	GameState.return_message = reason
	GameState.marked_monster = null
	get_tree().call_deferred("change_scene_to_file", "res://scenes/%s.tscn" % destination)


func _move_host(destination: String, reason: String) -> void:
	if not hosting or not _switching:
		return
	_close_panels()
	locations[1] = destination
	var tree := get_tree()
	tree.current_scene = null
	_depart(1, zone)
	GameState.marked_monster = null
	GameState.return_message = reason
	zone = destination
	if rooms.has(zone):
		world = rooms[zone]
		world.resume_local()
	else:
		var map: Node = load("res://scenes/%s.tscn" % zone).instantiate()
		tree.root.add_child(map)
		world = load("res://tools/lan/world.gd").new()
		world.setup(map, zone)
		rooms[zone] = world
	tree.current_scene = world.scene
	_switching = false
	_sync_roster.rpc(roster, locations, room_seed)
	changed.emit()


func _scene_ready() -> void:
	if not active or world:
		return
	_switching = false
	get_tree().paused = false
	world = load("res://tools/lan/world.gd").new()
	world.setup(get_tree().current_scene, zone)
	if is_guest():
		_last_snapshot = Time.get_ticks_msec()
		_send_profile()
	else:
		rooms[zone] = world
	changed.emit()


func sync_equipment() -> void:
	if is_guest() and world and not _switching:
		_send_profile()


func _send_profile() -> void:
	var pet := GameState.pet_inst
	var profile := [str(pet.get("family_id", "")), PetData.form_index(pet),
		int(pet.get("level", 1)), int(pet.get("exp", 0)), str(pet.get("nature_id", "")),
		GameState.equipped_weapon, GameState.worn_gear.duplicate(),
		GameState.equipped_charm, GameState.balls, GameState.dewfruit, GameState.hunts_unlocked,
		GameState.player_skills.snapshot()]
	if _last_profile == profile:
		return
	_last_profile = profile
	_loadout.rpc_id(1, _generation, profile[0], profile[1], profile[2], profile[3], profile[4],
		profile[5], profile[6], profile[7], profile[8], profile[9], profile[10], profile[11])


@rpc("any_peer", "reliable")
func _loadout(generation: int, family: String, stage: int, level: int, experience: int,
		nature: String, weapon: String, gear: Dictionary, charm: String, balls: int, fruit: int, hunts: bool,
		skills: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or _generations.get(id) != generation or not GameState.PlayerSkills.valid(skills):
		return
	if weapon != "none" and weapon not in GameState.WEAPONS:
		return
	var area: String = locations[id]
	if area == "wild" and not _loading.has(id):
		# 野外再次收到配置只变更穿戴。消耗品、伙伴、技能与战斗进度仍由房主维护。
		if rooms.has(area) and rooms[area].heroes.has(id):
			rooms[area].update_equipment(id, weapon, gear, charm)
		return
	_loading.erase(id)
	var pet := PetData.make_instance(family, stage, clampi(level, 1, 999), nature.left(32))
	if not pet.is_empty():
		pet.exp = clampi(experience, 0, 20 * int(pet.level) - 1)
	var profile := {"pet": pet, "weapon": weapon, "gear": gear, "hunts": hunts, "skills": skills,
		"charm": charm if charm in GameState.CHARMS else "",
		"balls": clampi(balls, 0, 999999), "fruit": clampi(fruit, 0, 999999)}
	if not rooms.has(area):
		var room = load("res://tools/lan/world.gd").new()
		var map: Node = load("res://scenes/%s.tscn" % area).instantiate()
		room.setup(map, area, true)
		rooms[area] = room
	rooms[area].equip(id, profile)


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if connecting and now >= _deadline:
		leave("连接超时，请确认房主已建房并允许局域网 UDP 通信。")
	if not active:
		return
	if hosting:
		for id in _loading.keys():
			if now >= _loading[id]:
				_drop(id)
		for id in _pending.keys():
			if now >= _pending[id]:
				_pending.erase(id)
				_peer.disconnect_peer(id)
		if now >= _next_beacon and roster.size() < CAPACITY:
			_next_beacon = now + 1000
			var info := "%s|%d|%d|%s" % [PROTOCOL, port, roster.size(), nickname]
			for beacon in _beacons:
				beacon.put_packet(info.to_utf8_buffer())
	if not world:
		return
	world.update_directions()
	if is_guest():
		if now - _last_snapshot > TIMEOUT_MS:
			leave("房主长时间没有响应，已退出联机。")
			return
		world.interpolate(delta)
		var player: Node = world.heroes[local_id]
		var blocked := PauseMenu.is_open() or GameState.bag_open or typing()
		var buttons: int = player.INPUT_BLOCKED if blocked else player.read_buttons()
		if now >= _next_tick or buttons != _last_buttons:
			_next_tick = now + 33
			_last_buttons = buttons
			if zone != "wild":
				_send_profile()
			var ray := Vector4.ZERO
			if not blocked and player.weapon_pose.weapon=="wood_bow":
				ray=player.bow_input()
			else:
				var look: Vector2=player._aim_dir()
				ray=Vector4(look.x,look.y,0.,0.)
			_input_state.rpc_id(1,_generation,Vector2.ZERO if blocked else player.read_move(),ray,buttons,player.bow_click_id)
	elif now >= _next_tick:
		_next_tick = now + 33
		for room in rooms.values():
			var recipients := []
			for id in room.heroes:
				if id == 1:
					continue
				if now - room.heroes[id].net_input_time > TIMEOUT_MS:
					_drop(id)
					return
				recipients.append(id)
			if not recipients.is_empty():
				_broadcast_state(room, recipients)


func _drop(id: int) -> void:
	_peer.disconnect_peer(id, true)
	_peer_left(id)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _input_state(generation: int, direction: Vector2, ray: Vector4, buttons: int, click_id: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or _generations.get(id) != generation or _loading.has(id):
		return
	var room = rooms.get(locations[id])
	if not room or not room.heroes.has(id):
		return
	var aim := Vector2(ray.x,ray.y)
	if not direction.is_finite() or not ray.is_finite() or direction.length_squared() > 1.01 or aim.length_squared() > 1.01:
		return
	var hero: Node = room.heroes[id]
	hero.net_move = direction
	hero.external_aim = aim
	hero.net_flight=Vector2(clampf(ray.z,0.,4096.),clampf(ray.w,0.,64.))
	hero.receive_controls(buttons,click_id)


func send_action(action: String, point: Vector2) -> void:
	_action.rpc_id(1, _generation, action, point)


@rpc("any_peer", "reliable")
func _action(generation: int, action: String, point: Vector2) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or _generations.get(id) != generation or _loading.has(id):
		return
	var room = rooms.get(locations[id])
	if not room or not room.heroes.has(id):
		return
	if room.zone == "wild" and point.is_finite():
		if action == "hunt":
			room.scene._start_hunt(room.heroes[id])
		elif action in ["pet_cmd","heal"] or point.distance_squared_to(room.heroes[id].position)<4096.*4096.:
			room.heroes[id].perform_action(action, point)


func broadcast_cue(source: Node2D, key: String) -> void:
	if not hosting:
		return
	for room in rooms.values():
		if room.zone!="wild" or room.scene.get_viewport()!=source.get_viewport():
			continue
		for id in room.heroes:
			if id!=1 and source.global_position.distance_squared_to(room.heroes[id].position)<420.*420.:
				_sound.rpc_id(id,_generations[id],key,source.global_position)


@rpc("authority","call_remote","unreliable",2)
func _sound(generation: int, key: String, point: Vector2) -> void:
	if is_guest() and world and generation==_generation and not _switching and zone=="wild":
		Combat.at_point(key,point)


## 大量箭矢同时在场时可能超过单包 MTU。只应用最新完整帧，缺片时等下一帧自愈。
func _broadcast_state(room, recipients: Array) -> void:
	_frame += 1
	var raw := var_to_bytes(room.snapshot())
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var count := ceili(float(packed.size()) / PART_BYTES)
	for i in count:
		var part := packed.slice(i * PART_BYTES, (i + 1) * PART_BYTES)
		for id in recipients:
			_snapshot.rpc_id(id, _generations[id], _frame, i, count, raw.size(), part)


@rpc("authority", "call_remote", "unreliable", 2)
func _snapshot(generation: int, frame: int, index: int, count: int, size: int, part: PackedByteArray) -> void:
	if not is_guest() or not world or generation != _generation or frame < _frame:
		return
	if size <= 0 or size > MAX_BYTES or index < 0 or index >= count or count > 64 or part.size() > PART_BYTES:
		return
	if frame > _frame:
		_frame = frame
		_parts.clear()
	_parts[index] = part
	if _parts.size() != count:
		return
	var packed := PackedByteArray()
	for i in count:
		if not _parts.has(i):
			return
		packed.append_array(_parts[i])
	_parts.clear()
	_frame += 1
	var state = bytes_to_var(packed.decompress(size, FileAccess.COMPRESSION_DEFLATE))
	if state is Array and state.size() == 2 and state[0] is Dictionary and state[1] is Dictionary:
		_last_snapshot = Time.get_ticks_msec()
		world.apply_snapshot(state)


func _field_room(map: Node):
	if hosting and in_field(map):
		for room in rooms.values():
			if room.scene == map:
				return room
	return null


func can_hunt(map: Node) -> bool:
	var room = _field_room(map)
	if not room:
		return GameState.hunts_unlocked
	for hero in room.heroes.values():
		if hero.inventory.hunts_unlocked:
			return true
	return false


func check_party(map: Node) -> void:
	var room = _field_room(map)
	if not room or room.heroes.is_empty():
		return
	for hero in room.heroes.values():
		if hero.hp > 0.0:
			return
	_return_party.call_deferred(room)


func _return_party(room) -> void:
	if not hosting or rooms.get(room.zone) != room:
		return
	for hero in room.heroes.values():
		if hero.hp > 0.0:
			return
	var reason := "本地图队伍体力耗尽，已回城休整。探索所得已保留。"
	for id in room.heroes.keys():
		if id == 1:
			travel("city", reason)
		else:
			_move_guest(id, "city", reason)


func team_reward(map: Node, elite: bool, cleared := false, defeated_family := "", except_id := 0) -> void:
	var room = _field_room(map)
	if not room:
		return
	for id in room.heroes:
		if id == except_id:
			continue
		_reward(room.heroes[id].inventory, elite, cleared, defeated_family)
		if id != 1:
			_earned.rpc_id(id, elite, cleared, defeated_family)


func _reward(inventory: Node, elite: bool, cleared: bool, defeated_family: String) -> void:
	if cleared:
		inventory.complete_field()
	elif defeated_family.is_empty():
		inventory.reward_capture_assist(elite)
	else:
		inventory.reward_defeat(elite, defeated_family)


@rpc("authority", "reliable")
func _earned(elite: bool, cleared: bool, defeated_family: String) -> void:
	if is_guest() and in_field():
		_reward(GameState, elite, cleared, defeated_family)


func fruit_used(id: int) -> void:
	_consume_fruit.rpc_id(id)


@rpc("authority", "reliable")
func _consume_fruit() -> void:
	if is_guest() and in_field():
		GameState.use_fruit()


func throw_result(map: Node, id: int, family: String, elite: bool, nature: String, rate: float) -> void:
	if id != 1:
		_captured.rpc_id(id, family, elite, nature, rate)
	if not nature.is_empty():
		# 队友仅获协作经验与能量币，捕获不产生击败掉落。
		team_reward(map, elite, false, "", id)


@rpc("authority", "reliable")
func _captured(family: String, elite: bool, nature: String, rate: float) -> void:
	if not is_guest() or not in_field() or not GameState.reserve_ball():
		return
	GameState.finish_throw(true)
	var result := "捕捉失败"
	if nature.is_empty():
		GameState.save()
	else:
		var pet := PetData.make_instance(family, 1 if elite else 0, 12 if elite else 5, nature)
		var stored := GameState.catch_pet(family, pet, elite)
		result = "捕捉成功 · " + ("已送仓库" if stored else "已入背包")
	notify("%s  ·  本次概率 %d%%" % [result, roundi(rate * 100)])


func send_chat(text: String) -> void:
	if hosting:
		_relay_chat(1, text)
	elif is_guest():
		_chat_request.rpc_id(1, text)


@rpc("any_peer", "reliable")
func _chat_request(text: String) -> void:
	if hosting:
		_relay_chat(multiplayer.get_remote_sender_id(), text)


func _relay_chat(id: int, text: String) -> void:
	if not roster.has(id):
		return
	var now := Time.get_ticks_msec()
	if now < _chat_after.get(id, 0):
		return
	var line: String = chat.clean(text)
	if line.is_empty():
		return
	_chat_after[id] = now + 500
	chat.receive(id, line)
	for member in roster:
		if member != 1:
			_chat_received.rpc_id(member, id, line)


@rpc("authority", "reliable")
func _chat_received(id: int, text: String) -> void:
	if is_guest() and roster.has(id):
		chat.receive(id, chat.clean(text))
