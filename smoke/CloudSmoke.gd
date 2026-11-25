# CloudSmoke.gd - CheddaBoards Godot SDK cloud saves smoke test (2.6.0)
#
# Runs the cloud saves API against the LIVE API as a linked player and
# asserts on what comes back. Exits 0 on pass, 1 on fail. Headless.
#
# Run:  smoke/run-cloud.sh
# Config: env vars, or the .env next to this file.
#
#   CB_GAME_ID    a game with cloud saves ON and public slots allowed
#   CB_SESSION    session token of a Google/Apple-linked account
#   CB_NICKNAME   that account's nickname (for the public-slot steps;
#                 leave unset to skip them)
#   CB_TIMEOUT    per-step timeout in seconds (default 15; the game's write
#                 gap is added on top where a step has to wait for it)
#
# Only the game's LAST slot is written, and it is deleted at the end. A
# short write gap on the test game (5s) keeps the run to about a minute.

extends Node

var _game_id := ""
var _session := ""
var _nickname := ""
var _timeout := 15.0
var _gap := 0.0

var _failures: Array[String] = []
var _passes := 0

func _fire(action: Callable, ok_signal: Signal, err_signals: Array, timeout: float = -1.0) -> Dictionary:
	if timeout < 0:
		timeout = _timeout
	var result := {"done": false, "ok": false, "args": [], "err": ""}
	var ok_cb := func(a = null, b = null, c = null, d = null, e = null):
		if result.done: return
		result.done = true
		result.ok = true
		result.args = [a, b, c, d, e]
	var err_cb := func(a = null, b = null, c = null, d = null, e = null):
		if result.done: return
		result.done = true
		result.err = str(b) if b != null else str(a)
	ok_signal.connect(ok_cb, CONNECT_ONE_SHOT)
	for s in err_signals:
		(s as Signal).connect(err_cb, CONNECT_ONE_SHOT)
	if action.is_valid():
		action.call()
	var t := 0.0
	while not result.done and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
	if not result.done:
		result.err = "timeout after %.0fs" % timeout
	if ok_signal.is_connected(ok_cb): ok_signal.disconnect(ok_cb)
	for s in err_signals:
		if (s as Signal).is_connected(err_cb): (s as Signal).disconnect(err_cb)
	return result

func _check(name: String, cond: bool, detail: String = "") -> bool:
	if cond:
		_passes += 1
		print("  PASS  %s" % name)
	else:
		_failures.append("%s%s" % [name, (" :: " + detail) if detail != "" else ""])
		print("  FAIL  %s  %s" % [name, detail])
	return cond

func _section(title: String) -> void:
	print("\n== %s ==" % title)

func _cfg(key: String, default: String = "") -> String:
	var v = OS.get_environment(key)
	if v != "":
		return v
	if FileAccess.file_exists("res://.env"):
		var f = FileAccess.open("res://.env", FileAccess.READ)
		while not f.eof_reached():
			var line = f.get_line().strip_edges()
			if line.is_empty() or line.begins_with("#"):
				continue
			var eq = line.find("=")
			if eq > 0 and line.substr(0, eq).strip_edges() == key:
				return line.substr(eq + 1).strip_edges().trim_prefix("\"").trim_suffix("\"")
	return default

