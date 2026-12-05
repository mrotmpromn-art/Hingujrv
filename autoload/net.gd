extends Node

## Автозагрузка «Net»: кооператив по локальной сети (ENet).
## Хост — авторитет: волны, мобы, дроп, урон, инвентарь. Клиент управляет
## своим игроком (игрок 2) и получает снимок мира через RPC.

const PORT := 7777

const MobScenes := {
	"zombie": preload("res://scenes/mobs/zombie.tscn"),
	"runner": preload("res://scenes/mobs/runner.tscn"),
	"tank": preload("res://scenes/mobs/tank.tscn"),
	"spitter": preload("res://scenes/mobs/spitter.tscn"),
	"potato": preload("res://scenes/mobs/potato.tscn"),
	"boss": preload("res://scenes/mobs/boss.tscn"),
	"dark_slav": preload("res://scenes/mobs/dark_slav.tscn"),
	"robe_boss": preload("res://scenes/mobs/robe_boss.tscn"),
}
const AcidScene := preload("res://scenes/objects/acid.tscn")
const ZigiScene := preload("res://scenes/objects/zigi.tscn")
const PickupScene := preload("res://scenes/objects/pickup.tscn")
const PlayerScene := preload("res://scenes/player/player.tscn")
const SpikesScene := preload("res://scenes/objects/spikes.tscn")

