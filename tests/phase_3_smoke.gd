extends SceneTree

const Screen := preload("res://game/screens/legion_screen.tscn")
const Profile := preload("res://game/progression/profile.gd")
const Run := preload("res://game/progression/run.gd")
const CONFIG := Profile.CONFIG
const MISS := ["Knight", "Mage", "Tank", "Archer", "Healer", "Assassin", "Tank", "Knight", "Mage"]
const TWO_LINES := ["Knight", "Knight", "Knight", "Mage", "Mage", "Mage", "Healer", "Tank", "Assassin"]
const ONE_LINE := ["Knight", "Knight", "Knight", "Mage", "Tank", "Healer", "Archer", "Healer", "Mage"]

var checks := 0
var failures := 0
var capture_dir := ""
var screen: Control

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--write-profile="):
			_restart_check(arg.trim_prefix("--write-profile="), true)
			return
		elif arg.begins_with("--read-profile="):
			_restart_check(arg.trim_prefix("--read-profile="), false)
			return
	_check_odds()
	_check_army()
	_check_campaign()
	_check_save()
	await _check_ui()
	_report()

func _check_odds() -> void:
	var profile := Profile.new("")
	profile.crystals = 1000
	_check(not profile.buy("unknown"), "Unknown upgrade refused")
	_check(not profile.buy("sr"), "Missing prerequisite and stage refused")
	for id in Profile.ODDS_ORDER:
		if id != "start":
			var node: Dictionary = CONFIG.upgrades[id]
			if node.stage > profile.stage:
				_check(not profile.buy(id), "%s campaign gate enforced" % id)
				profile.stage = int(node.stage)
			_check(profile.buy(id) and not profile.buy(id), "%s purchases once" % id)
		var weights := profile.odds()
		var counts := [0, 0, 0, 0, 0]
		for roll in range(1, 10001):
			var rarity := Run.rarity_for_roll(weights, roll)
			var index: int = CONFIG.rarities.find(rarity)
			if index >= 0:
				counts[index] += 1
		_check(counts == CONFIG.odds[id].map(func(weight): return int(weight)), "All 10,000 outcomes match configured distribution for " + id)
		for index in range(2, counts.size()):
			_check(profile.rarity_unlocked(index) or counts[index] == 0, "Locked rarity never rolls")
	_check(not Profile.new("").buy("rare"), "Insufficient crystals refused")
	var pools := Run.new(Profile.new(""))
	for hero_class: String in Run.CATALOG.classes:
		for rarity: String in CONFIG.rarities:
			var key := "%s:%s" % [hero_class, rarity]
			_check(pools.pools.has(key) and pools.pools[key].any(func(id): return pools.profile.faction_unlocked(Run.CATALOG.heroes[id].faction)),
				"Every class and rarity has a recruitable starter-faction hero")

func _check_army() -> void:
	var profile := Profile.new("")
	var run := Run.new(profile)
	var result := run.spin(MISS)
	_check(result.lines.is_empty() and result.deployed.is_empty() and run.gold == 1900, "No-match spin charges gold without recruiting")
	_check(run.spin(["Unknown"]).is_empty() and run.gold == 1900, "Invalid grid does not charge")
	result = run.spin(TWO_LINES, 2)
	_check(result.lines.size() == 2 and result.deployed == [2, 0], "Two lines recruit and respect open slot preference")
	_check(run.hero_at(2)["class"] == "Knight" and run.hero_at(0)["class"] == "Mage", "Each recruit has the matched class")
	var all_knights := []
	all_knights.resize(9)
	all_knights.fill("Knight")
	result = run.spin(all_knights)
	_check(result.lines.size() == 8 and result.deployed.size() == 1 and result.overflow == 7, "Eight overlapping wins respect army capacity")
	_check(not run.can_spin() and run.spin(ONE_LINE).is_empty(), "Full army stops spinning")
	for slot in run.army.size():
		_check(run.hero_at(slot).rarity in ["N", "R"], "Actual recruitment uses unlocked rarities")
	profile.crystals = 200
	_check(profile.buy("capacity") and profile.buy("capacity"), "Army capacity is researchable")
	run.sync_capacity()
	_check(run.army.size() == 5 and run.can_spin(), "Capacity expansion preserves deployment")
	var knight := int(run.army[2].id)
	run.army[1] = {"id": knight, "rank": 1, "essence": 0}
	run.army[3] = {"id": knight, "rank": 1, "essence": 0}
	run.army[4] = {"id": knight, "rank": 2, "essence": 1}
	var power := int(run.hero_at(2).attack)
	_check(not run.can_combine(0, 2, true) and not run.can_combine(2, 2, false), "Different class and self targets refused")
	_check(run.combine(1, 2, false) and run.hero_at(2).rank == 2 and run.hero_at(2).attack > power and run.army[1].is_empty(), "Identical heroes merge into stronger ranks")
	_check(run.combine(4, 2, true) and run.hero_at(2).essence == 3 and run.army[4].is_empty(), "Absorption transfers rank and essence")
	_check(run.promote(2) and run.hero_at(2).rank == 3 and run.hero_at(2).essence == 0 and not run.promote(2), "Promotion consumes essence")
	_check(not run.promote(-1) and run.hero_at(99).is_empty(), "Invalid slot indices are safe")
	_check(profile.buy("attack") and profile.buy("health") and profile.buy("defense") and profile.buy("critical") and profile.buy("speed"), "Army stat branch purchases")
	_check(run.hero_at(2).critical == 3, "Permanent critical chance reaches hero stats")
	run.gold = run.spin_cost() - 1
	_check(not run.can_spin(), "Unaffordable spin blocked with room in army")

