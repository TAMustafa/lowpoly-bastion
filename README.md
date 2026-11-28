# Lowpoly Bastion

A low-poly 3D tower defense game for macOS, built with **Godot 4.7** (GDScript). See [PLAN.md](PLAN.md) for the design and milestones.

## Run

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

Or open the folder in the Godot editor and press ▶.

## Test

```bash
# Unit tests (damage, map, waves, targeting, economy)
godot --headless --path . -s res://tests/run_tests.gd

# Headless balance simulation: a bot plays a full game (per-wave log + leaks by enemy type)
godot --headless --path . --fixed-fps 60 -- --autoplay --sim --difficulty=normal

# Exercise every specialization (rich bot; --spec-flip picks the other branch)
godot --headless --path . --fixed-fps 60 -- --autoplay --sim --difficulty=hard --gold=6000
```

Other debug flags (`--shot`, `--select`, `--fx-markers`, ...) are documented in `scripts/autoload/debug.gd`.

## Layout

| Path | Contents |
|---|---|
| `scripts/main.gd` | Run state and glue: waves → enemies, combat, building, selection, input |
| `scripts/game/` | Towers, enemies, combat (damage delivery), projectiles, targeting, wave director/spawner, camera, effects, world builder |
| `scripts/core/` | Pure logic: damage types, status effects, palette |
| `scripts/data/` | Balance tables (`defs.gd`) and level layouts and waves |
| `scripts/render/mesh_factory.gd` | Procedural flat-shaded low-poly meshes |
| `scripts/ui/` | HUD, tower card, shared UI style |
| `scripts/autoload/` | `Game` (gold, lives, progress), `Audio` (SFX + adaptive music), `Debug` (dev flags) |
| `tools/gen_audio.gd` | Synthesizes all sound effects and music into `assets/audio/` |
| `tests/` | Unit tests and a visual particle check |
