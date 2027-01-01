extends Node
# Питає GitHub, чи є нова версія, і качає її. Увімкне її boot.gd під час наступного запуску

const Loc = preload("res://Scripts/loc.gd")
const Version = preload("res://Scripts/version.gd")
const URL = "https://github.com/sankapilip-code/Syndicate-Shadow-of-Ukraine/releases/latest/download/"

var button: Button = null
var meta = {}
var state = "" # new, busy, ready, full, fail

func base_url() -> String:
	for a in OS.get_cmdline_user_args(): # для перевірки: підпис все одно звіряється
		if a.begins_with("--update-url="): return a.trim_prefix("--update-url=")
	return URL

func boot():
	return get_node("/root/Boot")

func _ready():
	button.visible = false
	button.pressed.connect(pressed)
	request("update.json", "", func(ok, body):
		if not ok: return # немає інтернету чи випусків: граємо, що є
		var found = boot().parse_meta(body.get_string_from_utf8())
		if found.is_empty() or not boot().signed(found) or not boot().newer(found["version"], Version.V): return
		meta = found
		show_state("full" if boot().newer(meta["min_base"], boot().base_version()) else "new"))

func request(file: String, save_to: String, done: Callable):
	var http = HTTPRequest.new()
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	http.timeout = 60.0
	http.download_file = save_to
	add_child(http)
	http.request_completed.connect(func(result, code, _headers, body):
		http.queue_free()
		done.call(result == HTTPRequest.RESULT_SUCCESS and code == 200, body))
	if http.request(base_url() + file) != OK:
		http.queue_free()
		done.call(false, PackedByteArray())

func pressed():
	match state:
		"new", "fail": download()
		"ready":
			if OS.has_feature("mobile"): return
			OS.set_restart_on_exit(true, OS.get_cmdline_args())
			get_tree().quit()
		"full": OS.shell_open(URL.trim_suffix("download/"))

func download():
	show_state("busy")
	var b = boot()
	DirAccess.make_dir_recursive_absolute(b.DIR)
	var part = b.PCK + ".part"
	request("game.pck", part, func(ok, _body):
		if ok and b.genuine(part, meta):
			# Спершу опис геть: недописане оновлення не має вважатися готовим
			b.drop()
			if DirAccess.rename_absolute(part, b.PCK) == OK:
				var f = FileAccess.open(b.META, FileAccess.WRITE)
				if f:
					f.store_string(JSON.stringify(meta))
					f.close()
					return show_state("ready")
		if FileAccess.file_exists(part): DirAccess.remove_absolute(part)
		show_state("fail"))

func show_state(s: String):
	state = s
	button.visible = true
	button.disabled = s == "busy"
	var key = "upd_reopen" if s == "ready" and OS.has_feature("mobile") else "upd_" + s
	button.text = Loc.t(key) % meta["version"] if s == "new" else Loc.t(key)
	Loc.fit(button, 210, 16)
