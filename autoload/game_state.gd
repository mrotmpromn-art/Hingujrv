extends Node

## Автозагрузка «Game»: состояние игры, сюжет, волны, прокачка,
## лимит жизней, настройки меню (уровень старта, скин, сложность).

signal state_changed(new_state: int)
signal blood_requested(pos: Vector2, color: Color, count: int)
signal leveled_up(new_level: int)
signal damage_number_requested(pos: Vector2, amount: float, color: Color)
signal ring_requested(pos: Vector2, color: Color, radius: float)

enum State { MENU, STORY, PLAY, DEATH, INTERLUDE, ENDING, GAMEOVER, LOBBY }

var BOSS_LIFE := 10
var WAVES_PER_LIFE := 3
var MAX_LIVES := 3

const SKINS := [
	{"name": "Сталкер", "body": Color(1, 1, 1), "head": Color(1, 1, 1), "legs": Color(0.3, 0.25, 0.18)},
	{"name": "Солдат", "body": Color(0.65, 0.85, 0.6), "head": Color(0.82, 0.88, 0.72), "legs": Color(0.25, 0.3, 0.2)},
	{"name": "Берсерк", "body": Color(1.1, 0.5, 0.45), "head": Color(1, 0.78, 0.72), "legs": Color(0.35, 0.15, 0.12)},
	{"name": "Тень", "body": Color(0.42, 0.44, 0.58), "head": Color(0.52, 0.54, 0.68), "legs": Color(0.15, 0.15, 0.2)},
	{"name": "Картошка", "body": Color(0.85, 0.68, 0.38), "head": Color(0.92, 0.8, 0.52), "legs": Color(0.4, 0.32, 0.18)},
	{"name": "СВОЙ ФАЙЛ", "body": Color(0.75, 0.75, 0.78), "head": Color(0.75, 0.75, 0.78), "legs": Color(0.3, 0.3, 0.34), "custom": true},
]

const CUSTOM_SKIN_NAMES := ["custom_skin.png", "custom_skin.jpg", "custom_skin.jpeg", "custom_skin.webp"]
const CUSTOM_TEX_EXTS := ["png", "jpg", "jpeg", "webp"]

## Встроенные SVG-спрайты (res://assets/sprites): используются, если в папке custom
## нет своей картинки с таким же именем. Слаги совпадают с именами файлов custom.
const SPRITE_FALLBACK := {
	"зомби": "res://assets/sprites/zombies/zombie_walker.svg",
	"бегун": "res://assets/sprites/zombies/zombie_runner.svg",
	"здоровяк": "res://assets/sprites/zombies/zombie_brute.svg",
	"плевун": "res://assets/sprites/zombies/zombie_spitter.svg",
	"лекарь": "res://assets/sprites/zombies/zombie_healer.svg",
	"маг": "res://assets/sprites/zombies/zombie_mage.svg",
	"бомбер": "res://assets/sprites/zombies/zombie_bomber.svg",
	"броневик": "res://assets/sprites/zombies/zombie_armored.svg",
	"мозг": "res://assets/sprites/zombies/zombie_brain.svg",
	"мясник": "res://assets/sprites/bosses/boss_01_butcher.svg",
	"чумной_доктор": "res://assets/sprites/bosses/boss_02_plague_doctor.svg",
	"криомант": "res://assets/sprites/bosses/boss_03_cryomancer.svg",
	"техно_некромант": "res://assets/sprites/bosses/boss_04_techno_necromancer.svg",
	"астральный_пожиратель": "res://assets/sprites/bosses/boss_05_astral_devourer.svg",
	"мутант_гладиатор": "res://assets/sprites/bosses/boss_06_mutant_gladiator.svg",
	"безумный_алхимик": "res://assets/sprites/bosses/boss_07_mad_alchemist.svg",
	"кибер_разрушитель": "res://assets/sprites/bosses/boss_08_cyber_destroyer.svg",
	"королева_роя": "res://assets/sprites/bosses/boss_09_swarm_queen.svg",
	"архитектор_апокалипсиса": "res://assets/sprites/bosses/boss_10_apocalypse_architect.svg",
	"обелиск": "res://assets/sprites/bosses/obelisk.svg",
	"чёрная_дыра": "res://assets/sprites/bosses/black_hole.svg",
	"кокон": "res://assets/sprites/bosses/cocoon.svg",
	"лужа_кислоты": "res://assets/sprites/items_weapons/acid_puddle.svg",
	"пуля": "res://assets/sprites/items_weapons/bullet.svg",
	"вражеская_пуля": "res://assets/sprites/items_weapons/plasma_orb.svg",
	"снаряд_фамильяра": "res://assets/sprites/items_weapons/plasma_orb.svg",
	"плевок": "res://assets/sprites/items_weapons/acid_spit.svg",
	"кислота": "res://assets/sprites/items_weapons/acid_spit.svg",
	"паутина": "res://assets/sprites/items_weapons/web_zone.svg",
	"рикошет": "res://assets/sprites/items_weapons/ice_spike.svg",
	"цепь": "res://assets/sprites/world/chain.svg",
	"патроны": "res://assets/sprites/items_weapons/ammo_box.svg",
	"аптечка": "res://assets/sprites/items_weapons/medkit.svg",
	"консервы": "res://assets/sprites/items_weapons/canned_food.svg",
	"рыба": "res://assets/sprites/items_weapons/fish.svg",
	"ботинки": "res://assets/sprites/items_weapons/boots.svg",
	"бафф": "res://assets/sprites/items_weapons/buff_lightning.svg",
	"пистолет": "res://assets/sprites/items_weapons/pistol.svg",
	"дробовик": "res://assets/sprites/items_weapons/shotgun.svg",
	"автомат": "res://assets/sprites/items_weapons/assault_rifle.svg",
	"винтовка": "res://assets/sprites/items_weapons/sniper.svg",
	"пулемёт": "res://assets/sprites/items_weapons/smg.svg",
	"гранатомёт": "res://assets/sprites/items_weapons/grenade_launcher.svg",
	"тесла": "res://assets/sprites/items_weapons/plasma_gun.svg",
	"миниган": "res://assets/sprites/items_weapons/minigun.svg",
	"рельсотрон": "res://assets/sprites/items_weapons/railgun.svg",
	"ракетница": "res://assets/sprites/items_weapons/rocket_launcher.svg",
	"ружьё": "res://assets/sprites/items_weapons/assault_rifle.svg",
	"монета": "res://assets/sprites/items_weapons/coin.svg",
	"player_idle": "res://assets/sprites/player/player_idle.svg",
	"player_run": "res://assets/sprites/player/player_run.svg",
	"player_dash": "res://assets/sprites/player/player_dash.svg",
	"player_downed": "res://assets/sprites/player/player_downed.svg",
	"player_idle_p2": "res://assets/sprites/player/player_idle_p2.svg",
	"player_run_p2": "res://assets/sprites/player/player_run_p2.svg",
	"player_dash_p2": "res://assets/sprites/player/player_dash_p2.svg",
	"player_downed_p2": "res://assets/sprites/player/player_downed_p2.svg",
	"земля_асфальт": "res://assets/sprites/world/ground_asphalt.svg",
	"земля_треснувшая": "res://assets/sprites/world/ground_cracked.svg",
	"арена_бордюр": "res://assets/sprites/world/arena_border.svg",
}
var custom_skin: Texture2D = null
var custom_tex_cache := {}