func _check_campaign() -> void:
	var profile := Profile.new("")
	var run := Run.new(profile)
	_check(not run.start(2) and not run.start(1, "Unknown"), "Locked stage and invalid difficulty refused")
	_check(run.start(1, "Easy") and run.lives == 3, "Easy lives configured")
	var easy := run.required_power()
	_check(run.start(1, "Hard") and run.lives == 1 and run.required_power() > easy, "Hard increases power requirement")
	var result := run.resolve_encounter(false)
	_check(result.begins_with("Defeat") and not run.active and profile.crystals == 2 and run.lives == 0, "Defeat awards permanent crystals")
	profile.crystals = 200
	_check(profile.buy("gold") and profile.buy("discount") and profile.buy("reward") and profile.buy("crystals"), "Economy branch purchases")
	_check(run.start(1) and run.gold == 2250 and run.spin_cost() == 90 and run.wave == 1 and run.grid.is_empty(), "Run resets with permanent economy bonuses")
	run.spin(ONE_LINE)
	var before := profile.crystals
	var gold_before := run.gold
	run.resolve_encounter(true)
	_check(run.wave == 2 and profile.crystals > before and run.gold > gold_before, "Wave rewards include permanent and temporary currency")
	run.resolve_encounter(true)
	run.resolve_encounter(true)
	_check(not run.active and profile.stage == 2 and profile.faction_unlocked("Briar Court") and not profile.faction_unlocked("Veil Order"), "Boss unlocks the next stage and faction only")
	_check(profile.milestones == ["stage_1"], "Boss records a one-time milestone")
	before = profile.crystals
	_check(run.start(2) and run.army.count({}) == 3 and run.wave == 1 and run.gold == 2250 and profile.crystals == before,
		"New run clears its state and retains permanent progression")
	_check(profile.buy("lives") and profile.buy("items") and run.item_capacity() == 3 and run.start(2) and run.lives == 3, "Life and reserved item capacity research apply")
	run.finish_run("Retreat")
	_check(not run.active and profile.crystals < before, "Retreat ends the run after saving its reward")

func _check_save() -> void:
	var directory := "user://phase3-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(directory)
	var path := directory + "/profile.json"
	var profile := Profile.new(path)
	_check(profile.grant(20, 2, "stage_1") and profile.buy("rare"), "Rewards and purchases saved")
	var loaded := Profile.new(path)
	_check(loaded.crystals == 20 and loaded.stage == 2 and loaded.level("rare") == 1 and loaded.milestones.has("stage_1"), "Save reloads permanent data")
	_check(loaded.grant(1), "Verified upgrade now exists in backup")
	_corrupt(path, '{"version":1,"crystals":-1}')
	loaded = Profile.new(path)
	_check(loaded.level("rare") == 1 and loaded.crystals == 20 and not loaded.notice.is_empty(), "Invalid primary recovers last valid backup")
	_check(loaded.reset(), "Reset committed")
	_corrupt(path, "broken JSON")
	loaded = Profile.new(path)
	_check(loaded.stage == 1 and loaded.crystals == 0 and loaded.levels.is_empty(), "Reset clears backup as well as primary")
	_corrupt(path + ".bak", "broken JSON")
	loaded = Profile.new(path)
	_check(loaded.crystals == 0 and not loaded.notice.is_empty(), "Two corrupt copies fall back to a fresh profile")
	var blocked := Profile.new(directory + "/missing/profile.json")
	_check(not blocked.grant(5) and blocked.crystals == 0 and not blocked.notice.is_empty(), "Write failure rolls back the grant")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".bak")
	DirAccess.remove_absolute(directory)

