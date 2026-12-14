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


var _last_prompt := {}


func _on_prompt(p: Dictionary) -> void:
	prompts += 1
	_last_prompt = p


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


## The player's numbers stay finite and in range after an event and a month of simulation.
func _sane(w: GameWorld, what: String) -> void:
	var p := w.player
	var ok := is_finite(p.approval) and is_finite(p.stability) and is_finite(p.y_usd()) and is_finite(p.debt_loc)
	ok = ok and p.approval >= 0.0 and p.approval <= 1.0 and p.stability >= 0.0 and p.stability <= 1.0
	_check(ok, "%s: numbers finite and in range" % what)


func _shocks() -> Dictionary:
	return {
		"drought": WorldEvents._drought, "pandemic": WorldEvents._pandemic, "supply shock": WorldEvents._supply_shock,
		"tech wave": WorldEvents._tech_wave, "regional disaster": WorldEvents._regional_disaster, "mass protests": WorldEvents._mass_protests,
	}


func _dilemmas() -> Dictionary:
	return {
		"pandemic": func(w: GameWorld, _pl: Country): WorldEvents._pandemic(w),
		"strike": WorldEvents._dilemma_strike, "corruption": WorldEvents._dilemma_corruption, "disaster": WorldEvents._dilemma_disaster,
		"bank": WorldEvents._dilemma_bank, "fuel": WorldEvents._dilemma_fuel, "food": WorldEvents._dilemma_food,
		"migrants": WorldEvents._dilemma_migrants, "industry": WorldEvents._dilemma_industry,
	}


func _dormant_code() -> void:
	var shocks := _shocks()
	for name: String in shocks:
		var w := _world("off")
		(shocks[name] as Callable).call(w)
		w._on_month()
		_sane(w, "shock " + name)
	var dilemmas := _dilemmas()
	for name: String in dilemmas:
		var w := _world("off")
		(dilemmas[name] as Callable).call(w, w.player)
		_check(prompts == 1, "dilemma %s asks the player once (%d)" % [name, prompts])
		var opts: Array = _last_prompt.get("options", [])
		_check(opts.size() >= 2, "dilemma %s has at least two options" % name)
		for opt: Dictionary in opts:
			(opt.fn as Callable).call()
			w._on_month()
			_sane(w, "dilemma %s, option '%s'" % [name, opt.label])
	# The pandemic leaves the governed player to the prompt: no automatic shock.
	var w := _world("off")
	var before := w.player.demand_shock
	WorldEvents._pandemic(w)
	_check(is_equal_approx(w.player.demand_shock, before) and prompts == 1, "pandemic: player gets the prompt, not the automatic shock")
	# No country left to hit: the picker says so and the local shocks do nothing.
	w = _world("off")
	for c: Country in w.countries:
		if c != w.player:
			c.alive = false
	_check(WorldEvents._pick_country(w) == null, "pick_country returns null when no other country is alive")
	WorldEvents._regional_disaster(w)
	WorldEvents._mass_protests(w)
	_check(true, "local shocks survive a world with no other country")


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

	_dormant_code()

	print("RESULT: ", failures, " failures")
	quit(1 if failures > 0 else 0)