## Арсенал: оружие i открывается на уровне (жизни) i+1.
## dmg — урон; interval — между выстрелами; mag — магазин; pellets — пуль за выстрел;
## spread — разброс; speed — скорость пули; splash/radius — урон по площади;
## pierce — сколько врагов пробивает одна пуля.
const WEAPONS := [
	{"name": "Пистолет", "dmg": 22.0, "interval": 0.28, "mag": 12, "pellets": 1, "spread": 0.03, "speed": 840.0, "splash": 0.0, "radius": 0.0, "pierce": 1, "reload": 3.0},
	{"name": "Дробовик", "dmg": 13.0, "interval": 0.85, "mag": 6, "pellets": 5, "spread": 0.22, "speed": 760.0, "splash": 0.0, "radius": 0.0, "pierce": 1},
	{"name": "Автомат", "dmg": 16.0, "interval": 0.13, "mag": 30, "pellets": 1, "spread": 0.06, "speed": 900.0, "splash": 0.0, "radius": 0.0, "pierce": 1},
	{"name": "Винтовка", "dmg": 70.0, "interval": 1.0, "mag": 5, "pellets": 1, "spread": 0.005, "speed": 1400.0, "splash": 0.0, "radius": 0.0, "pierce": 2},
	{"name": "Пулемёт", "dmg": 18.0, "interval": 0.09, "mag": 50, "pellets": 1, "spread": 0.09, "speed": 950.0, "splash": 0.0, "radius": 0.0, "pierce": 1},
	{"name": "Гранатомёт", "dmg": 55.0, "interval": 1.1, "mag": 4, "pellets": 1, "spread": 0.0, "speed": 520.0, "splash": 60.0, "radius": 70.0, "pierce": 1},
	{"name": "Тесла", "dmg": 30.0, "interval": 0.35, "mag": 14, "pellets": 1, "spread": 0.0, "speed": 1100.0, "splash": 0.0, "radius": 0.0, "pierce": 3},
	{"name": "Миниган", "dmg": 20.0, "interval": 0.06, "mag": 80, "pellets": 1, "spread": 0.12, "speed": 1000.0, "splash": 0.0, "radius": 0.0, "pierce": 1},
	{"name": "Рельсотрон", "dmg": 160.0, "interval": 1.3, "mag": 3, "pellets": 1, "spread": 0.0, "speed": 2000.0, "splash": 0.0, "radius": 0.0, "pierce": 99},
	{"name": "Ракетница", "dmg": 120.0, "interval": 1.2, "mag": 4, "pellets": 1, "spread": 0.0, "speed": 560.0, "splash": 130.0, "radius": 95.0, "pierce": 1},
]

var state: int = State.MENU
var life := 1
var cleared := 0
var wave_index := 1
var deaths := 0
var total_kills := 0
var weaken := 1.0

# Аномалии OUT OF CONTROL: случайные безумные события во время волн.
var anomaly_type := ""
var anomaly_name := ""
var anomaly_t := 0.0
var anomaly_speed_mult := 1.0
var anomaly_heal := 0.0
var anomaly_pspeed_mult := 1.0
var anomaly_reload_mult := 1.0
var anomaly_heal_p := 0.0
var anomaly_bad := false
var vision_fog := 120.0
var vision_cave := 320.0
var weaken_step := 0.05
var xp_base := 6
var xp_step := 4
var weapon_dmg_mult := 1.0
var paused := false
var last_weapon_unlocked := -1
## Таймер всплывающей плашки «НОВОЕ ОРУЖИЕ» (в кадрах).
var weapon_card_t := 0

