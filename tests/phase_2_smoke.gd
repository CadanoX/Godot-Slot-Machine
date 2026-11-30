extends SceneTree

const MAIN := preload("res://game/screens/battle_screen.tscn")

const Summoning := preload("res://game/data/summoning.gd")

var screen: Control
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check_rules()
	screen = MAIN.instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame

	var model: RefCounted = screen.summoning
	# Use a reproducible gameplay sequence with duplicates and all four rarities.
	for seed_value in 10000:
		var candidate := Summoning.new()
		candidate.rng.seed = seed_value
		var rarities := {}
		var identities := {}
		for slot in Summoning.BOARD_SIZE:
			candidate.summon(slot)
			var hero := candidate.hero_at(slot)
			rarities[hero.rarity] = true
			identities[hero.name] = true
		if rarities.size() == 4 and identities.size() < Summoning.BOARD_SIZE:
			model.rng.seed = seed_value
			break

	_check_layout()
	_check(screen.board_grid.columns == 3 and screen.board_grid.get_child_count() == 9, "Board has nine cells in three columns")
	_check(screen.roster_status.text == "0 / 9 deployed" and screen.gold_value.text == "2,000", "Board starts empty with 2,000 gold")
	await _press(screen.board_grid.get_child(2))
	_check(screen.selected == 2, "Mouse selects an empty tile")
	await _press(screen.summon_button, true)
	_check(model.board[2].rank == 1 and model.gold == 1900 and screen.gold_value.text == "1,900", "Touch summons into the selected slot for 100 gold")
	_check(screen.summon_button.disabled and not screen.reveal_timer.is_stopped(), "Summoning starts a staggered reveal")
	var first_tile: Button = screen.board_grid.get_child(2)
	_check(first_tile.get_children().any(func(child): return child is ColorRect), "Rarity reveal overlays the portrait")
	await _press(screen.summon_button)
	_check(model.gold == 1900, "Input during reveal does not double-charge")
	await _wait_until(func(): return screen.reveal_timer.is_stopped(), 3)
	_check(not first_tile.get_children().any(func(child): return child is ColorRect), "Reveal cleans up its visual overlay")
	_check(screen.hero_title.text.contains(model.hero_at(2).name) and screen.hero_stats.text.contains("SPD"), "Deployed hero statistics are visible")

	await _press(screen.auto_button, true)
	_check(not screen.auto_timer.is_stopped() and model.gold == 1800, "Auto Summon starts and spends gold")
	await _press(screen.auto_button)
	_check(screen.auto_timer.is_stopped(), "Auto Summon can be stopped manually")
	await _wait_until(func(): return screen.reveal_timer.is_stopped(), 3)
	await _press(screen.auto_button)
	await _wait_until(func(): return not screen.auto_button.button_pressed, 18)
	_check(screen.roster_status.text == "9 / 9 deployed" and model.gold == 1100, "Auto Summon fills the board and stops")
	_check(screen.summon_button.disabled and screen.auto_button.disabled, "A full board prevents spending")
	await _wait_until(func(): return screen.reveal_timer.is_stopped(), 3)

	var source := -1
	var target := -1
	for first in Summoning.BOARD_SIZE:
		for second in range(first + 1, Summoning.BOARD_SIZE):
			if model.can_merge(first, second):
				source = first
				target = second
				break
		if source >= 0:
			break
	_check(source >= 0, "Gameplay summoned an identical pair")
	if source >= 0:
		await _press(screen.board_grid.get_child(source), true)
		await _press(screen.merge_button)
		_check(screen.merge_source == source, "Merge lets the player choose a target")
		await _press(screen.merge_button, true)
		_check(screen.merge_source == -1 and model.can_merge(source, target), "Cancelling a merge preserves both heroes")
		await _press(screen.merge_button)
		var base_hp: int = model.hero_at(target).hp
		await _press(screen.board_grid.get_child(target), true)
		_check(model.board[source].is_empty() and model.board[target].rank == 2, "Touch merge consumes the source and ranks up the target")
		_check(screen.hero_title.text.contains("Rank 2") and model.hero_at(target).hp > base_hp, "Rank and increased stats are visible")
		await _wait_until(func(): return screen.reveal_timer.is_stopped(), 3)
		_check(not screen.summon_button.disabled, "Merging frees a summoning slot")
		await _press(screen.summon_button)
		await _wait_until(func(): return screen.reveal_timer.is_stopped(), 3)
		await _press(screen.board_grid.get_child(target))

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			_check(image.save_png(argument.trim_prefix("--capture=")) == OK, "Gameplay screenshot written")

	# Exercise the low-gold stop through the same UI and timer used in gameplay.
	for slot in [0, 1]:
		model.board[slot] = {}
		screen._update_tile(slot)
	model.gold = 100
	screen._refresh_controls()
	await _press(screen.auto_button)
	_check(model.gold == 0 and not screen.auto_button.button_pressed and screen.auto_timer.is_stopped(), "Auto Summon stops after spending the last 100 gold")
	_check(screen.auto_button.disabled and screen.summon_button.disabled, "Unaffordable summons are disabled with a slot still open")

	for tab in ["Heroes", "Upgrades", "Settings"]:
		var button: Button = _navigation_button(tab)
		await _press(button, true)
		_check(screen.overlay.visible and screen.overlay_content.get_child(0).text == tab, "%s page opens with touch" % tab)
		await _press(screen.overlay_content.get_child(-1))
		_check(not screen.overlay.visible and _navigation_button("Battle").button_pressed, "Return closes %s page" % tab)

	await _press(screen.battle_button)
	_check(screen.encounter_status.text.contains("Combat arrives"), "Battle remains a preview")
	print("Phase 2 smoke test: %d failure(s) · %s window" % [failures, root.size])
	quit(1 if failures else 0)

