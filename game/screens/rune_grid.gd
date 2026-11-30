extends Control

const UI := preload("res://game/components/ui_kit.gd")
const ICONS := {"Knight": "⚔", "Archer": "➶", "Mage": "✦", "Assassin": "☽", "Healer": "✚", "Tank": "⬡"}
const COLORS := {"Knight": "#e8bc7a", "Archer": "#82d3b1", "Mage": "#b8aafa", "Assassin": "#dca4ed", "Healer": "#efabac", "Tank": "#9bc4eb"}
const CELL := Vector2(149, 90)
const STEP := Vector2(160, 100)

var symbols: Array = []
var wins: Array = []
var cards: Array[PanelContainer] = []
var glyphs: Array[Label] = []
var names: Array[Label] = []
var lines: Node2D
var glow: Tween

func _ready() -> void:
	custom_minimum_size = Vector2(469, 290)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 9:
		var card := PanelContainer.new()
		card.position = point(i)
		card.size = CELL
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var group := UI.stack(true, 0)
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(group)
		var glyph := UI.label("", 34)
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		group.add_child(glyph)
		var caption := UI.label("", 16, UI.MUTED)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		group.add_child(caption)
		add_child(card)
		cards.append(card)
		glyphs.append(glyph)
		names.append(caption)
	lines = Node2D.new()
	lines.draw.connect(_draw_lines)
	add_child(lines)
	show_symbols([])

func point(index: int) -> Vector2:
	return Vector2(index % 3, floori(index / 3.0)) * STEP

func show_symbols(values: Array, winning: Array = [], rolling := false) -> void:
	symbols = values
	wins = winning
	var marked := {}
	for line: Array in wins:
		for index: int in line:
			marked[index] = true
	for index in 9:
		var symbol: String = symbols[index] if index < symbols.size() else ""
		var tint := Color(COLORS.get(symbol, "#68577f"))
		var lit := marked.has(index)
		var style := UI.surface(Color("#321f38") if lit else Color("#171225"), UI.GOLD if lit else tint.darkened(0.60), 12)
		style.set_border_width_all(2 if lit else 1)
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		if lit:
			style.shadow_color = Color("#edb66966")
			style.shadow_size = 5
		cards[index].add_theme_stylebox_override("panel", style)
		glyphs[index].text = ICONS.get(symbol, "◇")
		glyphs[index].add_theme_color_override("font_color", tint)
		names[index].text = symbol
	if rolling:
		for glyph in glyphs:
			glyph.pivot_offset = glyph.size * 0.5
			glyph.scale.y = 0.72
			glyph.modulate.a = 0.58
		var settling := create_tween().set_parallel()
		for glyph in glyphs:
			settling.tween_property(glyph, "scale:y", 1.0, 0.045).set_trans(Tween.TRANS_QUAD)
			settling.tween_property(glyph, "modulate:a", 1.0, 0.045)
	if glow != null:
		glow.kill()
	lines.modulate.a = 1.0
	if not wins.is_empty():
		glow = create_tween()
		glow.tween_property(lines, "modulate:a", 0.52, 0.28)
		glow.tween_property(lines, "modulate:a", 1.0, 0.33)
	lines.queue_redraw()

func _draw_lines() -> void:
	for line: Array in wins:
		var first := point(line[0]) + Vector2(CELL.x * 0.5, CELL.y * 0.19)
		var last := point(line[2]) + Vector2(CELL.x * 0.5, CELL.y * 0.19)
		lines.draw_line(first, last, Color("#f8ba5655"), 13, true)
		lines.draw_line(first, last, Color("#ffe2a8c0"), 2.5, true)