## Магазин и монеты: баланс хранится по ключу авторитета игрока (в соло — 1).
var coins_store := {}
var shop_open := false
var shop_items: Array = []
var shop_bought := {}
var shop_refresh_used := false
var shop_continue_done := {}
var shop_discount := 1.0
var pending_after_shop := ""

## Постоянные бонусы магазина. Игрок создаётся заново каждую жизнь,
## поэтому покупки храним здесь и выдаём новому игроку при спавне.
var shop_bonus := {
	"dmg": 1.0,
	"speed": 1.0,
	"hp_add": 0.0,
	"dash": 0.0,
	"magnet": 1.0,
	"dynamite": false,
}


func reset_shop_bonus() -> void:
	shop_bonus = {
		"dmg": 1.0,
		"speed": 1.0,
		"hp_add": 0.0,
		"dash": 0.0,
		"magnet": 1.0,
		"dynamite": false,
	}


## Учитывает купленный товар на все следующие жизни игрока.
func add_shop_bonus(id: String) -> void:
	match id:
		"ammo":
			shop_bonus["dmg"] = float(shop_bonus["dmg"]) * 1.15
		"insoles":
			shop_bonus["speed"] = float(shop_bonus["speed"]) * 1.12
			shop_bonus["dash"] = minf(0.9, float(shop_bonus["dash"]) + 0.3)
		"armor":
			shop_bonus["hp_add"] = float(shop_bonus["hp_add"]) + ARMOR_HP_ADD
		"magnet":
			shop_bonus["magnet"] = float(shop_bonus["magnet"]) * 2.5
		"dynamite":
			shop_bonus["dynamite"] = true

## Сколько максимума HP даёт бронепластина (за одну покупку).
const ARMOR_HP_ADD := 20.0

const SHOP_POOL := [
	{"id": "medkit", "name": "Полная аптечка", "desc": "100% HP сразу", "price": 90},
	{"id": "armor", "name": "Бронепластина", "desc": "+20 к макс. HP", "price": 140},
	{"id": "ammo", "name": "Усиленные патроны", "desc": "+15% урон навсегда", "price": 160},
	{"id": "insoles", "name": "Скоростные стельки", "desc": "+12% скорость, рывок -0.3с", "price": 120},
	{"id": "magnet", "name": "Магнит для монет", "desc": "притягивание x2.5", "price": 110},
	{"id": "dynamite", "name": "Динамит", "desc": "взрыв толпы раз в 15с", "price": 130},
	{"id": "discount", "name": "Скидка", "desc": "-20% цены в магазинах", "price": 90},
	{"id": "wbuff", "name": "Смена бафа", "desc": "баф на текущее оружие", "price": 170},
]
var blur_amount := 0.0

## Панель отладки и баланса (~ / F1): все поля применяются мгновенно в реальном времени.
var dbg_player_speed := 1.0
var dbg_weapon_dmg := 1.0
var dbg_fire_rate := 1.0
var dbg_infinite_ammo := false
var dbg_zspeed := 1.0
var dbg_zhp := 1.0
var dbg_proj_speed := 1.0
var dbg_spawn_interval := 1.2
var dbg_max_zombies := 50
var dbg_boss_hp := 1.0
var dbg_boss_hp_final := 1.0
var dbg_boss_speed := 1.0
var dbg_boss_cd := 1.0
var dbg_telegraph := 1.0
var dbg_draw_player := false
var dbg_draw_zombies := false
var dbg_draw_zones := false
var dbg_player_radius := 1.0
var dbg_zombie_collision := true
var dbg_separate_mult := 1.0
var dbg_loot := 1.0

# Оружейные бафы: 4 уникальных вида, каждый встречается 1 раз за игру,
# на одно оружие можно повесить только один баф.
const WBUFF_KINDS := ["frost", "burn", "lightning", "reload"]
const WBUFF_INFO := {
	"frost": {"name": "ЗАМОРОЗКА", "icon": "frost", "desc": "-10% скорости цели при попадании", "color": Color("7fc8ff")},
	"burn": {"name": "ПОДЖОГ", "icon": "burn", "desc": "горение 3 с: 5% HP/с (боссы 2%), не обновляется", "color": Color("ff8030")},
	"lightning": {"name": "МОЛНИЯ", "icon": "lightning", "desc": "цепной разряд: 1% макс. HP соседям", "color": Color("ffe86a")},
	"reload": {"name": "БЫСТРАЯ ПЕРЕЗАРЯДКА", "icon": "reload", "desc": "перезарядка -5 с (мин. 0.1)", "color": Color("c0e0c0")},
}
var weapon_buffs := {}
var used_wbuffs: Array = []


func weapon_buff(windex: int) -> String:
	if weapon_buffs.has(windex):
		return str(weapon_buffs[windex])
	return ""


func apply_weapon_buff(windex: int) -> String:
	if weapon_buffs.has(windex):
		return str(weapon_buffs[windex])
	var free: Array = []
	for k in WBUFF_KINDS:
		if not used_wbuffs.has(k):
			free.append(k)
	if free.is_empty():
		return ""
	var kind: String = free[randi_range(0, free.size() - 1)]
	weapon_buffs[windex] = kind
	used_wbuffs.append(kind)
	return kind
var ammo_per_pickup := 40
var start_reserve := 120
var player_level := 1
var player_xp := 0
var lives_left := MAX_LIVES
var last_death_cause := "неизвестная причина"
var player: Node2D = null
var boss: Node2D = null

