extends RefCounted

const Profile := preload("res://game/progression/profile.gd")
const CONFIG := Profile.CONFIG
const CATALOG := preload("res://game/data/legion.json").data
const LINES := [[0,1,2], [3,4,5], [6,7,8], [0,3,6], [1,4,7], [2,5,8], [0,4,8], [2,4,6]]

var profile: Profile
var rng := RandomNumberGenerator.new()
var army: Array[Dictionary] = []
var grid: Array = []
var gold := 0
var lives := 0
var stage := 1
var wave := 1
var difficulty := "Normal"
var active := false
var pools := {}

func _init(player: Profile) -> void:
	profile = player
	for id in CATALOG.heroes.size():
		var hero: Dictionary = CATALOG.heroes[id]
		var key := "%s:%s" % [hero["class"], hero.rarity]
		if not pools.has(key):
			pools[key] = []
		pools[key].append(id)
	start()

func start(next_stage := 1, mode := "Normal") -> bool:
	if next_stage < 1 or next_stage > profile.stage or not CONFIG.difficulties.has(mode):
		return false
	stage = next_stage
	difficulty = mode
	gold = 2000 + 250 * profile.level("gold")
	lives = int(CONFIG.difficulties[mode].lives) + profile.level("lives")
	wave = 1
	active = true
	grid = []
	army = []
	sync_capacity()
	return true

func sync_capacity() -> void:
	while army.size() < 3 + profile.level("capacity"):
		army.append({})

func spin_cost() -> int:
	return 100 - 10 * profile.level("discount")

func can_spin() -> bool:
	return active and gold >= spin_cost() and army.has({})

func roll_grid() -> Array:
	var symbols := []
	for cell in 9:
		symbols.append(CATALOG.classes[rng.randi_range(0, CATALOG.classes.size() - 1)])
	return symbols

static func winning_lines(symbols: Array) -> Array:
	var wins := []
	if symbols.size() != 9:
		return wins
	for line: Array in LINES:
		var symbol: Variant = symbols[line[0]]
		if symbol in CATALOG.classes and symbol == symbols[line[1]] and symbol == symbols[line[2]]:
			wins.append(line)
	return wins

static func rarity_for_roll(weights: Array, roll: int) -> String:
	if roll < 1 or roll > 10000:
		return ""
	for i in weights.size():
		roll -= int(weights[i])
		if roll <= 0:
			return CONFIG.rarities[i]
	return ""

func spin(symbols: Array, preferred := -1) -> Dictionary:
	if not can_spin() or symbols.size() != 9 or symbols.any(func(symbol): return not symbol in CATALOG.classes):
		return {}
	gold -= spin_cost()
	grid = symbols.duplicate()
	var wins := winning_lines(grid)
	var deployed := []
	var overflow := 0
	var weights := profile.odds()
	for line: Array in wins:
		var slot := preferred if _valid_slot(preferred) and army[preferred].is_empty() else army.find({})
		if slot < 0:
			overflow += 1
			continue
		var rarity := rarity_for_roll(weights, rng.randi_range(1, 10000))
		var pool: Array = pools["%s:%s" % [grid[line[0]], rarity]].filter(
			func(id: int): return profile.faction_unlocked(CATALOG.heroes[id].faction))
		army[slot] = {"id": pool[rng.randi_range(0, pool.size() - 1)], "rank": 1, "essence": 0}
		deployed.append(slot)
	return {"lines": wins, "deployed": deployed, "overflow": overflow}

func _valid_slot(slot: int) -> bool:
	return slot >= 0 and slot < army.size()

func max_rank() -> int:
	return 5 + profile.level("awakening")

func can_combine(source: int, target: int, absorb: bool) -> bool:
	if not active or source == target or not _valid_slot(source) or not _valid_slot(target):
		return false
	var a := army[source]
	var b := army[target]
	if a.is_empty() or b.is_empty() or int(b.rank) >= max_rank():
		return false
	if absorb:
		return CATALOG.heroes[a.id]["class"] == CATALOG.heroes[b.id]["class"]
	return a.id == b.id and a.rank == b.rank

