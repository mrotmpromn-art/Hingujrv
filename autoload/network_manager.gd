extends Node

## Автозагрузка «Net»: сетевой кооператив на 2 игрока (ENetMultiplayerPeer).
## Хост (peer_id == 1) — авторитетный сервер: весь мир, враги, боссы и погода
## считаются у него, клиент получает репликацию через MultiplayerSpawner/Synchronizer.
## Работает по локальной сети, через интернет (проброс UDP-порта) и VPN (Radmin/Hamachi).

signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_failed

const DEFAULT_PORT := 8910
const MAX_PLAYERS := 2

## 0 — выбор роли, 1 — хост, 2 — клиент.
var lobby_role := 0
var lobby_port := DEFAULT_PORT
var lobby_ip := "127.0.0.1"
var lobby_status := ""
var lobby_error := ""
## Активно сетевое соединение (создан ENet-пир).
var active := false
## Идёт коопматч (мир запущен у обоих).
var in_match := false
var peers: Array = []

var _hooks_done := false


func is_host() -> bool:
	return active and multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


func client_id() -> int:
	for p in peers:
		if int(p) != 1:
			return int(p)
	return 0


## Локальные IPv4-адреса хоста для лобби (показываем игроку, чтобы он мог продиктовать адрес).
func local_addresses() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		var s := str(a)
		if "." not in s or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if not out.has(s):
			out.append(s)
	return out


func create_host(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		lobby_error = "Не удалось создать сервер (порт занят?)"
		return err
	multiplayer.multiplayer_peer = peer
	active = true
	lobby_role = 1
	peers = [1]
	lobby_error = ""
	lobby_status = "Сервер создан. Ожидание второго игрока..."
	_connect_signals()
	return OK


func join_game(ip: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		lobby_error = "Некорректный адрес"
		return err
	multiplayer.multiplayer_peer = peer
	active = true
	lobby_role = 2
	peers = []
	lobby_error = ""
	lobby_status = "Подключение к %s:%d ..." % [ip, port]
	_connect_signals()
	return OK


## Полный сброс сессии (кнопка «Отключиться и выйти в меню» и конец матча).
func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	active = false
	in_match = false
	peers = []
	lobby_role = 0
	lobby_status = ""
	lobby_error = ""
	Net_reset_game()


func Net_reset_game() -> void:
	Game.net_active = false
	Game.weapon_select_open = false
	Game.weapon_choices = {}
	Game.coop_weapon_buffs = {}
	Game.player = null
	Game.boss = null
	Game.game_mode = 0
	Game.paused = false
	_clear_net_world()


## Убирает мир прошлой сессии у ОБОИХ игроков: сущности и спавнер.
## Без этого у клиента остаются старые игроки/зомби, и новый матч ломается.
func _clear_net_world() -> void:
	if Game.net_container != null and is_instance_valid(Game.net_container):
		for c in Game.net_container.get_children():
			c.queue_free()
	if Game.net_spawner != null and is_instance_valid(Game.net_spawner):
		Game.net_spawner.queue_free()
	Game.net_spawner = null
	Game._net_entity_counter = 0


func _connect_signals() -> void:
	if _hooks_done:
		return
	_hooks_done = true
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _on_peer_connected(id: int) -> void:
	if not peers.has(id):
		peers.append(id)
	player_connected.emit(id)
	if multiplayer.is_server():
		lobby_status = "Игрок 2 подключился! ENTER — начать матч."
	else:
		lobby_status = "Подключено! Ожидание старта от хоста..."


func _on_peer_disconnected(id: int) -> void:
	peers.erase(id)
	player_disconnected.emit(id)
	if in_match:
		Game.push_msg("Напарник отключился. Матч завершён.", Color("ff8080"))
		_end_match_deferred.call_deferred()
	elif multiplayer.is_server():
		lobby_status = "Ожидание второго игрока..."


func _on_connected() -> void:
	if not peers.has(1):
		peers.append(1)
	if not peers.has(my_id()):
		peers.append(my_id())
	lobby_status = "Подключено! Ожидание старта от хоста..."


func _on_connection_failed() -> void:
	lobby_status = ""
	lobby_error = "Не удалось подключиться. Проверьте: хост сначала нажал ENTER «Создать игру»; брандмауэр на ПК хоста разрешает Godot (UDP %d); IP — из списка в лобби хоста." % DEFAULT_PORT
	connection_failed.emit()
	_leave_soft()


func _on_server_disconnected() -> void:
	if in_match:
		Game.push_msg("Соединение с хостом потеряно.", Color("ff8080"))
		_end_match_deferred.call_deferred()


## Выход в меню отложен на конец кадра: закрывать пир внутри сетевого колбэка нельзя.
func _end_match_deferred() -> void:
	leave()
	Game.set_state(Game.State.MENU)


func _leave_soft() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	active = false
	peers = []


## Хост запускает коопматч: рассылает настройки и стартует у всех.
func start_match() -> void:
	Game.game_mode = 2
	rpc("rpc_start_match", Game.start_level, Game.hardcore, Game.skin_index)


@rpc("authority", "call_local", "reliable")
func rpc_start_match(start_level: int, hardcore: bool, skin_index: int) -> void:
	if not multiplayer.is_server():
		Game.start_level = clampi(start_level, 1, Game.BOSS_LIFE)
		Game.hardcore = hardcore
		Game.skin_index = clampi(skin_index, 0, Game.SKINS.size() - 1)
	Game.game_mode = 2
	in_match = true
	Game.net_active = true
	var main = get_tree().get_first_node_in_group("main")
	if main != null:
		main.setup_net()
	Game.start_new_game()


## Адрес, показываемый в лобби (для строки хоста).
func host_address_line() -> String:
	var addrs := local_addresses()
	var ip := "127.0.0.1"
	if not addrs.is_empty():
		ip = addrs[0]
	return "%s:%d" % [ip, lobby_port]