var start_level := 1
var skin_index := 0
var hardcore := false
var menu_row := 0
var game_mode := 0
var arena_winner := 0
var map_index := 0
var location_index := 0

# Локация на каждый уровень: своя палитра земли и свой набор декораций.
# kinds: 0 — пятна, 1 — трава, 2 — трещины, 3 — камни, 4 — кости, 5 — кристаллы/грибы.
const LOCATIONS := [
	{"name": "Пустошь", "desc": "нейтральная зона", "ground": Color("b09468"), "spot": Color("8f7c58"), "spot2": Color("a5906a"), "grass": Color("7a6a45"), "crack": Color(0.35, 0.29, 0.19, 0.5), "accent": Color("9adf8a"), "kinds": [0, 1, 2], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.0, "armor": 1.0, "food": 1.0, "spikes": 1.0, "dark": false, "burn": 0.0},
	{"name": "Гниющий лес", "desc": "гниль — зомби крепче на 10%", "ground": Color("5a6b42"), "spot": Color("42522f"), "spot2": Color("4e5f38"), "grass": Color("33421f"), "crack": Color(0.12, 0.18, 0.08, 0.5), "accent": Color("c05a6a"), "kinds": [0, 1, 5], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.1, "zdmg": 1.0, "armor": 1.0, "food": 1.0, "spikes": 1.0, "dark": false, "burn": 0.0},
	{"name": "Пшеничное поле", "desc": "урожай — еда падает в 2 раза чаще", "ground": Color("a89a4e"), "spot": Color("8f8240"), "spot2": Color("9c8f48"), "grass": Color("6e6426"), "crack": Color(0.4, 0.36, 0.18, 0.45), "accent": Color("ffe9a0"), "kinds": [1, 2, 0], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.0, "armor": 1.0, "food": 2.0, "spikes": 1.0, "dark": false, "burn": 0.0},
	{"name": "Скалистые горы", "desc": "обвалы — камнепад, зомби крепче на 10%", "ground": Color("8a8378"), "spot": Color("6e675c"), "spot2": Color("7c756a"), "grass": Color("5c564c"), "crack": Color(0.3, 0.28, 0.25, 0.55), "accent": Color("c8d8e8"), "kinds": [2, 3, 0], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.0, "armor": 1.0, "food": 1.0, "spikes": 1.5, "dark": false, "burn": 0.0},
	{"name": "Болотная топь", "desc": "трясина — все двигаются на 15% медленнее", "ground": Color("4a5a3a"), "spot": Color("3a4a2c"), "spot2": Color("42522f"), "grass": Color("2c3a1c"), "crack": Color(0.1, 0.16, 0.08, 0.6), "accent": Color("9adf3a"), "kinds": [0, 1, 5], "zspeed": 0.85, "pspeed": 0.85, "zhp": 1.0, "zdmg": 1.0, "armor": 1.0, "food": 1.0, "spikes": 1.0, "dark": false, "burn": 0.0},
	{"name": "Пещера", "desc": "вечная тьма — видимость ограничена", "ground": Color("4a4440"), "spot": Color("3a3532"), "spot2": Color("423d39"), "grass": Color("2e2b28"), "crack": Color(0.16, 0.14, 0.13, 0.7), "accent": Color("8ad0ff"), "kinds": [3, 5, 2], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.0, "armor": 1.0, "food": 1.0, "spikes": 1.0, "dark": true, "burn": 0.0},
	{"name": "Мёртвый город", "desc": "толпы — зомби на 15% быстрее", "ground": Color("6e6e72"), "spot": Color("58585e"), "spot2": Color("626268"), "grass": Color("4a4a50"), "crack": Color(0.15, 0.15, 0.17, 0.6), "accent": Color("c0c0c8"), "kinds": [2, 3, 4], "zspeed": 1.15, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.0, "armor": 1.0, "food": 1.0, "spikes": 1.0, "dark": false, "burn": 0.0},
	{"name": "Подземелье", "desc": "камень — зомби получают на 20% меньше урона", "ground": Color("3e3834"), "spot": Color("302b28"), "spot2": Color("383330"), "grass": Color("26221f"), "crack": Color(0.12, 0.1, 0.09, 0.75), "accent": Color("c07a3a"), "kinds": [2, 4, 3], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.0, "armor": 0.8, "food": 1.0, "spikes": 1.0, "dark": false, "burn": 0.0},
	{"name": "Выжженная земля", "desc": "жара — ты теряешь 1.5 HP/сек", "ground": Color("7a5a40"), "spot": Color("64483a"), "spot2": Color("6e5240"), "grass": Color("4c382c"), "crack": Color(0.24, 0.14, 0.08, 0.65), "accent": Color("ff8a4a"), "kinds": [0, 2, 3], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.0, "armor": 1.0, "food": 1.0, "spikes": 1.0, "dark": false, "burn": 1.5},
	{"name": "Логово Колосса", "desc": "логово — зомби бьют на 20% больнее", "ground": Color("3a3026"), "spot": Color("2c241c"), "spot2": Color("342a20"), "grass": Color("221c14"), "crack": Color(0.1, 0.08, 0.06, 0.8), "accent": Color("c04030"), "kinds": [3, 5, 4], "zspeed": 1.0, "pspeed": 1.0, "zhp": 1.0, "zdmg": 1.2, "armor": 1.0, "food": 1.0, "spikes": 1.0, "dark": false, "burn": 0.0},
]
var world_w := 1920.0
var world_h := 1080.0

