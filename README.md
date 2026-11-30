# RUNE LEGION

RUNE LEGION is an original 2D anime fantasy RPG in development. Phase 2 adds summoning, merging, and hero statistics to the nine-slot board and illustrated battlefield.

## Play

Open `project.godot` in the standard [Godot 4 editor](https://godotengine.org/download/) and press **F5** after the artwork imports.

- Start each session with an empty 3×3 board and 2,000 fictional gold. Click or tap an empty slot to choose where the next hero goes. Summoning defaults to the first empty slot.
- **Summon** costs 100 gold and reveals a rank 1 hero. Each summon independently rolls a rarity, then picks a hero uniformly within that rarity.
- **Auto Summon** reveals heroes one at a time. Toggle it off at any time. It stops when the board fills or the remaining gold cannot pay for another summon.
- To merge, select a hero, press **Merge**, then choose a highlighted copy of the same hero at the same rank. The copy you choose gains one rank and the original slot becomes empty. Merging is free and caps at rank 5.
- Select any deployed hero to see its HP, attack, defense, and speed. Each rank above 1 adds 25% of the hero's base stats. **Heroes** lists the full roster.

| Rarity | Summon chance |
| --- | ---: |
| R | 60% |
| SR | 30% |
| SSR | 9% |
| UR | 1% |

The preview resets when closed. Battle shows encounter feedback. Combat, saving, and platform exports are scheduled for later phases.

## Smoke tests

Run from the project folder with Godot 4 on your PATH.

```sh
godot --headless --editor --import
godot --headless --script tests/phase_2_smoke.gd
godot --resolution 1280x720 --script tests/phase_2_smoke.gd
```

The rendered test can save a screenshot of its gameplay sequence when run with `-- --capture=/absolute/path/gameplay.png`. The test checks the summoning odds, economy, auto-summon stops, merge rules, statistics, layout, and mouse and simulated touchscreen input. The project uses a 1920×1080 landscape reference size and the Godot Compatibility renderer.

The original fork's Fabian Bolte copyright and MIT notice are preserved in [LICENSE](LICENSE). The hero portraits and battlefield artwork are original generated placeholders. The bundled Liberation Serif font has its license alongside it.
