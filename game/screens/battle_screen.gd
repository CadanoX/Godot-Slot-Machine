extends Control

const UI := preload("res://game/components/ui_kit.gd")
const HeroTile := preload("res://game/components/hero_tile.gd")
const PREVIEW := preload("res://game/data/preview.json")
const Summoning := preload("res://game/data/summoning.gd")
const TABS := ["Battle", "Heroes", "Upgrades", "Settings"]

var preview: Dictionary
var summoning := Summoning.new()
var portrait_atlases: Array[Texture2D]
var selected := -1
var merge_source := -1
var merge_button: Button
var gold_value: Label
var hero_title: Label
var hero_stats: Label
var reveal_timer: Timer
var board_grid: GridContainer
var roster_status: Label
var encounter_status: Label
var nav_buttons: ButtonGroup
var overlay: ColorRect
var overlay_content: VBoxContainer
var auto_timer: Timer
var auto_button: Button
var summon_button: Button
var battle_button: Button

func _ready() -> void:
	preview = PREVIEW.data
	portrait_atlases = [
		load("res://assets/art/hero_atlas.webp") as Texture2D,
		load("res://assets/art/phase2_atlas.webp") as Texture2D,
	]
	_build_background()
	var page := UI.stack(true, 22)
	UI.place(self, page, 0, 0, 1, 1, 56, 30, -56, -24)
	page.add_child(_build_header())
	var main := UI.stack(false, 24)
	main.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(main)
	main.add_child(_build_board())
	main.add_child(_build_battlefield())
	page.add_child(_build_navigation())
	_build_overlay()
	auto_timer = Timer.new()
	auto_timer.wait_time = 1.1
	auto_timer.timeout.connect(_summon)
	add_child(auto_timer)
	reveal_timer = Timer.new()
	reveal_timer.one_shot = true
	reveal_timer.wait_time = 0.76
	reveal_timer.timeout.connect(_refresh_controls)
	add_child(reveal_timer)
	for slot in Summoning.BOARD_SIZE:
		_update_tile(slot)
	_refresh_controls()

func _build_background() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#1c1229"), Color("#080a16"), Color("#120e20")])
	gradient.offsets = PackedFloat32Array([0, 0.55, 1])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.06, 0)
	texture.fill_to = Vector2(0.91, 1)
	var background := TextureRect.new()
	background.texture = texture
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = MOUSE_FILTER_IGNORE
	UI.place(self, background, 0, 0, 1, 1)

