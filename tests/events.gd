extends SceneTree
## Tests of the random events frequency (off / rare / normal), without the interface.
## Usage: godot --headless --path . -s tests/events.gd

var failures := 0
var prompts := 0
var news := 0
var max_prompts_in_month := 0


func _check(cond: bool, what: String) -> void:
	if cond:
		print("ok: ", what)
	else:
		failures += 1
		print("FAIL: ", what)


func _on_prompt(_p: Dictionary) -> void:
	prompts += 1


func _on_news(_t: String, _k: String, _c: Country) -> void:
	news += 1


## World with the counters hooked up; freq is the event frequency.
func _world(freq: String) -> GameWorld:
	var w := GameWorld.new()
	w.setup(7)
	w.set_player(w.by_iso["BRA"], "normal")
	w.defer_events = false
	w.event_freq = freq
	prompts = 0
	news = 0
	max_prompts_in_month = 0
	w.prompt_requested.connect(_on_prompt)
	w.news_posted.connect(_on_news)
	return w


func _run(w: GameWorld, months: int) -> void:
	for i in months:
		var before := prompts
		WorldEvents.step_month(w)
		max_prompts_in_month = maxi(max_prompts_in_month, prompts - before)


func _root(w: GameWorld, iso: String, i := 0) -> int:
	return int(w.subdivisions.roots_of(iso)[i])


func _init() -> void:
	# off: no prompt, and the rng is left alone by the events (only OPEC+/Hormuz news may appear).
	var w := _world("off")
	_run(w, 120)
	var off_news := news
	_check(prompts == 0, "off: no prompts")
	var w_n := _world("normal")
	_run(w_n, 120)
	_check(off_news < news, "off: fewer news than normal (%d < %d)" % [off_news, news])

	# normal: about one dilemma per year (1200 months, expected ~100).
	w = _world("normal")
	_run(w, 1200)
	_check(prompts >= 60 and prompts <= 140, "normal: dilemmas near 1 per 12 months (%d)" % prompts)
	_check(max_prompts_in_month <= 2, "normal: at most one dilemma per month (pandemic aside) (%d)" % max_prompts_in_month)

	w = _world("rare")
	_run(w, 1200)
	_check(prompts >= 30 and prompts <= 80, "rare: about half of normal (%d)" % prompts)

	# governor: global shocks and news, no dilemma.
	w = _world("normal")
	var made := w.set_governor(_root(w, "BRA"), "normal")
	_check(made.ok, "governor set")
	w.event_freq = "normal"
	_run(w, 1200)
	_check(prompts == 0 and news > 0, "governor: no prompts, news yes (%d prompts, %d news)" % [prompts, news])

	# opposition: no dilemma.
	w = _world("normal")
	w.in_office = false
	_run(w, 1200)
	_check(prompts == 0, "opposition: no prompts (%d)" % prompts)

	# save
	w = _world("rare")
	var d := w.to_dict()
	var w2 := GameWorld.new()
	w2.setup(7)
	w2.load_dict(d)
	_check(w2.event_freq == "rare", "save round trip keeps the frequency")
	var old := d.duplicate()
	old.erase("event_freq")
	w2.load_dict(old)
	_check(w2.event_freq == "off", "old save loads off")
	var bad := d.duplicate()
	bad["event_freq"] = "xyz"
	w2.load_dict(bad)
	_check(w2.event_freq == "off", "unknown value loads off")

	print("RESULT: ", failures, " failures")
	quit(1 if failures > 0 else 0)
