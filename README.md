# RUNE LEGION

RUNE LEGION is an original landscape 2D anime fantasy roguelite RPG in development. Phase 3 adds rune-line summoning, army management, and permanent progression.

## Play

Extract the project, open `project.godot` in the standard [Godot 4 editor](https://godotengine.org/download/), and press **F5** after the art imports. Godot 4.7.2 was used for development and testing.

- **Spin** spends 100 fictional gold by default. Three identical class runes in a row, column, or diagonal make a winning line. Each line independently rolls a hero of that class. A miss still costs gold. **Auto Spin** stops at full capacity or when another spin is too expensive.
- **Army Deployment** starts with three slots. Tap an open slot to direct your next recruit, or tap a deployed hero to see their stats. Wins beyond capacity are discarded and reported.
- **Merge** consumes an identical hero at the same rank and upgrades the target. **Absorb** consumes another hero of the same class to give the selected hero Essence. **Promote** spends Essence equal to the current rank plus one to increase rank.
- **Preview Encounter** compares your army power with the wave requirement. A win grants gold and Rune Crystals. A loss costs a life and can end the run. Bosses unlock the next stage. The first boss clear of each stage grants a milestone bonus.
- **Research** spends Rune Crystals on rarity, army, and economy upgrades. New profiles start at 95% Common and 5% Rare. Higher rarities require campaign stages and earlier research. The interface shows your odds and each node's cost, effect, and prerequisites.
- **Campaign** starts a new run at an unlocked stage on Easy, Normal, or Hard. Gold, army, hero ranks, Essence, and the current wave reset. Rune Crystals, research, factions, and stage unlocks carry over. Retreating also awards a Rune Crystal.
- **Settings** can reset permanent progress after confirmation. The game automatically saves permanent rewards and purchases to `user://legion_profile.json`, validates it on startup, and can recover the last valid backup.

## Data and next phase

- [Progression configuration](game/data/progression.json) defines the campaign, difficulties, upgrade prerequisites, level costs, and rarity odds in basis points (10,000 = 100%).
- [Hero catalog](game/data/legion.json) defines the roster and stock class/rarity recruitment pools. Heroes can use a standalone `portrait_path` instead of the stock atlas. Additional roster entries reuse placeholder portraits.
- The encounter preview calls `Run.resolve_encounter(victory)`, the entry point for future combat results. Hero abilities are displayed and item slots are tracked. Executable abilities, equippable items, animated combat, and platform production exports are future work.

## Tests

From the project directory with Godot 4 on your PATH:

```sh
godot --headless --editor --import
godot --headless --script tests/phase_3_smoke.gd
godot --resolution 1600x900 --script tests/phase_3_smoke.gd
```

The rendered test can save screenshots when passed `-- --capture-dir=/absolute/path/to/existing-directory`. To check persistence across two Godot processes, use `-- --write-profile=/absolute/path/to/fresh/test.json` in the first run and `-- --read-profile=/absolute/path/to/fresh/test.json` in the second. The original Phase 2 preview remains available as `game/screens/battle_screen.tscn` and can still be exercised with `tests/phase_2_smoke.gd`.

The original fork's Fabian Bolte copyright and MIT notice are preserved in [LICENSE](LICENSE). The hero portraits and battlefield artwork are original generated placeholders. The bundled Liberation Serif font has its license alongside it.