func _check_rules() -> void:
	var counts := {"R": 0, "SR": 0, "SSR": 0, "UR": 0}
	for roll in range(1, 101):
		counts[Summoning.rarity_for_roll(roll)] += 1
	_check(counts == {"R": 60, "SR": 30, "SSR": 9, "UR": 1}, "All 100 outcomes yield the exact published odds")
	var model := Summoning.new()
	var heroes: Array = Summoning.CATALOG.data.heroes
	var names := {}
	var stats := {}
	var portraits := {}
	for hero: Dictionary in heroes:
		names[hero.name] = true
		stats[[hero.hp, hero.attack, hero.defense, hero.speed]] = true
		portraits[int(hero.portrait)] = true
	_check(heroes.size() == 12 and names.size() == 12 and stats.size() == 12 and portraits.size() == 12, "Twelve unique heroes, stat profiles, and portraits")
	for rarity in counts:
		_check(not model.pools[rarity].is_empty(), "%s has summonable heroes" % rarity)
	model.board[0] = {"id": 0, "rank": 1}
	model.board[1] = {"id": 1, "rank": 1}
	_check(not model.merge_heroes(0, 1), "Different heroes cannot merge")
	model.board[1] = {"id": 0, "rank": 2}
	_check(not model.merge_heroes(0, 1) and not model.merge_heroes(0, 0), "Rank mismatch and self merge are rejected")
	for rank in range(1, Summoning.MAX_RANK):
		model.board[0] = {"id": 0, "rank": rank}
		model.board[1] = {"id": 0, "rank": rank}
		_check(model.merge_heroes(0, 1) and model.board[1].rank == rank + 1 and model.board[0].is_empty(), "Rank %d merges to %d" % [rank, rank + 1])
	model.board[0] = {"id": 0, "rank": 5}
	_check(not model.merge_heroes(0, 1) and model.gold == 2000, "Rank five is capped and merges cost no gold")
	model.gold = 99
	_check(model.summon(2) == -1 and model.gold == 99 and model.board[2].is_empty(), "Failed summon preserves gold and board")

func _wait_until(condition: Callable, seconds: float) -> void:
	var deadline := create_timer(seconds)
	while not condition.call() and deadline.time_left > 0:
		await process_frame

func _check_layout() -> void:
	var bounds := screen.get_global_rect()
	for control: Control in [screen.board_grid, screen.summon_button, screen.auto_button, screen.battle_button]:
		_check(bounds.encloses(control.get_global_rect()), "%s fits inside the viewport" % control.name)
	for button in screen.nav_buttons.get_buttons():
		_check(bounds.encloses(button.get_global_rect()), "%s navigation fits inside the viewport" % button.text)

func _navigation_button(tab: String) -> Button:
	for button in screen.nav_buttons.get_buttons():
		if button.text == tab:
			return button
	return null

func _press(control: Control, touch := false) -> void:
	await process_frame
	await process_frame
	var position := root.get_final_transform() * control.get_global_rect().get_center()
	for pressed in [true, false]:
		if touch:
			var tap := InputEventScreenTouch.new()
			tap.position = position
			tap.pressed = pressed
			Input.parse_input_event(tap)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = position
			click.global_position = position
			click.pressed = pressed
			Input.parse_input_event(click)
		await process_frame

func _check(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	printerr("FAIL: ", message)
