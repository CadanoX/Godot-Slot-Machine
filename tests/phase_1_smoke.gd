extends SceneTree

const MAIN := preload("res://game/screens/battle_screen.tscn")

var screen: Control
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	screen = MAIN.instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame
	_check(screen.board_grid.columns == 3 and screen.board_grid.get_child_count() == 9, "Board has nine cells in three columns")
	_check(screen.roster_status.text == "6 / 9 deployed", "Preview roster loads")
	_check_layout()

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			_check(image.save_png(argument.trim_prefix("--capture=")) == OK, "Screenshot written")

	var initial_gold: int = int(screen.preview.gold)
	await _press(screen.board_grid.get_child(2))
	_check(screen.selected == 2, "Mouse selects a board tile")
	await _press(screen.summon_button, true)
	_check(screen.board[2] == 0 and screen.roster_status.text == "7 / 9 deployed", "Touch summons into the selected slot")
	await _press(screen.auto_button)
	_check(screen.auto_button.button_pressed and screen.roster_status.text == "8 / 9 deployed", "Auto Summon starts")
	await create_timer(1.5).timeout
	_check(screen.roster_status.text == "9 / 9 deployed" and not screen.auto_button.button_pressed, "Auto Summon fills the board and turns itself off")
	await _press(screen.summon_button)
	_check(screen.encounter_status.text.contains("full") and int(screen.preview.gold) == initial_gold, "Full board feedback and preview gold stays fixed")

	for tab in ["Heroes", "Upgrades", "Settings"]:
		var button: Button = _navigation_button(tab)
		await _press(button, true)
		_check(screen.overlay.visible and screen.overlay_content.get_child(0).text == tab, "%s page opens with touch" % tab)
		await _press(screen.overlay_content.get_child(-1))
		_check(not screen.overlay.visible and _navigation_button("Battle").button_pressed, "Return closes %s page" % tab)

	await _press(screen.battle_button)
	_check(screen.encounter_status.text.contains("Combat arrives"), "Battle button displays preview feedback")
	print("Phase 1 smoke test: %d failure(s) · %s window" % [failures, root.size])
	quit(1 if failures else 0)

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
