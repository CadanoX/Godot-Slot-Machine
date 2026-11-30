extends Button

const UI := preload("res://game/components/ui_kit.gd")
const TINTS := {"N": "#c8bfdb", "R": "#a3cabf", "SR": "#89bcff", "SSR": "#d9a1ff", "UR": "#ffd38b"}

var rarity_color := Color("#514265")

func setup(hero: Dictionary, atlas: Texture2D, selected: bool) -> void:
	custom_minimum_size = Vector2(130, 128)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	if not hero.is_empty():
		rarity_color = Color(TINTS[hero.rarity])
	set_selected(selected)
	if hero.is_empty():
		var mark := UI.label("◇", 45, Color("#66537b"))
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UI.place(self, mark, 0, 0, 1, 1, 0, -8, 0, -8)
		var empty := UI.label("Empty", 16, UI.MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.place(self, empty, 0, 1, 1, 1, 0, -32, 0, -8)
		tooltip_text = "Empty deployment slot"
		return

	var art := TextureRect.new()
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if hero.has("portrait_path"):
		art.texture = load(hero.portrait_path) as Texture2D
	elif atlas != null:
		var crop := AtlasTexture.new()
		var cell := atlas.get_size() / Vector2(3, 2)
		var index := int(hero.portrait) % 6
		crop.atlas = atlas
		crop.region = Rect2(Vector2(index % 3, floori(index / 3.0)) * cell, cell)
		crop.filter_clip = true
		art.texture = crop
	UI.place(self, art, 0, 0, 1, 1, 3, 3, -3, -3)

	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#0a091100"), Color("#0a0911ef")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	UI.place(self, shade, 0, 0.38, 1, 1, 3, 0, -3, -3)

	var badge := PanelContainer.new()
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	var badge_style := UI.surface(Color("#15101fe9"), rarity_color.darkened(0.45), 5)
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	badge_style.content_margin_top = 2
	badge_style.content_margin_bottom = 2
	badge.add_theme_stylebox_override("panel", badge_style)
	badge.add_child(UI.label(hero.rarity, 15, rarity_color))
	UI.place(self, badge, 0, 0, 0, 0, 10, 10, 10, 10)

	var name_label := UI.label(hero.name, 22, UI.IVORY, true)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.place(self, name_label, 0, 1, 1, 1, 11, -36, -11, -5)
	var rank := UI.label("Rank %d" % hero.rank, 16, rarity_color)
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rank.add_theme_color_override("font_shadow_color", Color.BLACK)
	rank.add_theme_constant_override("shadow_offset_x", 1)
	rank.add_theme_constant_override("shadow_offset_y", 2)
	UI.place(self, rank, 0.35, 0, 1, 0, 0, 10, -11, 32)
	tooltip_text = "%s · %s · Rank %d" % [hero.name, hero.rarity, hero.rank]

func reveal(rarity: String) -> void:
	var veil := ColorRect.new()
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.color = Color("#151022")
	UI.place(self, veil, 0, 0, 1, 1, 3, 3, -3, -3)
	var sigils: String = {"N": "◇", "R": "◇", "SR": "✧  ✦  ✧", "SSR": "✦  ❖  ✦", "UR": "✧  ✦  ✹  ✦  ✧"}[rarity]
	var glyph := UI.label(sigils, 34, rarity_color)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.place(veil, glyph, 0, 0, 1, 1)
	var fade: float = {"N": 0.18, "R": 0.24, "SR": 0.32, "SSR": 0.42, "UR": 0.52}[rarity]
	var tween := create_tween()
	tween.tween_interval(0.12)
	tween.tween_property(veil, "color", rarity_color, 0.09)
	tween.tween_property(veil, "modulate:a", 0.0, fade).set_ease(Tween.EASE_OUT)
	tween.tween_callback(veil.queue_free)

func set_selected(selected: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var stroke := rarity_color.darkened(0.4)
		if selected or state != "normal":
			stroke = UI.GOLD
		var style := UI.surface(Color("#171326"), stroke, 10)
		style.set_border_width_all(2)
		if state == "focus":
			style.draw_center = false
		add_theme_stylebox_override(state, style)
