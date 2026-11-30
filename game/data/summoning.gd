extends RefCounted

const CATALOG := preload("res://game/data/preview.json")
const BOARD_SIZE := 9
const STARTING_GOLD := 2000
const SUMMON_COST := 100
const MAX_RANK := 5
const ODDS := {"R": 60, "SR": 30, "SSR": 9, "UR": 1}
const STATS := ["hp", "attack", "defense", "speed"]

var board: Array[Dictionary] = []
var gold := STARTING_GOLD
var rng := RandomNumberGenerator.new()
var pools := {}

func _init() -> void:
	for i in BOARD_SIZE:
		board.append({})
	for rarity in ODDS:
		pools[rarity] = []
	for id in CATALOG.data.heroes.size():
		pools[CATALOG.data.heroes[id].rarity].append(id)

static func rarity_for_roll(roll: int) -> String:
	for rarity: String in ODDS:
		roll -= ODDS[rarity]
		if roll <= 0:
			return rarity
	return ""

func summon_slot(preferred: int) -> int:
	if preferred >= 0 and board[preferred].is_empty():
		return preferred
	return board.find({})

func summon(preferred: int) -> int:
	var slot := summon_slot(preferred)
	if slot < 0 or gold < SUMMON_COST:
		return -1
	var pool: Array = pools[rarity_for_roll(rng.randi_range(1, 100))]
	board[slot] = {"id": pool[rng.randi_range(0, pool.size() - 1)], "rank": 1}
	gold -= SUMMON_COST
	return slot

func can_merge(source: int, target: int) -> bool:
	if source < 0 or target < 0 or source == target:
		return false
	var first := board[source]
	return not first.is_empty() and first.rank < MAX_RANK and first == board[target]

func merge_heroes(source: int, target: int) -> bool:
	if not can_merge(source, target):
		return false
	board[target].rank += 1
	board[source] = {}
	return true

func hero_at(slot: int) -> Dictionary:
	if slot < 0 or board[slot].is_empty():
		return {}
	var entry := board[slot]
	var hero: Dictionary = CATALOG.data.heroes[entry.id].duplicate()
	hero["rank"] = entry.rank
	for stat in STATS:
		hero[stat] = roundi(float(hero[stat]) * (1.0 + 0.25 * (entry.rank - 1)))
	return hero
