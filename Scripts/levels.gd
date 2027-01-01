extends RefCounted
# 19 локацій і лігво Глави на 15-му. Назви (l1..l20) лежать у loc.gd. cols/rows - кількість кімнат, extra - шанс зайвих дверей,
# open - шанс, що стіни між кімнатами немає зовсім

const LIST = [
	{"cols": 3, "rw": 380, "rh": 340, "kinds": ["living", "bedroom", "kitchen"], "extra": 0.3, "open": 0.0, "ground": Color(0.14, 0.29, 0.13), "tint": Color(1.0, 1.0, 1.0), "wall": Color(0.16, 0.09, 0.05)},
	{"cols": 4, "rw": 360, "rh": 320, "kinds": ["garage", "garage", "storage"], "extra": 0.2, "open": 0.2, "ground": Color(0.22, 0.20, 0.16), "tint": Color(0.8, 0.8, 0.85), "wall": Color(0.25, 0.12, 0.08)},
	{"cols": 4, "rw": 420, "rh": 340, "kinds": ["office", "office", "living"], "extra": 0.1, "open": 0.0, "ground": Color(0.18, 0.19, 0.22), "tint": Color(0.85, 0.95, 1.15), "wall": Color(0.08, 0.10, 0.16)},
	{"cols": 4, "rw": 440, "rh": 360, "kinds": ["club", "club", "living"], "extra": 0.4, "open": 0.55, "ground": Color(0.09, 0.07, 0.13), "tint": Color(1.2, 0.7, 1.4), "wall": Color(0.35, 0.05, 0.3)},
	{"cols": 5, "rw": 370, "rh": 330, "kinds": ["ward", "ward", "bath", "office"], "extra": 0.15, "open": 0.0, "ground": Color(0.20, 0.24, 0.22), "tint": Color(1.35, 1.5, 1.45), "wall": Color(0.45, 0.55, 0.55)},
	{"cols": 5, "rw": 430, "rh": 370, "kinds": ["storage", "hall"], "extra": 0.3, "open": 0.6, "ground": Color(0.24, 0.22, 0.18), "tint": Color(0.9, 0.85, 0.7), "wall": Color(0.30, 0.24, 0.10)},
	{"cols": 4, "rw": 400, "rh": 350, "kinds": ["living", "bedroom", "kitchen", "bath"], "extra": 0.35, "open": 0.0, "ground": Color(0.78, 0.83, 0.90), "tint": Color(1.1, 1.0, 0.95), "wall": Color(0.28, 0.16, 0.10)},
	{"cols": 5, "rw": 400, "rh": 340, "kinds": ["storage", "kitchen"], "extra": 0.1, "open": 0.15, "ground": Color(0.15, 0.14, 0.13), "tint": Color(0.75, 0.9, 0.7), "wall": Color(0.16, 0.30, 0.14)},
	{"cols": 6, "rw": 360, "rh": 330, "kinds": ["bedroom", "bedroom", "bath"], "extra": 0.2, "open": 0.0, "ground": Color(0.13, 0.20, 0.24), "tint": Color(1.25, 0.85, 0.7), "wall": Color(0.35, 0.10, 0.10)},
	{"cols": 5, "rw": 450, "rh": 370, "kinds": ["casino", "casino", "office"], "extra": 0.3, "open": 0.4, "ground": Color(0.10, 0.10, 0.10), "tint": Color(0.7, 1.3, 0.8), "wall": Color(0.55, 0.40, 0.05)},
	{"cols": 5, "rw": 440, "rh": 380, "kinds": ["storage", "hall"], "extra": 0.4, "open": 0.7, "ground": Color(0.55, 0.45, 0.24), "tint": Color(1.3, 1.1, 0.8), "wall": Color(0.36, 0.28, 0.14)},
	{"cols": 6, "rw": 400, "rh": 360, "kinds": ["living", "office", "kitchen", "bedroom"], "extra": 0.15, "open": 0.1, "ground": Color(0.10, 0.22, 0.14), "tint": Color(1.0, 0.9, 1.1), "wall": Color(0.12, 0.08, 0.20)},
	{"cols": 6, "rw": 370, "rh": 330, "kinds": ["storage", "office", "bath"], "extra": 0.05, "open": 0.0, "ground": Color(0.08, 0.09, 0.08), "tint": Color(0.65, 0.75, 0.65), "wall": Color(0.30, 0.34, 0.30)},
	{"cols": 6, "rw": 440, "rh": 370, "kinds": ["hall", "storage", "office"], "extra": 0.3, "open": 0.3, "ground": Color(0.20, 0.07, 0.07), "tint": Color(1.2, 0.75, 0.75), "wall": Color(0.08, 0.02, 0.02)},
	{"cols": 3, "rw": 420, "rh": 360, "kinds": ["hall"], "extra": 0.0, "open": 0.0, "ground": Color(0.07, 0.03, 0.05), "tint": Color(1.0, 1.0, 1.0), "wall": Color(0.20, 0.03, 0.06)},
	# Друга частина, після Глави: 16-20
	{"cols": 6, "rw": 420, "rh": 350, "kinds": ["storage", "garage"], "extra": 0.25, "open": 0.45, "ground": Color(0.16, 0.19, 0.24), "tint": Color(0.8, 0.95, 1.25), "wall": Color(0.10, 0.20, 0.34)},
	{"cols": 7, "rw": 370, "rh": 330, "kinds": ["office", "storage", "bath"], "extra": 0.15, "open": 0.2, "ground": Color(0.24, 0.20, 0.18), "tint": Color(1.2, 1.0, 0.8), "wall": Color(0.40, 0.18, 0.10)},
	{"cols": 6, "rw": 430, "rh": 370, "kinds": ["garage", "hall", "storage"], "extra": 0.35, "open": 0.5, "ground": Color(0.13, 0.13, 0.15), "tint": Color(1.1, 0.8, 0.6), "wall": Color(0.28, 0.28, 0.32)},
	{"cols": 6, "rw": 440, "rh": 380, "kinds": ["living", "casino", "bedroom", "kitchen"], "extra": 0.3, "open": 0.2, "ground": Color(0.12, 0.24, 0.16), "tint": Color(1.15, 1.05, 0.9), "wall": Color(0.60, 0.48, 0.20)},
	{"cols": 7, "rw": 390, "rh": 360, "kinds": ["office", "hall", "club"], "extra": 0.3, "open": 0.3, "ground": Color(0.06, 0.05, 0.09), "tint": Color(1.3, 0.7, 0.7), "wall": Color(0.45, 0.04, 0.08)}
]

static func info(level: int) -> Dictionary:
	return LIST[clampi(level, 1, LIST.size()) - 1]