## Общий множитель размера моделей (игрок, зомби, боссы, предметы, снаряды).
## Увеличивает только картинку: хитбоксы, урон и баланс не меняются.
const MODEL_SCALE := 1.6

const MODES := ["Одиночный", "Арена", "Кооператив (2 игрока)"]
## Кооп-баланс (2 игрока): зомби +60% HP, боссы +80% HP, волны +40% (скорость не растёт).
const COOP_ZOMBIE_HP := 1.6
const COOP_BOSS_HP := 1.8
const COOP_WAVE := 1.4

## Сетевые ссылки (заполняются main.setup_net): контейнер сущностей и MultiplayerSpawner.
var net_active := false
var net_container: Node = null
var net_spawner: MultiplayerSpawner = null
var _net_entity_counter := 0
## Окно выбора оружия в конце уровня (кооп): открыто, пока оба не выбрали баф.
var weapon_select_open := false
var weapon_choices := {}
## Персональные бафы оружия в коопе: "индекс_оружия_peer" -> вид бафа.
var coop_weapon_buffs := {}

const MAPS := [
	{"name": "Пустошь", "ground": Color("b09468"), "spot": Color("8f7c58"), "spot2": Color("a5906a"), "grass": Color("7a6a45"), "crack": Color(0.35, 0.29, 0.19, 0.5)},
	{"name": "Гниющий лес", "ground": Color("5a6b42"), "spot": Color("42522f"), "spot2": Color("4e5f38"), "grass": Color("33421f"), "crack": Color(0.12, 0.18, 0.08, 0.5)},
	{"name": "Мёртвый город", "ground": Color("6e6e72"), "spot": Color("58585e"), "spot2": Color("626268"), "grass": Color("4a4a50"), "crack": Color(0.15, 0.15, 0.17, 0.6)},
]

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


func request_damage_number(pos: Vector2, amount: float, color: Color) -> void:
	damage_number_requested.emit(pos, amount, color)


func request_ring(pos: Vector2, color: Color, radius: float) -> void:
	ring_requested.emit(pos, color, radius)


func request_blood(pos: Vector2, color: Color, count: int) -> void:
	blood_requested.emit(pos, color, count)


## VFX-фасад: локальные эффекты через движок частиц main.gd (без репликации — визуал).
func fx_shake(v: float) -> void:
	get_tree().call_group("main", "_add_shake", v)


func fx_dust(pos: Vector2, n: int = 3) -> void:
	get_tree().call_group("main", "_fx_dust", pos, n)


func fx_sparks(pos: Vector2, col: Color, n: int = 6, spd: float = 140.0) -> void:
	get_tree().call_group("main", "_fx_sparks", pos, col, n, spd)


func fx_flame(pos: Vector2, n: int = 4) -> void:
	get_tree().call_group("main", "_fx_flame", pos, n)


func fx_smoke(pos: Vector2, n: int = 4, col: Color = Color(0.35, 0.35, 0.35, 0.4)) -> void:
	get_tree().call_group("main", "_fx_smoke", pos, n, col)


func fx_shard(pos: Vector2, col: Color, n: int = 6, spd: float = 120.0) -> void:
	get_tree().call_group("main", "_fx_shard", pos, col, n, spd)


func fx_shell(pos: Vector2, side: Vector2) -> void:
	get_tree().call_group("main", "_fx_shell", pos, side)


func fx_ghost(pos: Vector2, r: float, col: Color) -> void:
	get_tree().call_group("main", "_fx_ghost", pos, r, col)


func fx_pulse(pos: Vector2, col: Color, r0: float, r1: float, t: float = 0.45) -> void:
	get_tree().call_group("main", "_fx_pulse", pos, col, r0, r1, t)


func fx_arc(a: Vector2, b: Vector2, col: Color) -> void:
	get_tree().call_group("main", "_fx_arc", a, b, col)


func fx_text(pos: Vector2, txt: String, col: Color, size: int = 13) -> void:
	get_tree().call_group("main", "_fx_text", pos, txt, col, size)


func fx_suck(pos: Vector2, r: float, col: Color) -> void:
	get_tree().call_group("main", "_fx_suck", pos, r, col)


func fx_light(pos: Vector2, col: Color) -> void:
	get_tree().call_group("main", "_fx_light", pos, col)


var curse_vignette := 0.0
## Красная виньетка при получении урона (сек).
var damage_vignette := 0.0
var _hit_shader: Shader = null


## Шейдер белой вспышки при попадании (hit_flash) — свой экземпляр на спрайт.
func hit_flash_material() -> ShaderMaterial:
	if _hit_shader == null:
		_hit_shader = Shader.new()
		_hit_shader.code = "shader_type canvas_item;\nuniform float flash : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() {\n\tvec4 tex = texture(TEXTURE, UV);\n\tCOLOR = tex * COLOR;\n\tCOLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);\n}"
	var m := ShaderMaterial.new()
	m.shader = _hit_shader
	return m


func coins_of(key: int) -> int:
	return int(coins_store.get(key, 0))


func add_coins(key: int, n: int) -> void:
	coins_store[key] = coins_of(key) + n


func roll_shop_items() -> void:
	var prev: Array = shop_items
	var picked: Array = []
	for _attempt in range(60):
		picked = []
		var pool := SHOP_POOL.duplicate(true)
		for _k in range(3):
			var i := randi_range(0, pool.size() - 1)
			picked.append(str(pool[i].id))
			pool.remove_at(i)
		var diff := 0
		for id in picked:
			if not prev.has(id):
				diff += 1
		if prev.is_empty() or diff >= 2:
			break
	shop_items = picked


