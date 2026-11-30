extends Control

const UI := preload("res://game/components/ui_kit.gd")
const HeroTile := preload("res://game/components/hero_tile.gd")
const RuneGrid := preload("res://game/screens/rune_grid.gd")
const Profile := preload("res://game/progression/profile.gd")
const Run := preload("res://game/progression/run.gd")
const CONFIG := Profile.CONFIG
const FIELD := preload("res://assets/art/hollow_sanctum.webp")
const ATLASES := [preload("res://assets/art/hero_atlas.webp"), preload("res://assets/art/phase2_atlas.webp")]
const RARITY_NAMES := ["Common", "Rare", "Super Rare", "Legendary", "Mythic"]

var profile: Profile
var run: Run
var selected := -1
var combine_mode := ""
var spinning := false
var auto := false
var status: Label
var resource_label: Label
var encounter_label: Label
var odds_box: VBoxContainer
var army_grid: GridContainer
var army_heading: Label
var detail: Label
var actions: HBoxContainer
var spin_button: Button
var auto_button: Button
var resolve_button: Button
var finish_button: Button
var rune_grid: RuneGrid
var ui: Control
var overlay: Control
var auto_timer: Timer
var last_result: Dictionary = {}

func _ready() -> void:
	if profile == null:
		profile = Profile.new()
	run = Run.new(profile)
	var artwork := TextureRect.new()
	artwork.texture = FIELD
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, artwork, 0, 0, 1, 1)
	var shade := ColorRect.new()
	shade.color = Color("#0b0915d9")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, shade, 0, 0, 1, 1)
	ui = Control.new()
	UI.place(self, ui, .5, .5, .5, .5, -960, -540, 960, 540)
	_build_header()
	_build_play_area()
	auto_timer = Timer.new()
	auto_timer.one_shot = true
	auto_timer.wait_time = 0.85
	auto_timer.timeout.connect(_spin)
	add_child(auto_timer)
	_set_status(profile.notice if not profile.notice.is_empty() else "Spin the rune grid to recruit your first hero.")
	_refresh()

func _place(parent: Control, child: Control, x: float, y: float, w: float, h: float) -> void:
	UI.place(parent, child, 0, 0, 0, 0, x, y, x + w, y + h)

func _panel(parent: Control, x: float, y: float, w: float, h: float) -> Control:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", UI.surface(Color("#121021f5"), Color("#514065"), 18))
	_place(parent, panel, x, y, w, h)
	return panel

func _button(parent: Control, title: String, callback: Callable, kind := "secondary") -> Button:
	var button := UI.button(title, kind)
	parent.add_child(button)
	button.pressed.connect(callback)
	return button