func _build_header() -> Control:
	var section := UI.stack(true, 14)
	var row := UI.stack(false, 26)
	row.custom_minimum_size.y = 96
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	section.add_child(row)

	var seal := PanelContainer.new()
	seal.custom_minimum_size = Vector2(72, 72)
	seal.size_flags_vertical = SIZE_SHRINK_CENTER
	seal.add_theme_stylebox_override("panel", UI.surface(Color("#241a34"), Color("#826344"), 20))
	var rune := UI.label("✦", 36, UI.GOLD)
	rune.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal.add_child(rune)
	row.add_child(seal)

	var title := UI.label("RUNE LEGION", 57, UI.GOLD, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(_stat("STAGE", "%02d" % int(preview.stage)))
	row.add_child(_stat("WAVE", "%d / %d" % [preview.wave, preview.wave_limit]))
	var gold_panel := _stat("GOLD", "", UI.GOLD, 196)
	gold_value = gold_panel.get_child(0).get_child(1) as Label
	row.add_child(gold_panel)

	var rule := ColorRect.new()
	rule.color = Color("#503d51")
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	section.add_child(rule)
	return section

func _format_gold(amount: int) -> String:
	if amount < 1000:
		return str(amount)
	return "%s,%03d" % [_format_gold(floori(amount / 1000.0)), amount % 1000]

func _stat(caption: String, value: String, tint := UI.IVORY, width := 145) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.size_flags_vertical = SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", UI.surface(Color("#151324"), UI.LINE))
	var stack := UI.stack(true, 2)
	panel.add_child(stack)
	stack.add_child(UI.label(caption, 14, UI.MUTED))
	stack.add_child(UI.label(value, 27, tint, true))
	return panel

func _build_board() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 630
	var style := UI.surface(Color("#101020"), UI.LINE, 18)
	style.content_margin_top = 22
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	var column := UI.stack(true, 14)
	panel.add_child(column)

	var heading := UI.stack(false, 16)
	column.add_child(heading)
	var title := UI.label("Summoning Board", 35, UI.IVORY, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(title)
	roster_status = UI.label("", 17, UI.PURPLE)
	heading.add_child(roster_status)

	column.add_child(UI.label("Summon odds   R 60%   ·   SR 30%   ·   SSR 9%   ·   UR 1%", 17, UI.MUTED))

	board_grid = GridContainer.new()
	board_grid.columns = 3
	board_grid.size_flags_vertical = SIZE_EXPAND_FILL
	board_grid.add_theme_constant_override("h_separation", 12)
	board_grid.add_theme_constant_override("v_separation", 12)
	column.add_child(board_grid)

	var actions := UI.stack(false, 10)
	column.add_child(actions)
	summon_button = UI.button("✦ Summon · %d" % Summoning.SUMMON_COST, "gold")
	summon_button.size_flags_horizontal = SIZE_EXPAND_FILL
	summon_button.pressed.connect(_summon)
	actions.add_child(summon_button)
	auto_button = UI.button("Auto Summon")
	auto_button.toggle_mode = true
	auto_button.toggled.connect(_set_auto_summon)
	actions.add_child(auto_button)
	merge_button = UI.button("Merge")
	merge_button.custom_minimum_size.x = 106
	merge_button.pressed.connect(_start_merge)
	actions.add_child(merge_button)
	return panel

func _build_battlefield() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	var frame := UI.surface(Color("#101020"), UI.LINE, 18)
	frame.content_margin_left = 0
	frame.content_margin_right = 0
	frame.content_margin_top = 0
	frame.content_margin_bottom = 0
	panel.add_theme_stylebox_override("panel", frame)
	var column := UI.stack(true, 0)
	panel.add_child(column)

	var scene := Control.new()
	scene.clip_contents = true
	scene.custom_minimum_size.y = 430
	scene.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scene)
	var art := TextureRect.new()
	art.texture = load("res://assets/art/hollow_sanctum.webp") as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	UI.place(scene, art, 0, 0, 1, 1, 2, 2, -2, 0)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0, 0.34, 0.63, 1])
	gradient.colors = PackedColorArray([Color("#090813c7"), Color("#0908130d"), Color("#09081300"), Color("#0e0d1ee8")])
	var fade := GradientTexture2D.new()
	fade.gradient = gradient
	fade.fill_from = Vector2(0, 0)
	fade.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	UI.place(scene, shade, 0, 0, 1, 1)

	var title := UI.stack(true, 2)
	title.add_child(UI.label("BATTLEFIELD", 17, UI.GOLD))
	title.add_child(UI.label(preview.encounter, 46, UI.IVORY, true))
	UI.place(scene, title, 0, 0, 1, 0, 30, 26, -30, 26)

	var enemy := UI.label(preview.enemy, 34, UI.IVORY, true)
	UI.place(scene, enemy, 0, 1, 1, 1, 30, -64, -30, -15)

	var footer := PanelContainer.new()
	var footer_style := UI.surface(Color("#161225"), UI.LINE, 16)
	footer_style.corner_radius_top_left = 0
	footer_style.corner_radius_top_right = 0
	footer_style.content_margin_left = 28
	footer_style.content_margin_right = 28
	footer_style.content_margin_top = 20
	footer_style.content_margin_bottom = 20
	footer.add_theme_stylebox_override("panel", footer_style)
	column.add_child(footer)
	var actions := UI.stack(false, 20)
	footer.add_child(actions)
	var briefing := UI.stack(true, 4)
	briefing.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(briefing)
	hero_title = UI.label("", 26, UI.IVORY, true)
	hero_stats = UI.label("", 18, UI.PURPLE)
	briefing.add_child(hero_title)
	briefing.add_child(hero_stats)
	encounter_status = UI.label("Choose an empty slot or summon into the first available slot.", 18, UI.MUTED)
	encounter_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	briefing.add_child(encounter_status)
	battle_button = UI.button("⚔  Battle", "battle")
	battle_button.custom_minimum_size.x = 235
	battle_button.pressed.connect(_preview_battle)
	actions.add_child(battle_button)
	return panel

