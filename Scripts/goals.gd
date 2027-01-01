extends RefCounted
# Щоденне завдання і досягнення. Лічильники живуть у menu_data, нагороду забирають у меню

# вид: [скільки треба, нагорода]
const DAILY = {"kill": [30, 250], "streak": [3, 250], "blast": [5, 300], "plate": [3, 300], "quiet": [4, 300], "wave": [6, 350], "ult": [3, 250], "level": [2, 300]}
# назва: [який лічильник, скільки треба, нагорода]
const ACH = {
	"first": ["kill", 1, 100], "hunter": ["kill", 100, 300], "army": ["kill", 1000, 2000],
	"shadow": ["quiet", 20, 500], "demo": ["blast", 20, 500], "breaker": ["plate", 10, 500],
	"boss": ["boss", 1, 700], "combo": ["combo", 10, 800], "wave10": ["best_wave", 10, 800],
	"night": ["best_night", 5, 800], "keeper": ["best_defend", 5, 800], "story": ["story", 1, 3000]
}

static func today() -> int:
	var d = Time.get_date_dict_from_system()
	return d.year * 10000 + d.month * 100 + d.day

# Завдання дня однакове весь день і міняється опівночі
static func daily(g: Node) -> Dictionary:
	var d = g.menu_data.get("daily")
	var day = today()
	if typeof(d) != TYPE_DICTIONARY or int(d.get("day", 0)) != day or not DAILY.has(d.get("kind", "")):
		var kinds = DAILY.keys()
		var kind = kinds[hash(day) % kinds.size()]
		d = {"day": day, "kind": kind, "goal": DAILY[kind][0], "pay": DAILY[kind][1], "have": 0, "taken": false}
		g.menu_data["daily"] = d
	return d

static func stats(g: Node) -> Dictionary:
	if typeof(g.menu_data.get("stats")) != TYPE_DICTIONARY: g.menu_data["stats"] = {}
	return g.menu_data["stats"]

static func have(g: Node, name: String) -> int:
	var key: String = ACH[name][0]
	if key == "best_wave": return g.best_wave
	if key == "story": return int(not g.endings.is_empty())
	return int(stats(g).get(key, 0))

static func taken(g: Node) -> Array:
	if typeof(g.menu_data.get("ach")) != TYPE_ARRAY: g.menu_data["ach"] = []
	return g.menu_data["ach"]

static func add(g: Node, kind: String, amount: int = 1):
	if not g: return
	var s = stats(g)
	s[kind] = int(s.get(kind, 0)) + amount
	var d = daily(g)
	if d["kind"] == kind: d["have"] = mini(d["goal"], int(d["have"]) + amount)

# Лічильник-рекорд (найдовша серія, найдальша хвиля): тримаємо найбільше
static func top(g: Node, kind: String, value: int):
	if not g: return
	var s = stats(g)
	s[kind] = maxi(int(s.get(kind, 0)), value)

# Скільки нагород чекає
static func ready_count(g: Node) -> int:
	var d = daily(g)
	var n = int(d["have"] >= d["goal"] and not d["taken"])
	for name in ACH:
		if not name in taken(g) and have(g, name) >= ACH[name][1]: n += 1
	return n

static func claim_daily(g: Node) -> int:
	var d = daily(g)
	if d["taken"] or d["have"] < d["goal"]: return 0
	d["taken"] = true
	return d["pay"]

static func claim(g: Node, name: String) -> int:
	if name in taken(g) or have(g, name) < ACH[name][1]: return 0
	taken(g).append(name)
	return ACH[name][2]