var active := false
var is_host := false
var connected := false
var net_error := ""
var next_net_id := 1
var mobs := {}
var mob_kinds := {}
var pickups := {}
var fast_timer := 0.0
var slow_timer := 0.0
var _last_played := {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Game.msg_pushed.connect(_on_msg_pushed)
	Game.blood_requested.connect(_on_blood)
	Game.state_changed.connect(_on_host_state_changed)


func _process(delta: float) -> void:
	if not active or not connected:
		return
	fast_timer -= delta
	slow_timer -= delta
	if fast_timer <= 0.0:
		fast_timer = 0.05
		if is_host:
			_send_mobs()
			_send_view(0)
		else:
			_send_view(1)
	if slow_timer <= 0.0:
		slow_timer = 0.25
		if is_host:
			send_game_state()
			_send_vitals(0)
			_send_vitals(1)


func host_game() -> bool:
	reset_net()
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(PORT, 1)
	if err != OK:
		net_error = "Не удалось открыть порт %d" % PORT
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = true
	connected = true
	net_error = ""
	return true


func join_game(ip: String) -> bool:
	reset_net()
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(ip, PORT)
	if err != OK:
		net_error = "Неверный IP-адрес"
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = false
	connected = false
	net_error = ""
	return true


func reset_net() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	active = false
	is_host = false
	connected = false
	mobs.clear()
	mob_kinds.clear()
	pickups.clear()
	next_net_id = 1


func _on_peer_connected(_id: int) -> void:
	if not active:
		return
	connected = true
	if is_host:
		call_deferred("_send_snapshot", _id)


func _on_peer_disconnected(_id: int) -> void:
	if not active:
		return
	net_error = "Соединение разорвано"
	reset_net()
	Game.state = Game.State.MENU


func _find_player(idx: int, want_mirror: bool):
	for p in get_tree().get_nodes_in_group("player"):
		if p.player_index == idx and p.mirror == want_mirror:
			return p
	return null


func register_mob(m, kind: String) -> void:
	if not active or not is_host:
		return
	var id := next_net_id
	next_net_id += 1
	m.net_id = id
	mobs[id] = m
	mob_kinds[id] = kind
	rpc("rpc_spawn_mob", id, kind, m.position.x, m.position.y, m.hp, m.max_hp, m.dmg, m.speed, m.dormant)


func send_mob_die(id: int) -> void:
	if active and is_host:
		rpc("rpc_mob_die", id)


func send_wake(id: int) -> void:
	if active and is_host:
		rpc("rpc_wake", id)


func send_projectile(a) -> void:
	if not active or not is_host:
		return
	var kind := "acid"
	if String(a.scene_file_path).contains("zigi"):
		kind = "zigi"
	rpc("rpc_projectile", kind, a.position.x, a.position.y, a.velocity.x, a.velocity.y, a.damage)


func register_pickup(p) -> void:
	if not active or not is_host:
		return
	var id := next_net_id
	next_net_id += 1
	p.net_id = id
	pickups[id] = p
	rpc("rpc_spawn_pickup", id, p.kind, p.position.x, p.position.y)


func send_pickup_gone(id: int) -> void:
	if active and is_host:
		rpc("rpc_pickup_gone", id)


func send_spike(pos: Vector2) -> void:
	if active and is_host:
		rpc("rpc_spawn_spike", pos.x, pos.y)


func send_shoot(pl) -> void:
	if not active or pl.mirror:
		return
	rpc("rpc_shoot", pl.player_index, pl.aim, pl.weapon_index, pl.damage_bonus, pl.position.x, pl.position.y)


func send_action(action: String, arg: int) -> void:
	if active and not is_host:
		rpc_id(1, "rpc_action", action, arg)


func send_sfx(sfx_name: String) -> void:
	if active and is_host:
		rpc("rpc_sfx", sfx_name)


func send_reset_world() -> void:
	if active and is_host:
		rpc("rpc_reset_world")


func send_player_spawn(idx: int, pos: Vector2) -> void:
	if active and is_host:
		rpc("rpc_player_spawn", idx, pos.x, pos.y)


func send_game_state() -> void:
	if not active or not is_host:
		return
	var boss_hp := 0.0
	var boss_max := 0.0
	if is_instance_valid(Game.boss):
		boss_hp = Game.boss.hp
		boss_max = Game.boss.max_hp
	rpc("rpc_game_state", Game.life, Game.wave_index, Game.player_level, Game.player_xp, Game.total_kills, Game.lives_left, Game.weaken, boss_hp, boss_max)


func _send_view(idx: int) -> void:
	var pl = _find_player(idx, false)
	if pl == null:
		return
	rpc("rpc_pl_view", pl.position.x, pl.position.y, pl.aim, pl.walk_t, pl.weapon_index, pl.has_rifle, pl.boots_count, pl.damage_bonus)


func _send_vitals(idx: int) -> void:
	var pl = _find_player(idx, false)
	if pl == null:
		return
	rpc("rpc_vitals", idx, pl.hp, pl.max_hp, pl.poison_time, pl.super_cd, pl.reserve, pl.inv_canned, pl.inv_fish, pl.inv_medkit, pl.weapon_index, pl.has_rifle, pl.mags, pl.reload_left)


func _send_mobs() -> void:
	var ids := PackedInt32Array()
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	var hps := PackedFloat32Array()
	var stale: Array = []
	for id in mobs:
		var m = mobs[id]
		if not is_instance_valid(m):
			stale.append(id)
			continue
		ids.append(id)
		xs.append(m.position.x)
		ys.append(m.position.y)
		hps.append(m.hp)
	for id in stale:
		mobs.erase(id)
		mob_kinds.erase(id)
	if ids.size() > 0:
		rpc("rpc_mob_state", ids, xs, ys, hps)


func _send_snapshot(peer_id: int) -> void:
	if not active or not is_host:
		return
	rpc_id(peer_id, "rpc_set_state", Game.state, Game.last_death_cause)
	for idx in 2:
		var pl = _find_player(idx, false)
		if pl != null:
			rpc_id(peer_id, "rpc_player_spawn", idx, pl.position.x, pl.position.y)
	for id in mobs:
		var m = mobs[id]
		if is_instance_valid(m):
			rpc_id(peer_id, "rpc_spawn_mob", id, mob_kinds.get(id, "zombie"), m.position.x, m.position.y, m.hp, m.max_hp, m.dmg, m.speed, m.dormant)
	for id in pickups:
		var p = pickups[id]
		if is_instance_valid(p):
			rpc_id(peer_id, "rpc_spawn_pickup", id, p.kind, p.position.x, p.position.y)
	send_game_state()


func _on_msg_pushed(text: String, color: Color) -> void:
	if active and is_host:
		rpc("rpc_msg", text, color)


func _on_blood(pos: Vector2, color: Color, count: int) -> void:
	if active and is_host:
		rpc("rpc_blood", pos.x, pos.y, color.to_html(), count)


func _on_host_state_changed(new_state: int) -> void:
	if active and is_host:
		rpc("rpc_set_state", new_state, Game.last_death_cause)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_pl_view(x: float, y: float, aim: float, walk_t: float, widx: int, has_rifle: bool, boots: int, dbonus: float) -> void:
	if not active:
		return
	var pl = _find_player(0 if is_host else 1, not is_host)
	if pl == null:
		return
	pl.position = Vector2(x, y)
	pl.aim = aim
	pl.walk_t = walk_t
	if pl.weapon_index != widx:
		pl.weapon_index = widx
		pl._build_gun()
	if pl.has_rifle != has_rifle:
		pl.has_rifle = has_rifle
		if pl.gun != null:
			pl.gun.visible = has_rifle
	pl.boots_count = boots
	pl.damage_bonus = dbonus


@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_vitals(idx: int, hp: float, max_hp: float, poison_t: float, scd: float, res: int, canned: int, fish: int, medkit: int, widx: int, has_rifle: bool, mags: Array, reloads: Array) -> void:
	if not active or is_host:
		return
	var pl = _find_player(idx, idx == 0)
	if pl == null:
		return
	pl.hp = hp
	pl.max_hp = max_hp
	pl.poison_time = poison_t
	pl.super_cd = scd
	pl.reserve = res
	pl.inv_canned = canned
	pl.inv_fish = fish
	pl.inv_medkit = medkit
	if pl.weapon_index != widx:
		pl.weapon_index = widx
		pl._build_gun()
	if pl.has_rifle != has_rifle:
		pl.has_rifle = has_rifle
		if pl.gun != null:
			pl.gun.visible = has_rifle
	pl.mags = mags
	pl.reload_left = reloads


@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_mob_state(ids: PackedInt32Array, xs: PackedFloat32Array, ys: PackedFloat32Array, hps: PackedFloat32Array) -> void:
	if not active or is_host:
		return
	for i in ids.size():
		var m = mobs.get(ids[i], null)
		if m != null and is_instance_valid(m):
			m.position = Vector2(xs[i], ys[i])
			m.hp = hps[i]


@rpc("any_peer", "call_remote", "reliable")
func rpc_spawn_mob(id: int, kind: String, x: float, y: float, hp: float, max_hp: float, dmg: float, speed: float, dormant: bool) -> void:
	if not active or is_host:
		return
	var scene = MobScenes.get(kind)
	if scene == null:
		return
	var m = scene.instantiate()
	m.position = Vector2(x, y)
	m.hp = hp
	m.max_hp = max_hp
	m.dmg = dmg
	m.speed = speed
	m.dormant = dormant
	m.mirror = true
	m.net_id = id
	get_tree().current_scene.add_child(m)
	mobs[id] = m
	mob_kinds[id] = kind
	if kind == "boss":
		Game.boss = m


@rpc("any_peer", "call_remote", "reliable")
func rpc_mob_die(id: int) -> void:
	if not active or is_host:
		return
	var m = mobs.get(id, null)
	mobs.erase(id)
	mob_kinds.erase(id)
	if m != null and is_instance_valid(m):
		Game.request_blood(m.position, Color("5a7a2a"), 14)
		if m == Game.boss:
			Game.boss = null
		m.queue_free()


@rpc("any_peer", "call_remote", "reliable")
func rpc_wake(id: int) -> void:
	if not active or is_host:
		return
	var m = mobs.get(id, null)
	if m != null and is_instance_valid(m):
		m.dormant = false
		m.modulate = Color.WHITE


@rpc("any_peer", "call_remote", "reliable")
func rpc_projectile(kind: String, x: float, y: float, vx: float, vy: float, dmg: float) -> void:
	if not active or is_host:
		return
	var scene = ZigiScene if kind == "zigi" else AcidScene
	var a = scene.instantiate()
	a.position = Vector2(x, y)
	a.velocity = Vector2(vx, vy)
	a.damage = dmg
	a.mirror = true
	get_tree().current_scene.add_child(a)


@rpc("any_peer", "call_remote", "reliable")
func rpc_spawn_pickup(id: int, kind: String, x: float, y: float) -> void:
	if not active or is_host:
		return
	var p = PickupScene.instantiate()
	p.position = Vector2(x, y)
	p.kind = kind
	p.mirror = true
	p.net_id = id
	get_tree().current_scene.add_child(p)
	pickups[id] = p


@rpc("any_peer", "call_remote", "reliable")
func rpc_pickup_gone(id: int) -> void:
	if not active or is_host:
		return
	var p = pickups.get(id, null)
	pickups.erase(id)
	if p != null and is_instance_valid(p):
		p.queue_free()


@rpc("any_peer", "call_remote", "reliable")
func rpc_spawn_spike(x: float, y: float) -> void:
	if not active or is_host:
		return
	var sp = SpikesScene.instantiate()
	sp.position = Vector2(x, y)
	sp.mirror = true
	get_tree().current_scene.add_child(sp)


@rpc("any_peer", "call_remote", "reliable")
func rpc_shoot(idx: int, aim: float, widx: int, dbonus: float, x: float, y: float) -> void:
	if not active:
		return
	var pl = _find_player(idx, not is_host)
	if pl == null:
		return
	pl.position = Vector2(x, y)
	pl.aim = aim
	pl.weapon_index = widx
	pl.damage_bonus = dbonus
	pl._shoot(true)
	pl.mags[widx] = maxi(0, int(pl.mags[widx]) - 1)


@rpc("any_peer", "call_remote", "reliable")
func rpc_action(action: String, arg: int) -> void:
	if not active or not is_host:
		return
	var pl = _find_player(1, false)
	if pl == null:
		return
	match action:
		"reload":
			pl._reload()
		"interact":
			pl.interact()
		"super":
			pl.use_super()
		"canned":
			pl.eat("canned")
		"fish":
			pl.eat("fish")
		"medkit":
			pl.use_medkit()
		"cycle":
			pl.cycle_weapon(arg)
		"weapon":
			pl.select_weapon(arg)
		_:
			pass


@rpc("any_peer", "call_remote", "reliable")
func rpc_sfx(sfx_name: String) -> void:
	if not active or is_host:
		return
	Sfx.play(sfx_name, true)


@rpc("any_peer", "call_remote", "reliable")
func rpc_msg(text: String, color: Color) -> void:
	if not active or is_host:
		return
	Game.push_msg(text, color)


@rpc("any_peer", "call_remote", "reliable")
func rpc_blood(x: float, y: float, color_html: String, count: int) -> void:
	if not active or is_host:
		return
	Game.request_blood(Vector2(x, y), Color("#" + color_html), count)


@rpc("any_peer", "call_remote", "reliable")
func rpc_set_state(new_state: int, cause: String) -> void:
	if not active or is_host:
		return
	Game.last_death_cause = cause
	Game.state = new_state


@rpc("any_peer", "call_remote", "reliable")
func rpc_reset_world() -> void:
	if not active or is_host:
		return
	var root = get_tree().current_scene
	for child in root.get_children():
		if child.name != "Hud":
			child.queue_free()
	mobs.clear()
	mob_kinds.clear()
	pickups.clear()


@rpc("any_peer", "call_remote", "reliable")
func rpc_player_spawn(idx: int, x: float, y: float) -> void:
	if not active or is_host:
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p.player_index == idx:
			p.queue_free()
	var pl = PlayerScene.instantiate()
	pl.player_index = idx
	pl.position = Vector2(x, y)
	pl.mirror = idx == 0
	get_tree().current_scene.add_child(pl)
	if idx == 1:
		Game.player = pl


@rpc("any_peer", "call_remote", "reliable")
func rpc_game_state(life: int, wave_index: int, plevel: int, pxp: int, kills: int, lives: int, wk: float, boss_hp: float, boss_max: float) -> void:
	if not active or is_host:
		return
	Game.life = life
	Game.wave_index = wave_index
	Game.player_level = plevel
	Game.player_xp = pxp
	Game.total_kills = kills
	Game.lives_left = lives
	Game.weaken = wk
	if boss_max > 0.0 and is_instance_valid(Game.boss):
		Game.boss.hp = boss_hp
		Game.boss.max_hp = boss_max
	while Game.applied_level < Game.player_level:
		Game.applied_level += 1
		for pl in get_tree().get_nodes_in_group("player"):
			if not pl.mirror:
				pl.apply_level_up(true)