func _build_navigation() -> Control:
	var bar := UI.stack(false, 12)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_buttons = ButtonGroup.new()
	for tab: String in TABS:
		var button := UI.button(tab, "navigation")
		button.custom_minimum_size = Vector2(240, 65)
		button.toggle_mode = true
		button.button_group = nav_buttons
		button.set_pressed_no_signal(tab == "Battle")
		button.pressed.connect(_open_tab.bind(tab))
		bar.add_child(button)
	return bar

func _build_overlay() -> void:
	overlay = ColorRect.new()
	overlay.color = Color("#070611cc")
	UI.place(self, overlay, 0, 0, 1, 1)
	var center := CenterContainer.new()
	UI.place(overlay, center, 0, 0, 1, 1)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 620
	var style := UI.surface(Color("#191329"), Color("#746088"), 18)
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	overlay_content = UI.stack(true, 12)
	panel.add_child(overlay_content)
	overlay.hide()

func _open_tab(tab: String) -> void:
	for button in nav_buttons.get_buttons():
		button.set_pressed_no_signal(button.text == tab)
	if tab == "Battle":
		overlay.hide()
		return
	for child in overlay_content.get_children():
		overlay_content.remove_child(child)
		child.queue_free()
	overlay_content.add_child(UI.label(tab, 42, UI.GOLD, true))
	match tab:
		"Heroes":
			var roster := GridContainer.new()
			roster.columns = 2
			roster.add_theme_constant_override("h_separation", 38)
			roster.add_theme_constant_override("v_separation", 10)
			overlay_content.add_child(roster)
			for hero: Dictionary in preview.heroes:
				roster.add_child(UI.label("%s · %s — %s" % [hero.name, hero.rarity, hero.role], 21, Color(HeroTile.TINTS[hero.rarity])))
		"Upgrades":
			overlay_content.add_child(UI.label("Select a hero, tap Merge, then choose its matching copy.", 23))
			overlay_content.add_child(UI.label("Both heroes must share a rank. The target gains one rank.", 20, UI.MUTED))
			overlay_content.add_child(UI.label("Maximum rank 5 · +25% of base stats per rank", 20, UI.PURPLE))
		"Settings":
			overlay_content.add_child(UI.label("Display mode", 24))
			var fullscreen := UI.button("Toggle fullscreen")
			fullscreen.pressed.connect(_toggle_fullscreen)
			if OS.has_feature("mobile"):
				fullscreen.disabled = true
				fullscreen.tooltip_text = "Android opens in landscape fullscreen."
			overlay_content.add_child(fullscreen)
	var back := UI.button("Return to battlefield", "gold")
	back.pressed.connect(_open_tab.bind("Battle"))
	overlay_content.add_child(back)
	overlay.show()
	back.grab_focus()

func _toggle_fullscreen() -> void:
	var window := get_window()
	window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and overlay.visible:
		_open_tab("Battle")
		get_viewport().set_input_as_handled()

func _update_tile(slot: int, animated := false) -> void:
	var restore_focus := false
	if slot < board_grid.get_child_count():
		var old := board_grid.get_child(slot) as Button
		restore_focus = old.has_focus()
		board_grid.remove_child(old)
		old.queue_free()
	var hero := summoning.hero_at(slot)
	var atlas: Texture2D = null if hero.is_empty() else portrait_atlases[floori(float(hero.portrait) / 6.0)]
	var tile := HeroTile.new()
	tile.setup(hero, atlas, slot == selected)
	tile.pressed.connect(_select_slot.bind(slot))
	board_grid.add_child(tile)
	board_grid.move_child(tile, slot)
	if restore_focus:
		tile.grab_focus()
	if animated:
		tile.reveal(hero.rarity)

