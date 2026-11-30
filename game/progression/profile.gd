extends RefCounted

const CONFIG := preload("res://game/data/progression.json").data
const CATALOG := preload("res://game/data/legion.json").data
const VERSION := 1
const RARITY_UNLOCKS := ["", "", "sr", "ssr", "ur"]
const ODDS_ORDER := ["start", "rare", "sr", "sr_chance", "ssr", "ssr_chance", "ur", "ur_chance"]

var crystals := 0
var stage := 1
var levels: Dictionary = {}
var milestones: Array = []
var path: String
var notice := ""

func _init(save_path := "user://legion_profile.json") -> void:
	path = save_path
	if not path.is_empty():
		_load_profile()

func level(id: String) -> int:
	return int(levels.get(id, 0))

func faction_unlocked(faction: String) -> bool:
	var index: int = CATALOG.factions.find(faction)
	return index >= 0 and stage > index

func rarity_unlocked(index: int) -> bool:
	return index < 2 or level(RARITY_UNLOCKS[index]) > 0

func odds() -> Array:
	var selected := "start"
	for id in ODDS_ORDER:
		if level(id) > 0:
			selected = id
	var weights: Array = CONFIG.odds[selected]
	var total := 0
	for weight in weights:
		total += int(weight)
	if weights.size() != CONFIG.rarities.size() or total != 10000 or weights.any(func(weight): return not _integer(weight) or weight < 0):
		push_error("Invalid rarity weights for " + selected)
		return [9500, 500, 0, 0, 0]
	weights = weights.duplicate()
	for index in range(2, weights.size()):
		if not rarity_unlocked(index):
			weights[0] += int(weights[index])
			weights[index] = 0
	return weights

func requirement(id: String) -> String:
	if not CONFIG.upgrades.has(id):
		return "Unknown upgrade"
	var node: Dictionary = CONFIG.upgrades[id]
	if level(id) >= node.costs.size():
		return "Fully researched"
	var missing := PackedStringArray()
	if stage < int(node.stage):
		missing.append("Unlock Stage %d" % node.stage)
	for prerequisite: String in node.requires:
		if level(prerequisite) == 0:
			missing.append(str(CONFIG.upgrades[prerequisite].name))
	return " • ".join(missing)

func cost(id: String) -> int:
	if not CONFIG.upgrades.has(id) or level(id) >= CONFIG.upgrades[id].costs.size():
		return 0
	return int(CONFIG.upgrades[id].costs[level(id)])

func can_buy(id: String) -> bool:
	return requirement(id).is_empty() and crystals >= cost(id)

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	var previous := _snapshot()
	crystals -= cost(id)
	levels[id] = level(id) + 1
	return _commit(previous)

func grant(amount: int, unlocked_stage := 1, milestone := "") -> bool:
	if amount < 0 or unlocked_stage < 1 or unlocked_stage > CONFIG.stages.size():
		return false
	var previous := _snapshot()
	crystals += amount
	stage = maxi(stage, unlocked_stage)
	if not milestone.is_empty() and not milestone in milestones:
		milestones.append(milestone)
		crystals += 3
	return _commit(previous)

func reset() -> bool:
	var previous := _snapshot()
	_apply({"crystals": 0, "stage": 1, "levels": {}, "milestones": []})
	return _commit(previous, true)

func _snapshot() -> Dictionary:
	return {"version": VERSION, "crystals": crystals, "stage": stage, "levels": levels.duplicate(), "milestones": milestones.duplicate()}

func _apply(data: Dictionary) -> void:
	crystals = int(data.crystals)
	stage = int(data.stage)
	levels = data.levels.duplicate()
	milestones = data.milestones.duplicate()

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value))

func _read(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(file_path)) != OK:
		return {}
	var data: Variant = parser.data
	if not data is Dictionary or data.get("version") != VERSION:
		return {}
	if not _integer(data.get("crystals")) or data.crystals < 0 or data.crystals > 1000000000:
		return {}
	if not _integer(data.get("stage")) or data.stage < 1 or data.stage > CONFIG.stages.size():
		return {}
	if not data.get("levels") is Dictionary or not data.get("milestones") is Array:
		return {}
	var seen := {}
	for milestone: Variant in data.milestones:
		if not milestone is String or not milestone in _valid_milestones() or seen.has(milestone):
			return {}
		seen[milestone] = true
	for id: String in data.levels:
		if not CONFIG.upgrades.has(id) or not _integer(data.levels[id]):
			return {}
		var node: Dictionary = CONFIG.upgrades[id]
		if data.levels[id] < 1 or data.levels[id] > node.costs.size() or data.stage < node.stage:
			return {}
		for parent: String in node.requires:
			if not _integer(data.levels.get(parent)) or data.levels[parent] < 1:
				return {}
	return data

static func _valid_milestones() -> Array:
	var keys := []
	for index in range(1, CONFIG.stages.size() + 1):
		keys.append("stage_%d" % index)
	return keys

func _load_profile() -> void:
	var data := _read(path)
	if not data.is_empty():
		_apply(data)
		return
	var backup := _read(path + ".bak")
	if not backup.is_empty():
		_apply(backup)
		notice = "Recovered permanent progress from the backup."
	elif FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
		notice = "Saved progress could not be read. A fresh profile was loaded."

func _write_snapshot(target: String, data: Dictionary) -> bool:
	var file := FileAccess.open(target + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return false
	return DirAccess.rename_absolute(target + ".tmp", target) == OK

func _commit(previous: Dictionary, clear_backup := false) -> bool:
	if path.is_empty():
		return true
	# Back up the last valid state before atomically replacing the primary save.
	var current := _snapshot()
	if _write_snapshot(path + ".bak", current if clear_backup else previous) and _write_snapshot(path, current):
		notice = ""
		return true
	_apply(previous)
	notice = "Progress could not be saved. The change was cancelled."
	return false
