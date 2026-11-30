extends Control

signal purchase(id: String)

const UI := preload("res://game/components/ui_kit.gd")
const Profile := preload("res://game/progression/profile.gd")
const CONFIG := Profile.CONFIG
const CARD := Vector2(222, 104)
const ROW_HEIGHT := 267
const BRANCH_COLORS := [Color("#d2b6fd"), Color("#8fd2ba"), Color("#e7be7c")]
const POSITIONS := {
	"rare": [0, 0], "sr": [1, 0], "sr_chance": [2, 0], "ssr": [3, 0], "ssr_chance": [4, 0], "ur": [5, 0], "ur_chance": [6, 0],
	"capacity": [0, .5], "attack": [1, 0], "health": [1, 1], "critical": [2, 0], "speed": [3, 0], "defense": [2, 1], "synergy": [3, 1], "awakening": [4, 0],
	"gold": [0, .5], "reward": [1, 0], "discount": [1, 1], "lives": [2, 0], "crystals": [3, 0], "items": [2, 1]
}

var profile: Profile
var detail: Label
var buy_button: Button
var picked := "rare"

func _ready() -> void:
	var row := 0
	for branch: String in CONFIG.branches:
		var title := UI.label(branch, 29, BRANCH_COLORS[row], true)
		title.position = Vector2(5, row * ROW_HEIGHT)
		add_child(title)
		for id: String in CONFIG.branches[branch]:
			_add_node(id, row)
		row += 1
	var inspector := Panel.new()
	inspector.add_theme_stylebox_override("panel", UI.surface(Color("#211931"), UI.LINE))
	UI.place(self, inspector, 0, 0, 0, 0, 1265, 400, 1755, 792)
	detail = UI.label("", 23)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI.place(inspector, detail, 0, 0, 1, 1, 23, 21, -22, -90)
	buy_button = UI.button("Purchase", "gold")
	buy_button.pressed.connect(func(): purchase.emit(picked))
	UI.place(inspector, buy_button, 0, 1, 1, 1, 22, -80, -22, -20)
	_pick(picked)

func _point(id: String, row: int) -> Vector2:
	var location: Array = POSITIONS[id]
	return Vector2(5 + 251 * float(location[0]), 40 + row * ROW_HEIGHT + 112 * float(location[1]))

func _add_node(id: String, row: int) -> void:
	var node: Dictionary = CONFIG.upgrades[id]
	var requirement := profile.requirement(id)
	var owned := profile.level(id)
	var blocked := not requirement.is_empty() and profile.cost(id) != 0
	var button := UI.button("", "navigation")
	var tint: Color = BRANCH_COLORS[row]
	var stroke := UI.LINE if blocked else tint.darkened(.38)
	for state in ["normal", "hover", "pressed"]:
		var fill := Color("#171322") if blocked else Color("#30213d")
		if state != "normal":
			fill = fill.lightened(.12)
		button.add_theme_stylebox_override(state, UI.surface(fill, stroke, 11))
	var point := _point(id, row)
	UI.place(self, button, 0, 0, 0, 0, point.x, point.y, point.x + CARD.x, point.y + CARD.y)
	var state_text := "Locked" if blocked else ("%d ◆" % profile.cost(id) if profile.cost(id) else "Max level")
	var icon := UI.label(node.icon, 29, tint if not blocked else UI.MUTED)
	UI.place(button, icon, 0, 0, 1, 0, 12, 4, -10, 42)
	var name_label := UI.label(node.name, 17, UI.IVORY if not blocked else UI.MUTED)
	UI.place(button, name_label, 0, 0, 1, 0, 12, 43, -7, 74)
	var footer := UI.label("%d/%d     %s" % [owned, node.costs.size(), state_text], 16, tint if not blocked else UI.MUTED)
	UI.place(button, footer, 0, 0, 1, 0, 12, 77, -8, 103)
	button.pressed.connect(_pick.bind(id))

func _pick(id: String) -> void:
	picked = id
	var node: Dictionary = CONFIG.upgrades[id]
	var requirements := PackedStringArray()
	if node.stage > 1:
		requirements.append("Stage %d" % node.stage)
	for parent: String in node.requires:
		requirements.append(CONFIG.upgrades[parent].name)
	var text := "%s   ·   Level %d/%d\n\n%s" % [node.name, profile.level(id), node.costs.size(), node.benefit]
	if not requirements.is_empty():
		text += "\n\nRequires " + "  /  ".join(requirements)
	if Profile.ODDS_ORDER.has(id):
		var weights: Array = CONFIG.odds[id]
		var chances := PackedStringArray()
		for index in weights.size():
			var chance := ("%.2f" % (float(weights[index]) / 100)).rstrip("0").rstrip(".")
			chances.append("%s %s%%" % [CONFIG.rarities[index], chance])
		text += "\n\nOdds at this upgrade\n" + "   ".join(chances)
	detail.text = text
	buy_button.text = "%s   ·   %d ◆" % ["Purchase" if profile.can_buy(id) else "Insufficient Crystals", profile.cost(id)]
	if not profile.requirement(id).is_empty():
		buy_button.text = "Locked" if profile.cost(id) else "Fully Researched"
	buy_button.disabled = not profile.can_buy(id)

func _draw() -> void:
	var row := 0
	for branch: String in CONFIG.branches:
		for id: String in CONFIG.branches[branch]:
			for parent: String in CONFIG.upgrades[id].requires:
				var start := _point(parent, row) + Vector2(CARD.x, CARD.y * .5)
				var end := _point(id, row) + Vector2(0, CARD.y * .5)
				var tint: Color = BRANCH_COLORS[row] if profile.level(parent) else Color("#65516f")
				var middle := Vector2((start.x + end.x) * .5, start.y)
				# Links that skip a column travel through the gutter below the cards.
				if end.x - start.x > 180:
					var gutter := row * ROW_HEIGHT + 151.0 if start.y < row * ROW_HEIGHT + 140 else row * ROW_HEIGHT + 265.0
					draw_polyline(PackedVector2Array([start, start + Vector2(9, 0),
						Vector2(start.x + 9, gutter), Vector2(end.x - 9, gutter),
						end - Vector2(9, 0), end]), tint, 2.0, true)
				else:
					draw_polyline(PackedVector2Array([start, middle, Vector2(middle.x, end.y), end]), tint, 2.0, true)
		row += 1
