extends Node
# Вмикає скачане оновлення ще до того, як завантажиться решта гри.
# Стоїть першим серед autoload і нічого не preload-ить: цей файл оновленням не замінити.

const DIR = "user://update"
const PCK = DIR + "/game.pck"
const META = DIR + "/game.json"
const TRYING = DIR + "/trying" # лишився з минулого разу: оновлення не дійшло до меню
const KEY = """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAsmfl3Vk9gnCpan5US9Pj
37+b7xBOV6tdv2Q9wOrtvbSVgb5XVsz/3DCY7XEaiuclUwddIyNXQOnLEiwHP8TJ
2wYWZIayffXFoHTGPnpImtjaY8hU411LrWrJbWbpTDk2MCB7N6G5Ut1xND7euZZt
kJX2RSL0t4YuZxSq3q+GyzqZgXxnwvu8r5xgfjFIT7Cq4cBKTQTi8QLigzvf20Tq
WmCgvohF59/6WSGZqnQ0bWEK+7nR6gPrjkaUVvig3nRUTTH2KFYiVzKMw9f3/OVu
qbmUJuUyOJ5XGGt6jJylqGr5ljczId/x7cPeyVLqh/U0UfM3qhlxwQHo7XdzE41O
pwIDAQAB
-----END PUBLIC KEY-----
"""

var loaded = "" # версія увімкненого оновлення

func _init():
	if not OS.has_feature("template") or OS.has_feature("web"): return
	if not FileAccess.file_exists(META): return
	var meta = read_meta(META)
	if FileAccess.file_exists(TRYING) or meta.is_empty() or not newer(meta["version"], base_version()) or not genuine(PCK, meta):
		drop()
		return
	var mark = FileAccess.open(TRYING, FileAccess.WRITE)
	if mark: mark.close()
	if ProjectSettings.load_resource_pack(PCK): loaded = meta["version"]

# Меню відкрилося: оновлення працює
func started():
	if FileAccess.file_exists(TRYING): DirAccess.remove_absolute(TRYING)

func drop():
	for f in [PCK, META, TRYING]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(f)

# Версія самої зібраної гри, а не оновлення
func base_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))

static func read_meta(path: String) -> Dictionary:
	return parse_meta(FileAccess.get_file_as_string(path))

static func parse_meta(text: String) -> Dictionary:
	var json = JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY: return {}
	for k in ["version", "min_base", "sha256", "sig"]:
		if typeof(json.data.get(k)) != TYPE_STRING: return {}
	return json.data

static func newer(a: String, b: String) -> bool:
	var x = a.split(".")
	var y = b.split(".")
	for i in range(3):
		var p = int(x[i]) if i < x.size() else 0
		var q = int(y[i]) if i < y.size() else 0
		if p != q: return p > q
	return false

# Опис підписаний ключем автора, а файл збігається з описом: чужий пакет не запуститься
static func signed(meta: Dictionary) -> bool:
	var key = CryptoKey.new()
	if key.load_from_string(KEY, true) != OK: return false
	var hash = HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(("%s|%s|%s" % [meta["version"], meta["min_base"], meta["sha256"]]).to_utf8_buffer())
	return Crypto.new().verify(HashingContext.HASH_SHA256, hash.finish(), Marshalls.base64_to_raw(meta["sig"]), key)

static func genuine(path: String, meta: Dictionary) -> bool:
	return signed(meta) and FileAccess.file_exists(path) and FileAccess.get_sha256(path) == meta["sha256"]
