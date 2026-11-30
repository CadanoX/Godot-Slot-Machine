extends RefCounted

const IVORY := Color("#f4e8d6")
const GOLD := Color("#e7be7c")
const MUTED := Color("#a7a1ba")
const PURPLE := Color("#baa6f5")
const LINE := Color("#3e3353")
const SERIF := preload("res://assets/fonts/LiberationSerif-Regular.ttf")

static func surface(fill: Color, stroke: Color, radius: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

static func label(value: String, size: int, tint: Color = IVORY, serif := false) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", tint)
	if serif:
		item.add_theme_font_override("font", SERIF)
	return item

static func button(value: String, kind := "secondary") -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size.y = 58
	item.add_theme_font_size_override("font_size", 22)
	var fill := Color("#211a34")
	var border := LINE
	var ink := IVORY
	match kind:
		"gold":
			fill = Color("#e3b975")
			border = Color("#ffe0a4")
			ink = Color("#211427")
		"battle":
			fill = Color("#573890")
			border = Color("#ad85e2")
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var tint := fill
		if state == "hover":
			tint = fill.lightened(0.09)
		elif state in ["pressed", "hover_pressed"]:
			tint = fill.darkened(0.18)
		var stroke := border
		if kind == "navigation" and state in ["pressed", "hover_pressed"]:
			tint = Color("#38284e")
			stroke = Color("#866746")
		var style := surface(tint, stroke, 10)
		if state == "focus":
			style.draw_center = false
			style.border_color = GOLD
			style.set_border_width_all(2)
		item.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		item.add_theme_color_override(state, ink)
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return item

static func stack(vertical: bool, spacing: int) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	return box

static func place(parent: Control, child: Control, left: float, top: float,
		right: float, bottom: float, x0 := 0.0, y0 := 0.0, x1 := 0.0, y1 := 0.0) -> void:
	parent.add_child(child)
	child.set_anchor(SIDE_LEFT, left)
	child.set_anchor(SIDE_TOP, top)
	child.set_anchor(SIDE_RIGHT, right)
	child.set_anchor(SIDE_BOTTOM, bottom)
	child.offset_left = x0
	child.offset_top = y0
	child.offset_right = x1
	child.offset_bottom = y1
