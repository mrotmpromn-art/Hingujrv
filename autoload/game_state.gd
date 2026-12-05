extends Node

## Автозагрузка «Game»: состояние игры, сюжет, волны, прокачка, переходы экранов.

signal state_changed(new_state: int)
signal blood_requested(pos: Vector2, color: Color, count: int)
signal leveled_up(new_level: int)

enum State { MENU, STORY, PLAY, DEATH, INTERLUDE, ENDING }

const BOSS_LIFE := 5
const WAVES_PER_LIFE := 3

var state: int = State.MENU
var life := 1
var wave_index := 1
var deaths := 0
var total_kills := 0
var weaken := 1.0
var player_level := 1
var player_xp := 0
var last_death_cause := "неизвестная причина"
var player: Node2D = null
var boss: Node2D = null

var story_lines: Array[String] = []
var story_chars := 0.0
var story_done := false
var end_line := 0
var end_chars := 0
var end_timer := 0

var messages: Array = []


func set_state(new_state: int) -> void:
	state = new_state
	state_changed.emit(new_state)


func request_blood(pos: Vector2, color: Color, count: int) -> void:
	blood_requested.emit(pos, color, count)


func push_msg(text: String, color: Color = Color("f2e4c0")) -> void:
	messages.append({"text": text, "color": color, "t": 260})
	if messages.size() > 5:
		messages.pop_front()


func clear_messages() -> void:
	messages.clear()


func tick_messages() -> void:
	for i in range(messages.size() - 1, -1, -1):
		messages[i].t -= 1
		if messages[i].t <= 0:
			messages.remove_at(i)


func weaken_pct() -> int:
	return int(round((1.0 - weaken) * 100.0))


func xp_needed() -> int:
	return 6 + (player_level - 1) * 4


func add_xp(amount: int) -> void:
	player_xp += amount
	while player_xp >= xp_needed():
		player_xp -= xp_needed()
		player_level += 1
		leveled_up.emit(player_level)


func confirm() -> void:
	match state:
		State.MENU:
			start_new_game()
		State.STORY:
			if not story_done:
				var total := 0
				for line in story_lines:
					total += line.length()
				story_chars = float(total)
				story_done = true
			else:
				set_state(State.PLAY)
		State.DEATH, State.INTERLUDE:
			go_next_life()
		State.ENDING:
			advance_ending()
		_:
			pass


func tick_story() -> void:
	if story_done:
		return
	var total := 0.0
	for line in story_lines:
		total += line.length()
	story_chars += 0.8
	if story_chars >= total:
		story_chars = total
		story_done = true


func tick_ending() -> void:
	end_timer += 1
	var lines := ending_lines()
	if end_line < lines.size() and end_chars < lines[end_line].length() and end_timer % 2 == 0:
		end_chars += 1


func advance_ending() -> void:
	var lines := ending_lines()
	if end_line >= lines.size():
		set_state(State.MENU)
		return
	if end_chars < lines[end_line].length():
		end_chars = lines[end_line].length()
	else:
		end_line += 1
		end_chars = 0


func start_new_game() -> void:
	deaths = 0
	total_kills = 0
	weaken = 1.0
	player_level = 1
	player_xp = 0
	_begin_life(1)


func go_next_life() -> void:
	_begin_life(life + 1)


func _begin_life(n: int) -> void:
	life = n
	wave_index = 1
	if n == 1:
		story_lines = base_story()
	elif n == BOSS_LIFE:
		story_lines = boss_story()
	else:
		story_lines = next_story(n)
	story_chars = 0.0
	story_done = false
	set_state(State.STORY)


func player_died(cause: String) -> void:
	deaths += 1
	weaken *= 0.85
	last_death_cause = cause
	set_state(State.DEATH)


func on_mob_killed(xp_value: int) -> void:
	total_kills += 1
	add_xp(xp_value)


func boss_defeated() -> void:
	var timer := get_tree().create_timer(0.9)
	timer.timeout.connect(_on_boss_fade)


func _on_boss_fade() -> void:
	if state == State.PLAY:
		end_line = 0
		end_chars = 0
		end_timer = 0
		set_state(State.ENDING)


func base_story() -> Array[String]:
	return [
		"Ты просыпаешься в пустоши.",
		"Голова пуста. Кто ты? Откуда ты?",
		"Память — как песок, высыпающийся сквозь пальцы.",
		"Вокруг, ковыляя на гниющих ногах, бредут ОНИ.",
		"Рядом с тобой лежит ружьё. Судьба не оставляет выбора.",
	]


func next_story(n: int) -> Array[String]:
	return [
		"Жизнь №%d. Очередной человек приходит в пустошь." % n,
		"Он ничего не знает о тех, кто погиб здесь до него.",
		"В метре от него стоит ОН — бывший человек, застывший зомби.",
		"Аккуратно, не дыша, новичок забирает его ружьё.",
		"Впереди — гнилые силуэты. Снова.",
	]


func boss_story() -> Array[String]:
	return [
		"Из пепла поднимается ОН. Главный зомбарь.",
		"Гора гниющего мяса, в которой ещё теплится злоба.",
		"Все, кто умирал в этих пустошах, смотрят твоими глазами.",
		"Сегодня всё закончится. Одним из двух.",
		"СТРЕЛЯЙ.",
	]


func ending_lines() -> Array[String]:
	return [
		"Главный зомбарь падает. Пустошь замолкает впервые за всё время.",
		"И тогда — вспышка. Память возвращается. Вся. До самого конца.",
		"Ты не человек. Ты никогда им не был.",
		"Ты — вирус. Мутировавший штамм, обретший сознание.",
		"Каждая смерть была лишь сменой носителя.",
		"Каждое ружьё, каждая «твоя» рука — лишь твой инструмент.",
		"Эти люди не были твоими врагами. Эти зомби — не были монстрами.",
		"Всё это время ты убивал не чужих.",
		"Ты убивал себе подобных.",
		"",
		"КОНЕЦ",
		"Убийств: %d · Смертей: %d · Жизней прожито: %d" % [total_kills, deaths, life],
	]