func shop_price(id: String) -> int:
	for it in SHOP_POOL:
		if str(it.id) == id:
			return maxi(1, roundi(float(it.price) * shop_discount))
	return 9999


func skin() -> Dictionary:
	return SKINS[skin_index]


func menu_move(delta: int) -> void:
	menu_row = clampi(menu_row + delta, 0, 3)


func menu_adjust(delta: int) -> void:
	match menu_row:
		0:
			start_level = clampi(start_level + delta, 1, BOSS_LIFE)
		1:
			skin_index = wrapi(skin_index + delta, 0, SKINS.size())
			custom_rescan()
		2:
			hardcore = not hardcore
		3:
			game_mode = wrapi(game_mode + delta, 0, MODES.size())


func _ready() -> void:
	_load_custom_skin()


## Ищет файл скина игрока: custom/скин.png или старое имя custom_skin.png/jpg/webp
## (рядом с игрой, в user://, в папке проекта).
func _load_custom_skin() -> void:
	custom_skin = custom_tex("скин")
	if custom_skin != null:
		return
	var exe_dir := OS.get_executable_path().get_base_dir()
	var dirs := [exe_dir, "user://", "res://"]
	for d: String in dirs:
		for n: String in CUSTOM_SKIN_NAMES:
			var p := d.path_join(n)
			if FileAccess.file_exists(p):
				var img := Image.load_from_file(p)
				if img != null:
					custom_skin = ImageTexture.create_from_image(img)
					return


func custom_rescan() -> void:
	custom_tex_cache.clear()
	_load_custom_skin()


## Картинка объекта по имени файла (без расширения): ищется в папке custom
## рядом с игрой, затем в user://custom, в res://custom, затем просто
## <имя>.png рядом с игрой. Результат кешируется.
func custom_tex(slug: String) -> Texture2D:
	if slug == "":
		return null
	if custom_tex_cache.has(slug):
		return custom_tex_cache[slug]
	var tex: Texture2D = null
	var exe_dir := OS.get_executable_path().get_base_dir()
	var dirs := [exe_dir.path_join("custom"), "user://custom", "res://custom", exe_dir, "user://", "res://"]
	for d: String in dirs:
		for e: String in CUSTOM_TEX_EXTS:
			var p := d.path_join(slug + "." + e)
			if FileAccess.file_exists(p):
				var img := Image.load_from_file(p)
				if img != null:
					tex = ImageTexture.create_from_image(img)
					break
		if tex != null:
			break
	if tex == null:
		var fp: String = SPRITE_FALLBACK.get(slug, "")
		if fp != "" and ResourceLoader.exists(fp):
			tex = load(fp) as Texture2D
	custom_tex_cache[slug] = tex
	return tex


func weapon_slug(i: int) -> String:
	return WEAPONS[clampi(i, 0, WEAPONS.size() - 1)].name.to_lower()


## Дочерний узел Sprite2D со своей картинкой (custom/<имя>.png) поверх объекта.
## target_h — высота картинки в пикселях мира, offset — смещение от центра.
## Если файла нет, ничего не добавляет и возвращает null.
## Готовая картинка заменяет кодовую графику: узел помечается метой has_custom_img
## (скрипты пропускают свою отрисовку), дочерний "Visual" скрывается.
func apply_custom_sprite(node: Node2D, slug: String, target_h: float, offset := Vector2.ZERO, max_w := 0.0) -> Sprite2D:
	var tex := custom_tex(slug)
	if tex == null:
		return null
	node.set_meta("custom_img_params", [slug, target_h, offset, max_w])
	var s := Sprite2D.new()
	s.name = "CustomImg"
	var k := target_h * MODEL_SCALE / maxf(1.0, float(tex.get_height()))
	if max_w > 0.0:
		k = minf(k, max_w * MODEL_SCALE / maxf(1.0, float(tex.get_width())))
	s.texture = tex
	s.scale = Vector2(k, k)
	s.position = offset
	node.add_child(s)
	node.set_meta("has_custom_img", true)
	var vis: Node = node.get_node_or_null("Visual")
	if vis is Node2D:
		(vis as Node2D).visible = false
	return s


## Сколько картинок лежит в папках custom (по уникальным именам файлов).
func custom_files_found() -> int:
	var names := {}
	var exe_dir := OS.get_executable_path().get_base_dir()
	var dirs := [exe_dir.path_join("custom"), "user://custom", "res://custom"]
	for d: String in dirs:
		var dir := DirAccess.open(d)
		if dir == null:
			continue
		for f: String in dir.get_files():
			if f.get_extension().to_lower() in CUSTOM_TEX_EXTS:
				names[f.get_basename()] = true
	return names.size()


func custom_skin_status() -> String:
	if custom_skin != null:
		return "%dx%d загружен" % [custom_skin.get_width(), custom_skin.get_height()]
	return "нет custom_skin.png рядом с игрой"


func loc() -> Dictionary:
	return LOCATIONS[location_index]


## Кэш списков групп на один кадр: вместо десятков get_nodes_in_group за кадр
## (каждый строит новый массив) все горячие циклы читают один снапшот.
var _pg_frame := -1
var _pg_cache := {}
var _pr_frame := -1
var _pr_cache := {}


