extends RefCounted
const Goals = preload("res://Scripts/goals.gd")
# Контракти: завжди три активні завдання. Виконане забирають у меню, на його місце приходить нове

# blast - вбити вибухом, plate - зламати щит, quiet - вбити тихо
# вид: [скільки треба, приріст за кожні виконані три, нагорода, приріст нагороди]
const KINDS = {
	"kill": [12, 5, 80, 30],
	"gang": [4, 2, 90, 35],
	"coin": [30, 10, 70, 25],
	"near": [8, 3, 80, 25],
	"level": [2, 1, 120, 40],
	"jump": [4, 2, 70, 25],
	"streak": [3, 1, 80, 30],
	"blast": [4, 2, 90, 30],
	"plate": [3, 1, 90, 30],
	"quiet": [3, 1, 90, 35],
	"km": [8, 3, 90, 30]
}

# Завдання, які можна виконати лише за кермом
const DRIVING = ["gang", "coin", "near", "jump", "km"]
const Cars = preload("res://Scripts/cars.gd")

static func usable(kind: String) -> bool:
	return KINDS.has(kind) and (Cars.ON or not kind in DRIVING)

static func new_quest(done: int, taken: Array) -> Dictionary:
	var free = KINDS.keys().filter(func(k): return usable(k) and not taken.has(k))
	var kind = free.pick_random()
	var k = KINDS[kind]
	var step = mini(int(done / 3.0), 8)
	return {"kind": kind, "goal": k[0] + k[1] * step, "have": 0.0, "pay": k[2] + k[3] * step}

# Приводить збережені контракти до ладу: рівно три, без невідомих видів
static func ready(data) -> Dictionary:
	var q = data if typeof(data) == TYPE_DICTIONARY else {}
	var done = int(q.get("done", 0))
	var list = q.get("list", []).filter(func(x): return typeof(x) == TYPE_DICTIONARY and usable(x.get("kind", "")))
	while list.size() < 3: list.append(new_quest(done, list.map(func(x): return x["kind"])))
	return {"done": done, "list": list.slice(0, 3)}

static func add(g: Node, kind: String, amount: float = 1.0):
	if not g: return
	Goals.add(g, kind, int(amount))
	var q = ready(g.menu_data.get("quests"))
	for x in q["list"]:
		if x["kind"] == kind: x["have"] = minf(x["goal"], x["have"] + amount)
	g.menu_data["quests"] = q

# Повертає нагороду або 0, якщо контракт ще не виконано
static func claim(q: Dictionary, i: int) -> int:
	var x = q["list"][i]
	if x["have"] < x["goal"]: return 0
	q["done"] += 1
	var taken = q["list"].map(func(a): return a["kind"]) # і щойно виконане теж не повторюємо
	q["list"][i] = new_quest(q["done"], taken)
	return x["pay"]