func _build_header() -> void:
	_place(ui, UI.label("RUNE LEGION", 51, UI.GOLD, true), 48, 27, 410, 62)
	resource_label = UI.label("", 23, UI.GOLD)
	_place(ui, resource_label, 449, 34, 700, 58)
	var nav := UI.stack(false, 9)
	_place(ui, nav, 1165, 37, 700, 58)
	for pair: Array in [["Campaign", _campaign], ["Research", _research], ["Heroes", _roster], ["Settings", _settings]]:
		_button(nav, pair[0], pair[1]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var divider := ColorRect.new()
	divider.color = Color("#765d53")
	_place(ui, divider, 48, 108, 1824, 1)

func _build_play_area() -> void:
	var reel := _panel(ui, 48, 137, 520, 725)
	_place(reel, UI.label("Summoning Circle", 41, UI.IVORY, true), 25, 21, 470, 54)
	_place(reel, UI.label("Match three class runes along a line.", 21, UI.MUTED), 26, 80, 468, 35)
	rune_grid = RuneGrid.new()
	_place(reel, rune_grid, 25, 135, 469, 290)
	var controls := UI.stack(false, 10)
	_place(reel, controls, 25, 454, 469, 61)
	spin_button = _button(controls, "Spin", _spin, "gold")
	auto_button = _button(controls, "Auto Spin", _toggle_auto, "battle")
	for button in [spin_button, auto_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status = UI.label("", 23, UI.GOLD)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_place(reel, status, 26, 543, 464, 120)
	_place(reel, UI.label("8 lines  •  Rows, columns and diagonals", 18, UI.MUTED), 26, 665, 465, 35)

	var barracks := _panel(ui, 588, 137, 790, 725)
	_place(barracks, UI.label("Army Deployment", 41, UI.IVORY, true), 25, 21, 500, 54)
	army_heading = UI.label("", 21, UI.MUTED)
	_place(barracks, army_heading, 26, 80, 735, 35)
	army_grid = GridContainer.new()
	army_grid.columns = 3
	army_grid.add_theme_constant_override("h_separation", 10)
	army_grid.add_theme_constant_override("v_separation", 8)
	_place(barracks, army_grid, 25, 128, 740, 390)
	detail = UI.label("", 19, UI.IVORY)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(barracks, detail, 26, 523, 735, 110)
	actions = UI.stack(false, 8)
	_place(barracks, actions, 25, 641, 740, 58)

	var rarity := _panel(ui, 1398, 137, 474, 725)
	_place(rarity, UI.label("Rarity Research", 41, UI.IVORY, true), 24, 21, 423, 54)
	_place(rarity, UI.label("Odds per winning line", 21, UI.MUTED), 25, 80, 420, 35)
	odds_box = UI.stack(true, 10)
	_place(rarity, odds_box, 25, 133, 424, 545)

	var encounter := _panel(ui, 48, 885, 1824, 144)
	_place(encounter, UI.label("Campaign Encounter", 34, UI.IVORY, true), 24, 16, 820, 46)
	encounter_label = UI.label("", 21, UI.MUTED)
	_place(encounter, encounter_label, 26, 73, 1110, 42)
	var row := UI.stack(false, 10)
	_place(encounter, row, 1185, 45, 613, 62)
	finish_button = _button(row, "Retreat", _retreat)
	resolve_button = _button(row, "Preview Encounter", _resolve, "battle")
	for button in [finish_button, resolve_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _set_status(message: String) -> void:
	status.text = message

func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func _refresh() -> void:
	resource_label.text = "%d Gold     ◆ %d Rune Crystals" % [run.gold, profile.crystals]
	encounter_label.text = "%s  •  %s  •  Wave %d/%d  •  %d lives  •  Power %d / %d" % [
		CONFIG.stages[run.stage - 1].name, run.difficulty, run.wave, run.wave_limit(), run.lives, run.army_power(), run.required_power()]
	var occupied := 0
	for entry in run.army:
		if not entry.is_empty():
			occupied += 1
	army_heading.text = "%d / %d deployed   •   %d item slots (future)" % [occupied, run.army.size(), run.item_capacity()]
	_refresh_buttons()
	_refresh_army()
	_refresh_odds()

func _refresh_buttons() -> void:
	spin_button.text = "Spin  ·  %d Gold" % run.spin_cost()
	spin_button.disabled = spinning or auto or not run.can_spin()
	auto_button.text = "Stop Auto Spin" if auto else "Auto Spin"
	auto_button.disabled = not auto and not run.can_spin()
	resolve_button.disabled = spinning or not run.active or run.army_power() == 0
	finish_button.disabled = spinning or not run.active

func _refresh_army() -> void:
	_clear(army_grid)
	for slot in run.army.size():
		var hero := run.hero_at(slot)
		var atlas: Texture2D = null if hero.is_empty() else ATLASES[int(hero.portrait) / 6]
		var tile := HeroTile.new()
		army_grid.add_child(tile)
		tile.setup(hero, atlas, slot == selected or (not combine_mode.is_empty() and _valid_target(slot, combine_mode)))
		tile.custom_minimum_size = Vector2(235, 119)
		tile.pressed.connect(_select.bind(slot))
	_clear(actions)
	var inspected := run.hero_at(selected)
	if inspected.is_empty():
		detail.text = "Select a deployed hero to inspect stats and abilities.\nSelect an open slot to direct your next recruit."
		return
	detail.text = "%s   ·   %s / %s   ·   Rank %d\nHP %d    ATK %d    DEF %d    SPD %d    CRIT %d%%\n%s   ·   %s   ·   Essence %d / %d" % [
		inspected.name, inspected["class"], inspected.rarity, inspected.rank, inspected.hp, inspected.attack,
		inspected.defense, inspected.speed, inspected.critical, inspected.ability, inspected.faction,
		inspected.essence, inspected.rank + 1]
	for mode in ["Merge", "Absorb"]:
		var button := _button(actions, "Cancel " + mode if combine_mode == mode else mode, _combine_mode.bind(mode))
		button.disabled = spinning or (combine_mode != mode and not _has_target(mode))
	var promote := _button(actions, "Promote", _promote, "battle")
	promote.disabled = spinning or not run.can_promote(selected)

func _refresh_odds() -> void:
	_clear(odds_box)
	var weights := profile.odds()
	for index in weights.size():
		var rarity: String = CONFIG.rarities[index]
		var tint := Color(HeroTile.TINTS[rarity])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.surface(Color("#20182d"), tint.darkened(0.63), 9))
		odds_box.add_child(card)
		var content := UI.stack(true, 2)
		card.add_child(content)
		var title := "%s  ·  %s     %s" % [rarity, RARITY_NAMES[index], _percent(weights[index]) if profile.rarity_unlocked(index) else "Locked"]
		content.add_child(UI.label(title, 24, tint))
		if not profile.rarity_unlocked(index):
			var id: String = Profile.RARITY_UNLOCKS[index]
			var node: Dictionary = CONFIG.upgrades[id]
			content.add_child(UI.label("Stage %d  ·  Research %s" % [node.stage, node.name], 17, UI.MUTED))
	for id in Profile.ODDS_ORDER:
		if id != "start" and profile.level(id) == 0:
			var upgrade: Dictionary = CONFIG.upgrades[id]
			var upcoming := PackedStringArray()
			for index in weights.size():
				var value: int = CONFIG.odds[id][index]
				if value != int(weights[index]):
					upcoming.append("%s %s" % [CONFIG.rarities[index], _percent(value)])
			var next := UI.label("Next · %s (%d ◆)\n%s" % [upgrade.name, profile.cost(id), "  /  ".join(upcoming)], 19, UI.GOLD)
			next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			odds_box.add_child(next)
			break

func _percent(weight: int) -> String:
	var display := "%.2f" % (weight / 100.0)
	return display.rstrip("0").rstrip(".") + "%"

func _select(slot: int) -> void:
	if spinning or (auto and not combine_mode.is_empty()):
		return
	if not combine_mode.is_empty():
		var absorb := combine_mode == "Absorb"
		var source := slot if absorb else selected
		var target := selected if absorb else slot
		if run.combine(source, target, absorb):
			selected = target
			_set_status("Hero absorbed. Essence transferred." if absorb else "Heroes merged. Rank increased.")
			combine_mode = ""
		else:
			_set_status("Choose a highlighted compatible hero.")
	else:
		selected = slot
	_refresh()

func _has_target(mode: String) -> bool:
	for slot in run.army.size():
		if _valid_target(slot, mode):
			return true
	return false

func _valid_target(slot: int, mode: String) -> bool:
	return run.can_combine(slot, selected, true) if mode == "Absorb" else run.can_combine(selected, slot, false)

func _combine_mode(mode: String) -> void:
	_set_auto(false)
	combine_mode = "" if combine_mode == mode else mode
	_set_status("Choose a hero to absorb into the selected hero." if combine_mode == "Absorb" else
		"Choose an identical hero at the same rank." if combine_mode == "Merge" else "Hero selection cleared.")
	_refresh_army()

func _promote() -> void:
	if run.promote(selected):
		_set_status("Hero promoted. Rank increased.")
		_refresh()

func _toggle_auto() -> void:
	_set_auto(not auto)
	if auto and not spinning:
		_spin()

func _set_auto(enabled: bool) -> void:
	auto = enabled
	if not enabled:
		auto_timer.stop()
	_refresh_buttons()

func _spin() -> void:
	if spinning or not run.can_spin():
		_set_auto(false)
		return
	spinning = true
	combine_mode = ""
	_refresh_buttons()
	_set_status("The runes are spinning…")
	var result_grid := run.roll_grid()
	var effects_rng := RandomNumberGenerator.new()
	for pulse in 9:
		var display_grid := []
		for cell in 9:
			display_grid.append(Run.CATALOG.classes[effects_rng.randi_range(0, Run.CATALOG.classes.size() - 1)])
		rune_grid.show_symbols(display_grid, [], true)
		await get_tree().create_timer(0.045 + pulse * 0.012).timeout
	last_result = run.spin(result_grid, selected)
	rune_grid.show_symbols(result_grid, last_result.lines)
	spinning = false
	_refresh()
	for slot: int in last_result.deployed:
		army_grid.get_child(slot).reveal(run.hero_at(slot).rarity)
	var count: int = last_result.lines.size()
	var recruits: int = last_result.deployed.size()
	_set_status("No winning line. The army is unchanged." if count == 0 else "%d winning %s  •  %d recruited%s" % [
		count, "line" if count == 1 else "lines", recruits, "  •  %d over capacity" % last_result.overflow if last_result.overflow else ""])
	if auto and run.can_spin():
		auto_timer.start()
	else:
		_set_auto(false)

func _resolve() -> void:
	if spinning or not run.active or run.army_power() == 0:
		return
	_set_auto(false)
	_set_status(run.resolve_encounter(run.army_power() >= run.required_power()))
	_refresh()

func _retreat() -> void:
	if spinning or not run.active:
		return
	_set_auto(false)
	_set_status(run.finish_run("Retreat"))
	_refresh()

func _show_overlay(title: String, subtitle: String) -> Control:
	_close_overlay()
	_set_auto(false)
	overlay = ColorRect.new()
	overlay.color = Color("#090712ed")
	_place(ui, overlay, 0, 0, 1920, 1080)
	var panel := _panel(overlay, 46, 40, 1828, 1000)
	_place(panel, UI.label(title, 49, UI.GOLD, true), 28, 17, 1470, 65)
	_place(panel, UI.label(subtitle, 21, UI.MUTED), 30, 90, 1710, 40)
	var close := UI.button("Back")
	close.pressed.connect(_close_overlay)
	_place(panel, close, 1650, 25, 145, 58)
	return panel

func _close_overlay() -> void:
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
		overlay = null

func _campaign() -> void:
	if spinning:
		return
	var panel := _show_overlay("Campaign", "Encounter preview uses army power. Full combat arrives in a later phase.")
	var controls := UI.stack(true, 20)
	_place(panel, controls, 38, 168, 1200, 760)
	var stage_picker := OptionButton.new()
	stage_picker.add_theme_font_size_override("font_size", 23)
	stage_picker.custom_minimum_size.y = 55
	for index in CONFIG.stages.size():
		stage_picker.add_item("Stage %d  ·  %s%s" % [index + 1, CONFIG.stages[index].name, " (Locked)" if index + 1 > profile.stage else ""])
		stage_picker.set_item_disabled(index, index + 1 > profile.stage)
	stage_picker.select(run.stage - 1)
	controls.add_child(stage_picker)
	var mode_picker := OptionButton.new()
	mode_picker.add_theme_font_size_override("font_size", 23)
	mode_picker.custom_minimum_size.y = 55
	var modes: Array = CONFIG.difficulties.keys()
	for mode: String in modes:
		var definition: Dictionary = CONFIG.difficulties[mode]
		mode_picker.add_item("%s  ·  %d%% enemy power  ·  %d%% rewards  ·  %d lives" % [
			mode, roundi(definition.power * 100), roundi(definition.reward * 100), definition.lives])
	mode_picker.select(modes.find(run.difficulty))
	controls.add_child(mode_picker)
	var factions := PackedStringArray()
	for index in Run.CATALOG.factions.size():
		factions.append("%s (%s)" % [Run.CATALOG.factions[index], "Unlocked" if profile.stage > index else "Stage %d" % (index + 1)])
	controls.add_child(UI.label("Factions  ·  " + "   /   ".join(factions), 23, UI.GOLD))
	controls.add_child(UI.label("Starting a new run clears your army, gold and wave progress.", 23, UI.MUTED))
	_button(controls, "Start New Run", func(): _start_run(stage_picker.selected + 1, modes[mode_picker.selected]), "gold")

func _finish_for_restart() -> bool:
	run.finish_run("Retreat")
	return not run.active

func _start_run(stage: int, mode: String) -> void:
	if run.active and not _finish_for_restart():
		_set_status(profile.notice)
		_close_overlay()
		_refresh()
		return
	if run.start(stage, mode):
		selected = -1
		combine_mode = ""
		last_result = {}
		rune_grid.show_symbols([])
		_close_overlay()
		_set_status("New run started. Permanent research retained.")
		_refresh()

func _research(focus := "rare") -> void:
	if spinning:
		return
	var panel := _show_overlay("Permanent Research", "◆ %d Rune Crystals    •    Complete waves and stages to earn crystals and unlock research." % profile.crystals)
	var tree: Control = preload("res://game/screens/research_tree.gd").new()
	tree.profile = profile
	tree.picked = focus
	tree.purchase.connect(_purchase)
	_place(panel, tree, 28, 147, 1770, 822)

func _purchase(id: String) -> void:
	var bought := profile.buy(id)
	if bought:
		run.sync_capacity()
		_refresh()
		_research(id)
	elif not profile.notice.is_empty():
		_set_status(profile.notice)
		_close_overlay()

func _roster() -> void:
	if spinning:
		return
	var panel := _show_overlay("Hero Codex", "Browse recruitable heroes, their classes, and abilities.")
	var scroll := ScrollContainer.new()
	_place(panel, scroll, 30, 145, 1766, 820)
	var content := GridContainer.new()
	content.columns = 6
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("h_separation", 12)
	content.add_theme_constant_override("v_separation", 10)
	scroll.add_child(content)
	for hero: Dictionary in Run.CATALOG.heroes:
		var tile := HeroTile.new()
		content.add_child(tile)
		var preview := hero.duplicate()
		preview.rank = 1
		tile.setup(preview, ATLASES[int(hero.portrait) / 6], false)
		var locked: bool = not profile.rarity_unlocked(CONFIG.rarities.find(hero.rarity)) or not profile.faction_unlocked(hero.faction)
		if locked:
			tile.modulate = Color("#8d849a")
		tile.pressed.connect(_show_hero.bind(hero, locked))

func _show_hero(hero: Dictionary, locked: bool) -> void:
	var panel := _show_overlay(hero.name, "%s   ·   %s   ·   %s%s" % [hero.rarity, hero["class"], hero.faction, "   ·   Locked" if locked else ""])
	var preview := hero.duplicate()
	preview.rank = 1
	var tile := HeroTile.new()
	tile.setup(preview, ATLASES[int(hero.portrait) / 6], false)
	_place(panel, tile, 35, 170, 420, 420)
	_place(panel, UI.label("%s\nHP %d   •   ATK %d   •   DEF %d   •   SPD %d" % [
		hero.ability, hero.hp, hero.attack, hero.defense, hero.speed], 32), 500, 178, 900, 140)
	var back := UI.button("Return to Codex")
	back.pressed.connect(_roster)
	_place(panel, back, 500, 335, 290, 58)

func _settings() -> void:
	if spinning:
		return
	var panel := _show_overlay("Settings", profile.notice if not profile.notice.is_empty() else "Permanent progress is saved locally on this device.")
	var row := UI.stack(false, 15)
	_place(panel, row, 33, 173, 950, 68)
	_button(row, "Toggle Fullscreen", _toggle_fullscreen)
	_button(row, "Reset Permanent Progress", _confirm_reset)
	if OS.has_feature("mobile"):
		row.get_child(0).hide()

func _confirm_reset() -> void:
	var panel := _show_overlay("Reset Permanent Progress?", "This clears Rune Crystals, researched upgrades, unlocked stages and your current run.")
	var row := UI.stack(false, 15)
	_place(panel, row, 33, 173, 920, 68)
	_button(row, "Cancel", _settings)
	_button(row, "Reset Progress", _reset, "gold")

func _reset() -> void:
	if not profile.reset():
		_settings()
		return
	run.start()
	selected = -1
	combine_mode = ""
	last_result = {}
	rune_grid.show_symbols([])
	_close_overlay()
	_set_status("Permanent progress was reset.")
	_refresh()

func _toggle_fullscreen() -> void:
	var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close_overlay()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		_toggle_fullscreen()