func _refresh_controls() -> void:
	var empty := summoning.board.count({})
	var can_summon := empty > 0 and summoning.gold >= Summoning.SUMMON_COST
	roster_status.text = "%d / %d deployed" % [Summoning.BOARD_SIZE - empty, Summoning.BOARD_SIZE]
	gold_value.text = _format_gold(summoning.gold)
	summon_button.disabled = not can_summon or not reveal_timer.is_stopped() or merge_source >= 0
	auto_button.disabled = not can_summon
	merge_button.disabled = summoning.hero_at(selected).is_empty() or not reveal_timer.is_stopped()
	merge_button.text = "Cancel" if merge_source >= 0 else "Merge"
	for slot in Summoning.BOARD_SIZE:
		board_grid.get_child(slot).set_selected(slot == selected or summoning.can_merge(merge_source, slot))

	var hero := summoning.hero_at(selected)
	if hero.is_empty():
		hero_title.text = "Hero statistics"
		hero_stats.text = "Select a deployed hero to inspect its stats."
	else:
		hero_title.text = "%s · %s  |  %s · Rank %d" % [hero.name, hero.role, hero.rarity, hero.rank]
		hero_stats.text = "HP  %d     ATK  %d     DEF  %d     SPD  %d" % [hero.hp, hero.attack, hero.defense, hero.speed]
	hero_stats.add_theme_color_override("font_color", UI.PURPLE if hero.is_empty() else Color(HeroTile.TINTS[hero.rarity]))

func _select_slot(index: int) -> void:
	if merge_source >= 0:
		if index == merge_source:
			_start_merge()
		elif summoning.merge_heroes(merge_source, index):
			var source := merge_source
			merge_source = -1
			selected = index
			_update_tile(source)
			_update_tile(index, true)
			reveal_timer.start()
			encounter_status.text = "%s reached rank %d." % [summoning.hero_at(index).name, summoning.board[index].rank]
			_refresh_controls()
		else:
			encounter_status.text = "Choose an identical hero of the same rank, or cancel."
		return
	selected = index
	encounter_status.text = "Slot %d selected · Ready to summon" % (index + 1) if summoning.board[index].is_empty() else "Use Merge to combine two identical heroes of the same rank."
	_refresh_controls()

func _start_merge() -> void:
	if merge_source >= 0:
		merge_source = -1
		encounter_status.text = "Merge cancelled."
	elif not summoning.hero_at(selected).is_empty():
		var hero := summoning.hero_at(selected)
		if hero.rank >= Summoning.MAX_RANK:
			encounter_status.text = "This hero has reached maximum rank."
			return
		var has_match := false
		for slot in Summoning.BOARD_SIZE:
			if summoning.can_merge(selected, slot):
				has_match = true
				break
		if not has_match:
			encounter_status.text = "Deploy another %s at rank %d to merge." % [hero.name, hero.rank]
			return
		auto_button.button_pressed = false
		merge_source = selected
		encounter_status.text = "Select a highlighted copy to receive the upgrade."
	_refresh_controls()

func _set_auto_summon(enabled: bool) -> void:
	if enabled:
		merge_source = -1
		auto_button.text = "Auto: On"
		auto_timer.start()
		_summon()
	else:
		auto_button.text = "Auto Summon"
		auto_timer.stop()
	_refresh_controls()

func _summon() -> void:
	if not reveal_timer.is_stopped() or merge_source >= 0:
		return
	var slot := summoning.summon(selected)
	if slot < 0:
		auto_button.button_pressed = false
		_refresh_controls()
		return
	selected = slot
	reveal_timer.start()
	_update_tile(slot, true)
	var hero := summoning.hero_at(slot)
	encounter_status.text = "%s joined the board." % hero.name
	if not summoning.board.has({}):
		encounter_status.text += " Board full."
		auto_button.button_pressed = false
	elif summoning.gold < Summoning.SUMMON_COST:
		encounter_status.text += " Insufficient gold for another summon."
		auto_button.button_pressed = false
	_refresh_controls()

func _preview_battle() -> void:
	encounter_status.text = "Encounter selected · Combat arrives in a later phase."