func physics_group(group: String) -> Array:
	var f := Engine.get_physics_frames()
	if f != _pg_frame:
		_pg_frame = f
		_pg_cache.clear()
	if not _pg_cache.has(group):
		_pg_cache[group] = get_tree().get_nodes_in_group(group)
	var arr: Array = _pg_cache[group]
	for n in arr:
		if not is_instance_valid(n):
			_pg_cache[group] = arr.filter(func(v): return is_instance_valid(v))
			return _pg_cache[group]
	return arr


func process_group(group: String) -> Array:
	var f := Engine.get_process_frames()
	if f != _pr_frame:
		_pr_frame = f
		_pr_cache.clear()
	if not _pr_cache.has(group):
		_pr_cache[group] = get_tree().get_nodes_in_group(group)
	var arr: Array = _pr_cache[group]
	for n in arr:
		if not is_instance_valid(n):
			_pr_cache[group] = arr.filter(func(v): return is_instance_valid(v))
			return _pr_cache[group]
	return arr


func push_msg(text: String, color: Color = Color("f2e4c0")) -> void:
	messages.append({"text": text, "color": color, "t": 260})
	if messages.size() > 5:
		messages.pop_front()
	if net_active and multiplayer.is_server():
		rpc("rpc_push_msg", text, color)


## Синхронизация игровых сообщений с хоста.
@rpc("authority", "call_remote", "reliable")
func rpc_push_msg(text: String, color: Color) -> void:
	messages.append({"text": text, "color": color, "t": 260})
	if messages.size() > 5:
		messages.pop_front()


func clear_messages() -> void:
	messages.clear()


func tick_messages() -> void:
	if weapon_card_t > 0:
		weapon_card_t -= 1
	for i in range(messages.size() - 1, -1, -1):
		messages[i].t -= 1
		if messages[i].t <= 0:
			messages.remove_at(i)


func weaken_pct() -> int:
	return int(round((1.0 - weaken) * 100.0))


func xp_needed() -> int:
	return xp_base + (player_level - 1) * xp_step


func add_xp(amount: int) -> void:
	player_xp += amount
	while player_xp >= xp_needed():
		player_xp -= xp_needed()
		player_level += 1
		leveled_up.emit(player_level)
	if net_active and multiplayer.is_server():
		rpc("rpc_xp", player_level, player_xp, total_kills)


## Синхронизация прогресса (уровень/XP/убийства) с хоста на клиент.
@rpc("authority", "call_remote", "reliable")
func rpc_xp(level: int, xp: int, kills: int) -> void:
	var old_level := player_level
	player_level = level
	player_xp = xp
	total_kills = kills
	if level > old_level and is_instance_valid(player):
		player.apply_level_up()


## Баф оружия с учётом персональных кооп-бафов.
func weapon_buff_for(windex: int, pl: Node = null) -> String:
	if net_active and pl != null:
		var v = coop_weapon_buffs.get("%d_%d" % [windex, int(pl.name)])
		return str(v) if v != null else ""
	return weapon_buff(windex)


## Можно ли упаковать значение в spawn-данные (простые типы без ссылок на узлы).
func _net_serializable(v) -> bool:
	return v is int or v is float or v is bool or v is String or v is Vector2 or v is Color


## Спавн реплицируемой сущности вместо add_child: в одиночной игре — обычный спавн,
## в коопе — через MultiplayerSpawner (вызов только у хоста), клиент получает узел сам.
func net_spawn_node(node: Node, node_name := "") -> Node:
	if not net_active:
		net_container.add_child(node)
		return node
	var props := {}
	for p in node.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v = node.get(p.name)
			if _net_serializable(v):
				props[p.name] = v
	if node is Node2D:
		props["position"] = node.position
		props["rotation"] = node.rotation
		props["scale"] = node.scale
		props["modulate"] = node.modulate
		props["visible"] = node.visible
	for m in node.get_meta_list():
		var mv = node.get_meta(m)
		if _net_serializable(mv) or mv is PackedVector2Array:
			props["_meta_" + m] = mv
	if node_name == "":
		_net_entity_counter += 1
		if _net_entity_counter > 999999:
			_net_entity_counter = 1
		node_name = "E%d" % _net_entity_counter
	if not node.is_inside_tree() and node.scene_file_path != "":
		var spawned: Node = net_spawner.spawn({"scene": node.scene_file_path, "props": props, "name": node_name})
		# Шаблон не попадает в дерево: он больше не нужен, иначе утечка на хосте.
		node.free()
		return spawned
	return net_spawner.spawn({"scene": node.scene_file_path, "props": props, "name": node_name})


## Фабрика спавна MultiplayerSpawner: одинаково работает у хоста и клиента.
func net_spawn_func(data: Variant) -> Node:
	var d: Dictionary = data
	var node: Node = (load(str(d.scene)) as PackedScene).instantiate()
	node.name = str(d.get("name", ""))
	var props: Dictionary = d.get("props", {})
	for k in props:
		if k.begins_with("_meta_"):
			node.set_meta(k.substr(6), props[k])
		else:
			node.set(k, props[k])
	if node.has_meta("custom_img_params"):
		var ci: Array = node.get_meta("custom_img_params")
		Game.apply_custom_sprite(node, str(ci[0]), float(ci[1]), ci[2] if ci.size() > 2 else Vector2.ZERO, float(ci[3]) if ci.size() > 3 else 0.0)
	if "is_boss" in node and node.is_boss:
		Game.boss = node
	if net_active:
		make_synchronizer(node)
	return node