func combine(source: int, target: int, absorb: bool) -> bool:
	if not can_combine(source, target, absorb):
		return false
	if absorb:
		army[target].essence += int(army[source].rank) + int(army[source].essence)
	else:
		army[target].rank += 1
		army[target].essence += int(army[source].essence)
	army[source] = {}
	return true

func can_promote(slot: int) -> bool:
	return active and _valid_slot(slot) and not army[slot].is_empty() and army[slot].rank < max_rank() and army[slot].essence >= army[slot].rank + 1

func promote(slot: int) -> bool:
	if not can_promote(slot):
		return false
	army[slot].essence -= int(army[slot].rank) + 1
	army[slot].rank += 1
	return true

func hero_at(slot: int) -> Dictionary:
	if not _valid_slot(slot) or army[slot].is_empty():
		return {}
	var entry := army[slot]
	var hero: Dictionary = CATALOG.heroes[entry.id].duplicate()
	hero.merge(entry)
	var factor := 1.0 + 0.25 * (int(entry.rank) - 1)
	var faction_count := 0
	for ally in army:
		if not ally.is_empty() and CATALOG.heroes[ally.id].faction == hero.faction:
			faction_count += 1
	var synergy := 1.0
	if faction_count >= 2:
		synergy += 0.08 * profile.level("synergy")
	hero.hp = roundi(float(hero.hp) * factor * synergy * (1.0 + 0.12 * profile.level("health")))
	hero.attack = roundi(float(hero.attack) * factor * synergy * (1.0 + 0.10 * profile.level("attack")))
	hero.defense = roundi(float(hero.defense) * factor * (1.0 + 0.10 * profile.level("defense")))
	hero.speed = roundi(float(hero.speed) * factor * (1.0 + 0.08 * profile.level("speed")))
	hero.critical = 3 * profile.level("critical")
	return hero

func item_capacity() -> int:
	return 2 + profile.level("items")

func army_power() -> int:
	var total := 0
	for slot in army.size():
		var hero := hero_at(slot)
		if not hero.is_empty():
			total += roundi((hero.attack * (1.0 + hero.critical / 100.0) + hero.hp / 5.0 + hero.defense + hero.speed) / 4.0)
	return total

func wave_limit() -> int:
	return int(CONFIG.stages[stage - 1].waves)

func required_power() -> int:
	var boss := 1.2 if wave == wave_limit() else 1.0
	return roundi((float(CONFIG.stages[stage - 1].power) + 28 * (wave - 1)) * float(CONFIG.difficulties[difficulty].power) * boss)

# Future combat can supply its real result to this same reward boundary.
func resolve_encounter(victory: bool) -> String:
	if not active:
		return ""
	if not victory:
		if lives > 1:
			lives -= 1
			return "The army fell back. One life lost."
		return finish_run("Defeat")
	var boss := wave == wave_limit()
	var reward_scale := float(CONFIG.difficulties[difficulty].reward)
	var reward := maxi(1, roundi((3.0 if boss else 1.0) * reward_scale)) + profile.level("crystals")
	var unlocked := mini(stage + 1, CONFIG.stages.size()) if boss else stage
	var milestone := "stage_%d" % stage if boss else ""
	if not profile.grant(reward + (2 if boss else 0), unlocked, milestone):
		return profile.notice
	gold += roundi((360.0 if boss else 220.0) * reward_scale * (1.0 + 0.20 * profile.level("reward")))
	if boss:
		active = false
		return "Boss cleared. Rewards saved%s." % (" · Stage %d available" % unlocked if unlocked > stage else "")
	wave += 1
	return "Wave cleared. Gold and Rune Crystals earned."

func finish_run(reason: String) -> String:
	if not active:
		return ""
	if not profile.grant(1 if reason == "Retreat" else 2):
		return profile.notice
	active = false
	if reason == "Defeat":
		lives = 0
	return "%s · Rune Crystals saved." % reason