func _settle(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()

func _ready() -> void:
	_game_id = _cfg("CB_GAME_ID")
	_session = _cfg("CB_SESSION")
	_nickname = _cfg("CB_NICKNAME")
	_timeout = float(_cfg("CB_TIMEOUT", str(_timeout)))
	if _game_id == "" or _session == "":
		push_error("CB_GAME_ID and CB_SESSION must be set")
		get_tree().quit(2)
		return
	print("CheddaBoards cloud saves smoke  v%s  game=%s" % [CheddaBoards.VERSION, _game_id])
	CheddaBoards.debug_logging = true
	await _run()
	# Leave nothing behind: no saved session, no remembered versions.
	CheddaBoards.logout()
	print("\n%d passed, %d failed" % [_passes, _failures.size()])
	for f in _failures:
		print("  - " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)

## Save and wait for it to land (or fail / conflict).
func _save(slot: int, data: Variant, summary: String = "", public: bool = false) -> Dictionary:
	return await _fire(func(): CheddaBoards.save_cloud(slot, data, summary, public),
		CheddaBoards.cloud_saved, [CheddaBoards.cloud_save_failed, CheddaBoards.cloud_conflict], _timeout + _gap)

func _load(slot: int) -> Dictionary:
	return await _fire(func(): CheddaBoards.load_cloud(slot), CheddaBoards.cloud_loaded, [CheddaBoards.cloud_load_failed])

## Make this device look like one that hasn't seen the cloud copy.
func _pretend_stale(slot: int) -> void:
	CheddaBoards._cloud_load_known()
	CheddaBoards._cloud_known.erase(slot)

func _run() -> void:
	var r: Dictionary

	_section("guests are refused locally")
	CheddaBoards.logout()
	CheddaBoards.set_game_id(_game_id)
	_check("cloud_saves_available false for a guest", not CheddaBoards.cloud_saves_available())
	r = await _fire(func(): CheddaBoards.save_cloud(0, {"a": 1}), CheddaBoards.cloud_saved, [CheddaBoards.cloud_save_failed], 3.0)
	_check("save_cloud fails fast for a guest", not r.ok and "linked account" in r.err, r.err)
	r = await _fire(func(): CheddaBoards.load_cloud(0), CheddaBoards.cloud_loaded, [CheddaBoards.cloud_load_failed], 3.0)
	_check("load_cloud fails fast for a guest", not r.ok and "linked account" in r.err, r.err)

	_section("linked session")
	CheddaBoards.set_session_token(_session)
	_check("cloud_saves_available true with a session", CheddaBoards.cloud_saves_available())
	r = await _fire(func(): CheddaBoards.save_cloud(99, {"a": 1}), CheddaBoards.cloud_saved, [CheddaBoards.cloud_save_failed], 3.0)
	_check("bad slot refused locally", not r.ok and "Invalid slot" in r.err, r.err)
	r = await _fire(func(): CheddaBoards.save_cloud(0, 42), CheddaBoards.cloud_saved, [CheddaBoards.cloud_save_failed], 3.0)
	_check("unsupported data type refused locally", not r.ok and "Dictionary" in r.err, r.err)

	_section("a game without cloud saves")
	CheddaBoards.game_id = "no-such-game-xyz"
	r = await _fire(func(): CheddaBoards.list_cloud_saves(), CheddaBoards.cloud_saves_listed, [CheddaBoards.cloud_load_failed])
	_check("list fails with 'not enabled'", not r.ok and "not enabled" in r.err, r.err)
	_check("that 403 did NOT sign the player out", CheddaBoards.cloud_saves_available())
	CheddaBoards.game_id = _game_id

	_section("list and limits")
	r = await _fire(func(): CheddaBoards.list_cloud_saves(), CheddaBoards.cloud_saves_listed, [CheddaBoards.cloud_load_failed])
	if not _check("cloud_saves_listed", r.ok, r.err):
		return
	var limits: Dictionary = r.args[1]
	_check("limits carry maxSlots / maxBytes / minWriteGapSecs", limits.has("maxSlots") and limits.has("maxBytes") and limits.has("minWriteGapSecs"), str(limits))
	_check("get_cloud_limits matches", CheddaBoards.get_cloud_limits().get("maxSlots") == limits.get("maxSlots"))
	var slot := int(limits.get("maxSlots", 1)) - 1
	_gap = float(limits.get("minWriteGapSecs", 0))
	var can_public: bool = bool(limits.get("publicAllowed", false)) and _nickname != ""
	print("  (slot %d, write gap %ds, max %d bytes, public steps %s)" % [slot, int(_gap), int(limits.get("maxBytes", 0)), "on" if can_public else "skipped"])

	r = await _fire(func(): CheddaBoards.delete_cloud_save(slot), CheddaBoards.cloud_save_deleted, [CheddaBoards.cloud_save_failed])
	_check("delete_cloud_save (start clean)", r.ok, r.err)
	r = await _load(slot)
	_check("empty slot loads as null", r.ok and r.args[1] == null and (r.args[2] as Dictionary).is_empty(), r.err if not r.ok else str(r.args))

	_section("save and load")
	var first := {"day": 20, "gold": 1234, "farm": {"name": "Brockham", "cows": ["Daisy", "Mabel"]}, "note": "naïve café ☕"}
	r = await _save(slot, first, "Day 20 · Level 8")
	if not _check("cloud_saved", r.ok, r.err):
		return
	var meta: Dictionary = r.args[1]
	var v1 := int(meta.get("version", 0))
	_check("meta has version, summary, bytes", v1 > 0 and meta.get("summary") == "Day 20 · Level 8" and int(meta.get("bytes", 0)) > 0, str(meta))
	_check("get_cloud_save_meta remembers it", int(CheddaBoards.get_cloud_save_meta(slot).get("version", 0)) == v1)
	r = await _load(slot)
	_check("cloud_loaded", r.ok, r.err)
	if r.ok:
		var d: Variant = r.args[1]
		_check("Dictionary comes back as a Dictionary", d is Dictionary, type_string(typeof(d)))
		if d is Dictionary:
			_check("values survive the round trip", int(d.get("day", 0)) == 20 and d.get("note") == "naïve café ☕" and (d.get("farm", {}) as Dictionary).get("cows") == ["Daisy", "Mabel"], str(d))

	_section("write lane: gap and newest-only")
	var saved_count := [0]
	var failed: Array = []
	var counter := func(_s, _m): saved_count[0] += 1
	var fail_cb := func(_s, reason): failed.append(reason)
	CheddaBoards.cloud_saved.connect(counter)
	CheddaBoards.cloud_save_failed.connect(fail_cb)
	CheddaBoards.save_cloud(slot, {"n": 1}, "one")
	CheddaBoards.save_cloud(slot, {"n": 2}, "two")
	CheddaBoards.save_cloud(slot, {"n": 3}, "three")
	await _settle(_gap * 2.0 + 8.0)
	CheddaBoards.cloud_saved.disconnect(counter)
	_check("three rapid saves became at most two writes", saved_count[0] >= 1 and saved_count[0] <= 2, "writes: %d" % saved_count[0])
	r = await _load(slot)
	_check("the newest data is what landed", r.ok and r.args[1] is Dictionary and int((r.args[1] as Dictionary).get("n", 0)) == 3, r.err if not r.ok else str(r.args[1]))
	_check("no failure from saving inside the gap", failed.is_empty(), str(failed))
	# A game that never calls list_cloud_saves() doesn't know the gap. The
	# server then answers 429 and the SDK must wait and resend by itself.
	r = await _save(slot, {"n": 4}, "four")
	_check("save before the 429 step", r.ok, r.err)
	failed.clear()
	saved_count[0] = 0
	CheddaBoards._cloud_limits = {}
	CheddaBoards._cloud_next_write_ms = 0
	CheddaBoards.cloud_saved.connect(counter)
	CheddaBoards.save_cloud(slot, {"n": 5}, "five")
	await _settle(_gap * 2.0 + 8.0)
	CheddaBoards.cloud_saved.disconnect(counter)
	CheddaBoards.cloud_save_failed.disconnect(fail_cb)
	if _gap > 0:
		_check("a 429 is retried by the SDK, not surfaced", saved_count[0] == 1 and failed.is_empty(), "writes: %d, failures: %s" % [saved_count[0], str(failed)])
	r = await _fire(func(): CheddaBoards.list_cloud_saves(), CheddaBoards.cloud_saves_listed, [CheddaBoards.cloud_load_failed])
	_check("limits reloaded", r.ok, r.err)

	_section("compression and strings")
	var big := {"log": "the quick brown cow jumps over the lazy wheel of cheddar. ".repeat(300)}
	var raw_size := JSON.stringify(big).to_utf8_buffer().size()
	r = await _save(slot, big, "big")
	_check("large save lands", r.ok, r.err)
	if r.ok:
		var b := int((r.args[1] as Dictionary).get("bytes", 0))
		_check("it was gzipped on the wire", b > 0 and b < raw_size / 4, "%d of %d bytes" % [b, raw_size])
	r = await _load(slot)
	_check("large save round-trips", r.ok and r.args[1] is Dictionary and (r.args[1] as Dictionary).get("log") == big["log"], r.err)
	r = await _save(slot, "plain text save, not JSON", "text")
	_check("String save lands", r.ok, r.err)
	r = await _load(slot)
	_check("String comes back as a String", r.ok and r.args[1] is String and r.args[1] == "plain text save, not JSON", r.err if not r.ok else str(r.args[1]))

	_section("conflict: keep local")
	r = await _save(slot, {"device": "A", "day": 30}, "Cloud: day 30")
	_check("baseline save", r.ok, r.err)
	_pretend_stale(slot)
	r = await _fire(func(): CheddaBoards.save_cloud(slot, {"device": "B", "day": 5}, "This device: day 5"),
		CheddaBoards.cloud_conflict, [CheddaBoards.cloud_save_failed, CheddaBoards.cloud_saved], _timeout + _gap)
	_check("stale device gets cloud_conflict", r.ok, r.err)
	if r.ok:
		_check("conflict carries both summaries", (r.args[1] as Dictionary).get("summary") == "This device: day 5" and (r.args[2] as Dictionary).get("summary") == "Cloud: day 30", str(r.args))
	_check("has_cloud_conflict", CheddaBoards.has_cloud_conflict(slot))
	CheddaBoards.save_cloud(slot, {"device": "B", "day": 6}, "This device: day 6")
	await _settle(1.0)
	_check("saving again while conflicted is held, not sent", CheddaBoards.has_cloud_conflict(slot))
	r = await _fire(func(): CheddaBoards.resolve_cloud_conflict(slot, true), CheddaBoards.cloud_saved, [CheddaBoards.cloud_save_failed, CheddaBoards.cloud_conflict], _timeout + _gap)
	_check("keep local overwrites the cloud", r.ok, r.err)
	r = await _load(slot)
	_check("cloud now holds this device's newest save", r.ok and r.args[1] is Dictionary and int((r.args[1] as Dictionary).get("day", 0)) == 6, r.err if not r.ok else str(r.args[1]))

	_section("conflict: keep cloud")
	_pretend_stale(slot)
	r = await _fire(func(): CheddaBoards.list_cloud_saves(), CheddaBoards.cloud_saves_listed, [CheddaBoards.cloud_load_failed])
	_check("is_cloud_newer true on a device that hasn't seen it", r.ok and CheddaBoards.is_cloud_newer(slot), r.err)
	r = await _fire(func(): CheddaBoards.save_cloud(slot, {"device": "C", "day": 1}, "This device: day 1"),
		CheddaBoards.cloud_conflict, [CheddaBoards.cloud_save_failed, CheddaBoards.cloud_saved], _timeout + _gap)
	_check("second conflict", r.ok, r.err)
	r = await _fire(func(): CheddaBoards.resolve_cloud_conflict(slot, false), CheddaBoards.cloud_loaded, [CheddaBoards.cloud_load_failed])
	_check("keep cloud loads the cloud copy", r.ok and r.args[1] is Dictionary and int((r.args[1] as Dictionary).get("day", 0)) == 6, r.err if not r.ok else str(r.args[1]))
	_check("conflict cleared", not CheddaBoards.has_cloud_conflict(slot))
	r = await _fire(func(): CheddaBoards.list_cloud_saves(), CheddaBoards.cloud_saves_listed, [CheddaBoards.cloud_load_failed])
	_check("is_cloud_newer false once loaded", r.ok and not CheddaBoards.is_cloud_newer(slot), r.err)

	if can_public:
		_section("public slot")
		r = await _save(slot, {"farm": "open to visitors"}, "Public farm", true)
		_check("public save lands", r.ok and bool((r.args[1] as Dictionary).get("public", false)), r.err if not r.ok else str(r.args[1]))
		r = await _fire(func(): CheddaBoards.load_public_save(_nickname, slot), CheddaBoards.public_save_loaded, [CheddaBoards.cloud_load_failed])
		_check("public_save_loaded by nickname", r.ok and r.args[2] is Dictionary and (r.args[2] as Dictionary).get("farm") == "open to visitors", r.err if not r.ok else str(r.args))
		r = await _save(slot, {"farm": "closed"}, "Private farm", false)
		_check("made private again", r.ok, r.err)
		# The public read is edge-cached for up to a minute on the live API.
		r = await _fire(func(): CheddaBoards.load_public_save("Nobody_Here_123", slot), CheddaBoards.public_save_loaded, [CheddaBoards.cloud_load_failed])
		_check("unknown nickname fails cleanly", not r.ok and r.err != "", r.err)

	_section("cleanup")
	r = await _fire(func(): CheddaBoards.delete_cloud_save(slot), CheddaBoards.cloud_save_deleted, [CheddaBoards.cloud_save_failed])
	_check("slot deleted", r.ok, r.err)
	_check("version forgotten after delete", CheddaBoards.get_cloud_save_meta(slot).is_empty())
