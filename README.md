# RUNE LEGION

RUNE LEGION is an original 2D anime fantasy RPG in development. Phase 1 is a Godot 4 interface preview with a nine-slot hero board and an illustrated battlefield. The preview uses sample heroes, stage and wave values, and fictional gold.

## Preview on Windows

1. Download and extract the standard [Godot 4 Windows editor](https://godotengine.org/download/windows/).
2. Extract the RUNE LEGION project ZIP, or check out the development branch if you have the repository locally.
3. Open Godot. In the Project Manager, click **Import**, browse to the extracted project's `project.godot`, and open it.
4. Press **F5** or click **Run Project**. The first launch may take a moment while Godot imports the artwork.

Click any slot to select it. **Summon** puts a sample hero on the board, and **Auto Summon** fills remaining slots until the board is full. The bottom buttons open the roster, upgrade preview, and settings. **Battle** shows encounter feedback. The preview resets when the game closes.

## Project layout

- `game/screens/` owns the battlefield screen and preview interactions.
- `game/components/` contains the shared UI styles and reusable hero card.
- `game/data/preview.json` defines the sample encounter, roster, and starting board. A negative board entry is an empty slot. Each hero can use an individual `portrait_path` such as `res://assets/art/new_hero.webp` in place of an index into the placeholder atlas.
- `assets/` contains original generated placeholder art and the bundled Liberation Serif font, with its license alongside it.
- `tests/phase_1_smoke.gd` exercises layout, board controls, mouse and touch input, navigation, and battle feedback.

## Smoke test

Run from the project folder after Godot imports the assets. Use the path to your Godot editor executable in place of `godot` if it is outside your PATH.

```sh
godot --headless --editor --import
godot --headless --script tests/phase_1_smoke.gd
godot --resolution 1280x720 --script tests/phase_1_smoke.gd
```

The project uses a 1920 × 1080 landscape reference size and the Godot Compatibility renderer. Android device testing and platform export packages are future work. Merging, combat, upgrade effects, economy, and save data are also outside this preview.

The original fork's Fabian Bolte copyright and MIT notice are preserved in [LICENSE](LICENSE). The original slot demo and its assets remain in the Git history. The Phase 1 hero and battlefield artwork was generated for this prototype.