## Синхронизатор состояния: позиция + все простые скриптовые переменные узла.
func make_synchronizer(node: Node) -> MultiplayerSynchronizer:
	var sync := MultiplayerSynchronizer.new()
	sync.name = "NetSync"
	var cfg := SceneReplicationConfig.new()
	if not ("net_pos" in node):
		cfg.add_property(NodePath(":position"))
	for p in node.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v = node.get(p.name)
			if _net_serializable(v):
				cfg.add_property(NodePath(":" + p.name))
	sync.replication_config = cfg
	# Ограничение частоты: 30 Гц для игроков, 20 Гц для остального.
	# Без ограничения волна из 100+ сущностей забивает канал и RPC опаздывают.
	sync.replication_interval = 0.033 if ("net_pos" in node) else 0.05
	node.add_child(sync)
	return sync


func confirm() -> void:
	match state:
		State.MENU:
			if game_mode == 2:
				set_state(State.LOBBY)
				return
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
		State.DEATH:
			_begin_life(life)
		State.INTERLUDE:
			cleared = maxi(cleared, life)
			if life >= BOSS_LIFE:
				set_state(State.GAMEOVER)
			else:
				go_next_life()
		State.GAMEOVER:
			set_state(State.MENU)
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
	paused = false
	anomaly_bad = false
	last_weapon_unlocked = -1
	weapon_card_t = 0
	blur_amount = 0.0
	total_kills = 0
	weaken = 1.0
	reset_weapon_buffs()
	player_level = 1
	player_xp = 0
	arena_winner = 0
	coins_store = {}
	shop_open = false
	shop_items = []
	shop_bought = {}
	shop_refresh_used = false
	shop_continue_done = {}
	shop_discount = 1.0
	reset_shop_bonus()
	pending_after_shop = ""
	if game_mode == 1:
		location_index = randi_range(0, LOCATIONS.size() - 1)
		cleared = 0
		lives_left = 2
		player = null
		boss = null
		life = 1
		wave_index = 1
		set_state(State.PLAY)
		return
	cleared = start_level - 1
	lives_left = clampi(MAX_LIVES - start_level + 1, 1, MAX_LIVES)
	_begin_life(start_level)


func go_next_life() -> void:
	_begin_life(life + 1)


func _begin_life(n: int) -> void:
	set_story_for(n)
	story_chars = 0.0
	story_done = false
	set_state(State.STORY)


func set_story_for(n: int) -> void:
	life = n
	wave_index = 1
	location_index = clampi(n - 1, 0, LOCATIONS.size() - 1)
	if n == 1:
		story_lines = base_story()
	elif n == 3:
		story_lines = lukashenko_story()
	elif n == 5:
		story_lines = mass_story()
	elif n == BOSS_LIFE:
		story_lines = final_story()
	else:
		story_lines = next_story(n)


func net_player_effect(pl: Node, kind: String, windex: int) -> void:
	if net_active and pl.get_multiplayer_authority() != multiplayer.get_unique_id():
		pl.rpc_id(int(pl.name), "net_pickup", kind, windex)
	else:
		pl.apply_pickup(kind, windex)


func player_died(cause: String) -> void:
	deaths += 1
	weaken = maxf(0.1, weaken - weaken_step)
	lives_left -= 1
	last_death_cause = cause
	if lives_left <= 0:
		set_state(State.GAMEOVER)
	else:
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
		"Вокруг, ковыляя на гниющих ногах, бредут ОНИ.",
		"Рядом лежит ружьё. У тебя %d жизней — не трать их зря." % MAX_LIVES,
		"Дойди до уровня %d и убей того, кто правит тут." % BOSS_LIFE,
	]


func next_story(n: int) -> Array[String]:
	return [
		"Жизнь №%d. Очередной человек приходит в пустошь." % n,
		"Он ничего не знает о тех, кто погиб здесь до него.",
		"В метре от него стоит ОН — бывший человек, застывший зомби.",
		"Аккуратно, не дыша, новичок забирает его ружьё.",
		"Впереди — гнилые силуэты. Снова.",
	]


func lukashenko_story() -> Array[String]:
	return [
		"Уровень %d. Земля гудит, как трактор на рассвете." % 3,
		"Вокруг толпятся зомби-картошки — его любимое войско.",
		"А из бурьяна поднимается ОН. Зомбарь Лукашенко.",
		"Усы. Взгляд. И поле мёртвой картошки до горизонта.",
		"СТРЕЛЯЙ.",
	]


func mass_story() -> Array[String]:
	return [
		"Уровень %d. Воздух дрожит, земля проваливается." % 5,
		"Из землянок поднимается ЗОМБИ-МАССА — клубок тел.",
		"Каждые 7 секунд она выплёвывает трёх новых зомби.",
		"Жуй патроны. Она — жуёт тебя.",
	]


func final_story() -> Array[String]:
	return [
		"Уровень %d. Небо наливается зелёным." % BOSS_LIFE,
		"Из-за горизонта поднимается ГОЛОВА. Огромная. Зрячая.",
		"Руки Колосса бьют по земле. Пасть плюётся смертями.",
		"Бей по голове — тело не твоя забота. Голова — да.",
	]


func ending_lines() -> Array[String]:
	return [
		"Колосс пустоши рассыпается. Пустошь замолкает впервые за всё время.",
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


func reset_weapon_buffs() -> void:
	weapon_buffs = {}
	used_wbuffs = []
