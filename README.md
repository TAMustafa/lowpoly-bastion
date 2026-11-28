# Lowpoly Bastion

A low-poly 3D tower defense game for macOS, built with **Godot 4.7** (GDScript). See [PLAN.md](PLAN.md) for the design and milestones.

## Run

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

Or open the folder in the Godot editor and press ▶.

### Desktop launcher

```bash
tools/make_launcher.sh            # puts "Lowpoly Bastion.app" on the Desktop (or pass a folder)
```

The launcher starts the game from this folder with `/Applications/Godot.app`; rerun the script if either moves. The icon is rendered from the game's own models with `godot --path . -s res://tools/make_icon.gd`.

## Test

```bash
# Unit tests (damage, map, waves, targeting, economy)
godot --headless --path . -s res://tests/run_tests.gd

# Headless balance simulation: a bot plays a full game (per-wave log + leaks by enemy type)
godot --headless --path . --fixed-fps 60 -- --autoplay --sim --difficulty=normal

# Exercise every specialization (rich bot; --spec-flip picks the other branch)
godot --headless --path . --fixed-fps 60 -- --autoplay --sim --difficulty=hard --gold=6000

# Other modes: --mode=endless | maze | sandbox (--level indexes that mode's maps); challenges too
godot --headless --path . --fixed-fps 60 -- --autoplay --sim --mode=maze --level=0
godot --headless --path . --fixed-fps 60 -- --autoplay --sim --level=2 --challenges=tier2,haste
```

## Modes

| Mode | What it is |
|---|---|
| Campaign | 9 maps over 3 biomes; win to unlock the next, stars unlock abilities |
| Endless | Unbounded waves on any unlocked map, boss every 10th wave, best wave saved per map and difficulty |
| Labyrinth | 3 open-field maps with no road: towers are walls, enemies take the shortest route (a placement can never fully block it) |
| Sandbox | Unlimited gold, no lives lost, spawn any enemy at any wave strength |

Challenge modifiers (No Frills, Haste, Limited Arsenal, Fog of War) can be added to Campaign, Endless and Labyrinth runs; winning with one earns that map's medal.

Other debug flags (`--shot`, `--select`, `--fx-markers`, ...) are documented in `scripts/autoload/debug.gd`.

## Layout

| Path | Contents |
|---|---|
| `scripts/main.gd` | Run state and glue: waves → enemies, combat, building, selection, input |
| `scripts/game/` | Towers, enemies, combat (damage delivery), projectiles, targeting, wave director/spawner, camera, effects, world builder |
| `scripts/core/` | Pure logic: damage types, status effects, palette |
| `scripts/data/` | Balance tables (`defs.gd`) and level layouts and waves |
| `scripts/render/mesh_factory.gd` | Procedural flat-shaded low-poly meshes |
| `scripts/ui/` | HUD, main menu (modes, map cards, difficulty/challenge setup), build cards, tower card, shared UI style |
| `scripts/autoload/` | `Game` (gold, lives, progress), `Audio` (SFX + adaptive music), `Debug` (dev flags) |
| `tools/gen_audio.gd` | Synthesizes all sound effects and music into `assets/audio/` |
| `tests/` | Unit tests and a visual particle check |