func _corrupt(path: String, payload: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(payload)

func _restart_check(path: String, writing: bool) -> void:
	var profile := Profile.new(path)
	if writing:
		_check(profile.grant(20, 2, "stage_1") and profile.buy("rare") and profile.buy("sr"), "First Godot process writes a research unlock")
	else:
		_check(profile.stage == 2 and profile.crystals == 14 and profile.level("sr") == 1 and profile.odds()[2] == 200,
			"Second Godot process restores research, crystals, stage and rarity odds")
	_report()

func _check_ui() -> void:
	screen = Screen.instantiate()
	screen.profile = Profile.new("")
	root.add_child(screen)
	await process_frame
	_check(screen.rune_grid.cards.size() == 9 and screen.army_grid.get_child_count() == 3, "Separate rune and deployment grids")
	_check(screen.odds_box.get_child(2).get_child(0).get_child(0).text.contains("Locked"), "Higher rarity lock visible")
	await _capture("locked-rarities.png")
	var oracle := Run.new(Profile.new(""))
	for seed_value in range(10000):
		oracle.rng.seed = seed_value
		var symbols := oracle.roll_grid()
		var matches := Run.winning_lines(symbols)
		if matches.size() == 2 and symbols[matches[0][0]] != symbols[matches[1][0]]:
			screen.run.rng.seed = seed_value
			break
	await _press(screen.spin_button, false)
	await _wait_for_spin()
	_check(screen.last_result.lines.size() >= 2 and screen.last_result.deployed.size() >= 2 and screen.run.gold == 1900, "Mouse spins and reveals multiple recruits")
	await create_timer(0.45).timeout
	var deployed: int = screen.last_result.deployed[0]
	await _press(screen.army_grid.get_child(deployed), true)
	_check(screen.selected == deployed and screen.detail.text.contains("Essence"), "Simulated touch selects a hero and shows its detail")
	await _capture("summoning-and-army.png")
	# Leave one opening and force the next spin to win to verify auto-stop at capacity.
	if not screen.run.army.has({}):
		screen.run.army[2] = {}
		screen._refresh()
	for seed_value in range(10000):
		oracle.rng.seed = seed_value
		if not Run.winning_lines(oracle.roll_grid()).is_empty():
			screen.run.rng.seed = seed_value
			break
	await _press(screen.auto_button, true)
	await _wait_for_spin()
	_check(not screen.auto and not screen.run.army.has({}) and screen.auto_button.disabled, "Touch Auto Spin stops at capacity")
	await _press(_find_button(screen.ui, "Research"), false)
	_check(is_instance_valid(screen.overlay) and _find_button(screen.overlay, "Insufficient Crystals   ·   3 ◆") != null, "Research view opens and disables unaffordable purchase")
	await _capture("permanent-research.png")
	await _press(_find_button(screen.overlay, "Back"), true)
	await _press(_find_button(screen.ui, "Settings"), false)
	await _press(_find_button(screen.overlay, "Reset Permanent Progress"), true)
	_check(_find_button(screen.overlay, "Cancel") != null and _find_button(screen.overlay, "Reset Progress") != null, "Reset requires explicit confirmation")
	await _press(_find_button(screen.overlay, "Cancel"), true)
	_check(screen.run.gold < 2000, "Cancel preserves current run")
	await _press(_find_button(screen.overlay, "Back"), false)
	await _press(_find_button(screen.ui, "Campaign"), true)
	await _press(_find_button(screen.overlay, "Start New Run"), false)
	_check(screen.run.gold == 2000 and screen.run.army.count({}) == 3 and screen.profile.crystals == 1, "New run through UI keeps retreat crystal and clears army")
	screen.profile.grant(2)
	await _press(_find_button(screen.ui, "Research"), false)
	await _press(_find_button(screen.overlay, "Purchase   ·   3 ◆"), true)
	_check(screen.profile.level("rare") == 1 and screen.profile.crystals == 0 and screen.profile.odds()[1] == 1000,
		"Touch research purchase spends crystals and changes odds")
	await _press(_find_button(screen.overlay, "Back"), false)
	await _press(_find_button(screen.ui, "Heroes"), true)
	_check(_find_button(screen.overlay, "Back") != null and screen.overlay.get_child(0).get_child_count() >= 4, "Hero Codex opens")
	await _press(_find_button(screen.overlay, "Back"), false)
	await _press(_find_button(screen.ui, "Settings"), false)
	await _press(_find_button(screen.overlay, "Reset Permanent Progress"), true)
	await _press(_find_button(screen.overlay, "Reset Progress"), false)
	_check(screen.profile.level("rare") == 0 and screen.profile.crystals == 0 and not is_instance_valid(screen.overlay), "Confirmed reset clears permanent progress")

func _wait_for_spin() -> void:
	var deadline := create_timer(5)
	while screen.spinning and deadline.time_left > 0:
		await process_frame
	_check(not screen.spinning, "Spin animation completes")

func _find_button(root_node: Node, text: String) -> Button:
	for child in root_node.get_children():
		if child is Button and child.text == text:
			return child
		var nested := _find_button(child, text)
		if nested != null:
			return nested
	return null

func _press(button: Control, touch: bool) -> void:
	if not is_instance_valid(button):
		_check(false, "Requested test control exists")
		return
	await process_frame
	await process_frame
	var location := root.get_final_transform() * button.get_global_rect().get_center()
	for down in [true, false]:
		if touch:
			var tap := InputEventScreenTouch.new()
			tap.position = location
			tap.pressed = down
			Input.parse_input_event(tap)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = location
			click.global_position = location
			click.pressed = down
			Input.parse_input_event(click)
	await process_frame

func _capture(filename: String) -> void:
	if capture_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(capture_dir.path_join(filename)) == OK, "Captured " + filename)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func _report() -> void:
	print("Phase 3 smoke test: %d checks, %d failure(s) · %s" % [checks, failures, root.size])
	quit(1 if failures else 0)
