# Tower Defense for macOS: Build Plan

Working title: **Lowpoly Bastion** (placeholder). It is an original game: its own towers, enemies, maps and art. Nothing is copied from an existing title.

---

## 1. What the research says makes tower defense fun

| Principle | What it means for this game |
|---|---|
| **Placement must matter** | The core puzzle is *where* you build. Maps get chokepoints, high ground with a range bonus, and paths that loop back so one tower can cover two lanes. |
| **Waves must force adaptation** | New enemy types counter the strategy that worked a wave ago: armored units, fast swarms, flyers, healers, shielded units, splitters. |
| **Readable board, low cognitive load** | Each enemy role has a distinct silhouette and color. Range rings, a preview of the next wave, and clear tooltips. |
| **Strategy *and* mayhem** | Calm build phases between waves, then explosive, juicy combat: particles, screen shake, damage numbers. |
| **Economy is a real decision** | Spend now, save for an upgrade, or call the next wave early for bonus gold (risk versus reward). |
| **Deep upgrades** | Every tower has 3 tiers, then a choice between 2 specializations, so builds differ from run to run. |
| **Replayability** | Star ratings, difficulty levels, challenge modifiers, and an endless mode with a leaderboard. |

---

## 2. Tech stack (decision needed)

Your iMac: **Apple M4 Pro, macOS 27.2, Xcode 27 / Swift 6.4, Metal 4, 4K display**. **Godot 4.7.2 stable** (updated) and Blender are also installed.

### Recommended (updated): Godot 4.7 + GDScript, exported as a native Apple-silicon macOS `.app`
- A full game engine: animation import, GPU particles, a UI theme system, navigation and audio buses come built in. That's a lot less for me to write by hand.
- **Imports `.glb` models natively**, including rigged walk, attack and death animations. That's the format the Meshy pipeline produces (see §2a).
- You get an editor you can open to tweak maps, colors or balance yourself.
- I can still work headlessly: `godot --headless` runs scripted unit tests and the balance simulator, and `--export-release` builds the `.app`. I'll use screenshots of the running game to check visuals.
- To do first: install the 4.7.2 export templates. The folder exists but no templates are installed yet; it's one click in the editor.

### Alternative: Swift + RealityKit + SwiftUI
- The most "Apple-native" option, with everything buildable through `xcodebuild`.
- But animation, particles and UI all need much more custom code. Rigged GLB models would have to be converted to USDZ.

> Now that a stable Godot is installed and AI-generated models are on the table, I recommend **Godot 4.7**.

## 2a. 3D model pipeline (Meshy + procedural)

The "meshi" you saw is the **Meshy** plugin. It's from Meshy (partner-verified in the Anthropic directory) and isn't installed yet. It generates 3D models from text or images, retopologizes them to low-poly, textures them, and **rigs and animates characters**. It exports GLB, FBX, OBJ and USDZ.

| Asset group | Source | Why |
|---|---|---|
| Enemies (10) and bosses (3) | **Meshy**: text → low-poly mesh → auto-rig → walk/death animations | Animated characters are the hardest thing to build in code, and this is where Meshy helps most |
| Signature tower tops, the hero and props (trees, rocks, crystals) | **Meshy**: low-poly mesh with a target polycount | Gives the models more charm and detail |
| Terrain, paths, tiles, tower bases, projectiles, effects | **Procedural or hand-built in Godot** | Needs to snap exactly to the grid, costs nothing, and is easy to tweak |

**Keeping the style consistent:** every prompt uses one shared template, "*low poly, flat shaded, faceted, stylized, [biome palette], game asset*". The models are generated untextured, or with flat vertex colors.
A **Blender batch script** then:
- normalizes scale, origin and facing direction
- flattens normals (faceted look)
- remaps colors to our palette
- caps the polygon count
- writes `.glb` files into `assets/models/`

After that, I render a turntable preview of each model so you can approve it.

**Cost:** Meshy bills prepaid API credits. In the current docs, a low-poly untextured mesh costs about **5 credits**, texturing about 10 more, and rigging/animation is billed separately. The roughly 40 models this plan needs should come to a few hundred credits. I'll pin the model version so prices don't change underneath us, and confirm the total with you before generating anything.
**Fallback:** if a model doesn't come out well, I build that one procedurally instead. The game never depends on Meshy to work.

---

## 3. Core gameplay

### Map & building
- 3D grid board on a low-poly diorama island, viewed through an orbit/zoom/pan camera (keyboard, mouse, trackpad).
- **Path maps** (fixed roads, with build tiles beside them) for the campaign.
- **Maze maps** (an open field where your towers *are* the walls, using A* pathfinding and never allowing a full block) for a later "Labyrinth" mode.
- A ghost preview with a range ring while placing. Invalid tiles show red.
- High-ground tiles give +15% range. Some tiles hold rocks or trees you can clear for gold.

### Towers (6 base types, 3 tiers each plus a tier-4 choice between 2 specializations)
| Tower | Role | Damage type | Tier-4 specializations |
|---|---|---|---|
| **Bolt Tower** | Cheap, fast single target | Physical | *Gatling* (fire rate) / *Sniper* (huge range, crits) |
| **Cannon** | Splash damage | Explosive | *Mortar* (long range, area of effect) / *Cluster* (bomblets) |
| **Frost Spire** | Slow / control | Ice | *Glacier* (freeze in place) / *Shatter* (bonus damage vs. slowed enemies) |
| **Arcane Obelisk** | Ignores armor | Magic | *Chain Lightning* / *Disintegrate beam* |
| **Flame Brazier** | Damage over time, short range | Fire | *Inferno* (ramping beam) / *Napalm* (burning ground) |
| **Gold Mine / Banner** | Support | — | *Treasury* (income) / *War Banner* (buffs nearby towers) |

- **Targeting modes** per tower: First, Last, Strongest, Weakest, Closest, Flying-first.
- **Sell** for 70% of the gold invested (100% during the same build phase, so mistakes can be undone).

### Enemies (10 types plus bosses)
Grunt (baseline), Runner (fast, fragile), Brute (armored, so Magic counters it), Swarmlings (many and tiny, so splash counters them), Shieldbearer (magic shield, so Physical counters it), Healer (heals allies), Splitter (splits on death), Flyer (ignores the path and is immune to ground splash), Burrower (hides underground for a while), Ghost (immune to Physical while phased).
**Bosses** every 10 waves, each with a mechanic: summoning, shielding nearby enemies, or stunning towers.

**Damage model:** each enemy has HP plus Armor (reduces Physical/Explosive) and Magic Resist. A type chart gives ×0.5 / ×1 / ×1.5 multipliers. Status effects: slow, freeze, burn, shock, armor shred.

### Economy & pacing
- Starting gold per map, a bounty per kill, and a bonus for clearing a wave.
- **Call the next wave early** to get bonus gold scaled by the time remaining. This is optional risk.
- Optional **interest** modifier: +X% of banked gold per wave, capped, used on certain maps and modes.
- **Lives:** leaking enemies cost lives (bosses cost more). At 0 lives you lose.

### Active abilities (cooldown-based, unlocked through the campaign)
- **Meteor Strike** (area-of-effect damage), **Time Freeze** (stops all enemies for 3 seconds), **Reinforcements** (temporary soldiers block the path).

---

## 4. Difficulty, modes & replayability

| Difficulty | Enemy HP | Starting gold | Lives | Extras |
|---|---|---|---|---|
| Casual | ×0.7 | ×1.3 | 30 | Rewind wave allowed |
| Normal | ×1.0 | ×1.0 | 20 | — |
| Hard | ×1.35 | ×0.9 | 10 | Faster enemies |
| Nightmare | ×1.8 | ×0.8 | 1 | No selling refunds, elite variants |

- **Campaign:** 9 maps across 3 low-poly biomes (Meadow, Desert Canyon, Frozen Peaks). Each map has 1–3 stars based on lives kept.
- **Endless mode:** procedurally scaled waves and a local high-score table per map.
- **Challenge modifiers** (mix and match): "No upgrades past tier 2", "Double-speed enemies", "Only 3 tower types", "Fog of war (no wave preview)".
- **Sandbox:** unlimited gold and a wave spawner, for experimenting.
- **Meta-progression:** stars unlock tower specializations and abilities. Progress auto-saves.

---

## 5. UX & "modern game" features
- Main menu, level select on a 3D world map, pause menu, victory/defeat screens with stats (damage per tower, gold earned).
- HUD: gold, lives, wave X/Y, a **next-wave preview** with enemy icons, a speed toggle (1× / 2× / 3×), pause.
- Hotkeys: 1–6 build, U upgrade, S sell, T cycle targeting, Space start/call wave, Esc pause, F fast-forward.
- Tooltips with exact stats and the upgrade difference ("+12 dmg, +8% range").
- An interactive tutorial on the first map, plus an "enemy almanac" that unlocks on first sight.
- Juice: muzzle flashes, projectile trails, hit sparks, death puffs, gold "+5" popups, subtle camera shake, tower build "pop" animation.
- Audio: procedurally synthesized SFX (AVAudioEngine), plus simple adaptive background music that gets more intense in boss waves.

### Settings
- **Graphics:** quality preset (Low/Med/High/Ultra), shadows, anti-aliasing, particle density, frame cap (60/120/unlimited), windowed/fullscreen, resolution scale.
- **Audio:** master / music / SFX volume.
- **Gameplay:** default game speed, auto-start waves, show damage numbers, health bars (always / damaged / never), edge-scroll on/off, camera sensitivity, invert zoom.
- **Accessibility:** colorblind-safe palette, larger UI text, reduced screen shake and flashes.

---

## 6. Visual style
- **Flat-shaded low-poly**: faceted meshes with no textures, colors from a shared, hand-tuned palette per biome.
- Warm directional sun with soft shadows, ambient sky light, and a slight fog for depth.
- Water planes, swaying low-poly trees, drifting clouds, so the diorama feels alive.
- Towers visibly change shape at each tier (taller, more parts, glowing crystals), so you can read the board at a glance.

---

## 7. Architecture

> The tree below is laid out for Swift. With Godot, the same modules become folders of scenes (`.tscn`) and GDScript files, with autoloads for GameState, Economy, Audio and Save. Unit tests run headless with GUT.

```
LowpolyBastion/
  App/            SwiftUI app entry, window, scene routing (menu ↔ game)
  UI/             Menus, HUD, settings, level select, tooltips
  Game/
    Core/         GameState, GameLoop (fixed timestep, speed multiplier), Events
    Map/          Grid, tile types, path definitions, A* (maze mode)
    Towers/       TowerDefinition (data), targeting, projectiles, upgrades
    Enemies/      EnemyDefinition (data), movement, status effects, bosses
    Waves/        Wave scripts per map, endless generator, difficulty scaling
    Economy/      Gold, bounties, interest, early-call bonus
    Abilities/    Meteor, Freeze, Reinforcements
  Render/
    MeshFactory/  Procedural low-poly meshes (towers, enemies, terrain, props)
    Effects/      Particles, popups, screen shake
    Camera/       Orbit/pan/zoom controller
  Audio/          Synth SFX, music layers
  Data/           Map + wave definitions (JSON), balance tables
  Persistence/    Save game, settings, stats
Tests/            Unit tests: damage math, economy, pathfinding, wave scaling
```
- **Game logic is kept separate from rendering**, so balance and rules can be unit-tested without the 3D view.
- **Data-driven balance**: towers, enemies and waves live in JSON/tables, which makes tuning easy.

---

## 8. Milestones (each ends with a playable build I verify)

**Status (2026-11-28):** M0 ✅, M1 ✅ (plus sound/music and the floating tower card), M2 ✅ — 6 towers × 3 tiers + 12 specializations, 10 enemy types, status effects, 12-wave Meadow campaign. M3 ✅ — 3D portraits, wave banners, enemy chips, wave progress, stacked toasts, enemy inspector, damage numbers, trails, low-lives warning, help overlay, auto-pause, camera shortcuts, animated end screen with damage chart. Meshy skipped (paid API; procedural models kept). M4 ✅ — 9-map campaign over 3 biomes (Meadows, Desert Canyon, Frozen Peaks) with unlocks and per-map stars, seeded wave generator, 3 bosses (Warlord summons, Colossus shield aura, Frost Wyrm stuns towers) with a boss health bar, abilities (Meteor 7, Time Freeze 8, Barricade 9) unlocked by stars, level select, Next Map. M5 ✅ — difficulty rebalance (steeper HP growth, faster enemies, Elite variants, the tower-disabling Sapper, boss enrage), redesigned tiles, build-tile overlay and tower cards, new main menu with map thumbnails; Endless (best wave per map), 4 challenge modifiers with medals, Sandbox spawner, Labyrinth mode (3 open-field maps, towers are walls, BFS rerouting, never fully blockable). Casual's "rewind wave" was not built. Next: M6 (settings, accessibility, tutorial, almanac).

| # | Milestone | Done when |
|---|---|---|
| **M0** | Project skeleton | Xcode project builds from the command line, a window opens with a low-poly test island and a working camera |
| **M1** | Core loop (vertical slice) | 1 map, 2 towers, 3 enemies, gold, lives, 10 waves, win/lose |
| **M2** | Full tower & enemy roster | All 6 towers with tiers/specializations, all enemies, damage types, targeting modes |
| **M3** | UI & game feel | Full HUD, menus, tooltips, hotkeys, speed controls, particles, popups, SFX |
| **M4** | Content | 9 campaign maps over 3 biomes, bosses, star ratings, abilities, save/progression |
| **M5** | Difficulty & modes | 4 difficulties, endless, challenges, sandbox, maze mode |
| **M6** | Settings & polish | Full settings menu, accessibility, tutorial, almanac, music, performance pass |
| **M7** | Balance & ship | Automated balance simulations (headless "bot" runs every map), bug pass, final signed `.app` in /Applications |

M1 is the first point where you can play it. I'd stop there for your feedback before scaling up.

---

## 9. Skills & tools I'll use

No game-dev-specific skills were found in your skill catalog, but these available tools help directly:
- **`run` skill**: launches the app and takes screenshots so I can visually check each milestone.
- **Computer-use**: interacts with the running macOS game window (click to place towers, play a wave) for real end-to-end checks.
- **`code-review` / `simplify` skills**: review passes at each milestone to catch bugs and keep the code clean.
- **`skill-creator`**: I'll create a small project skill, "build-and-run Lowpoly Bastion", so every future session builds, tests and launches the game the same way.
- **Xcode CLI tools** (`xcodebuild`, XCTest) for builds and automated tests, including the headless balance simulator.
- **Meshy plugin** (to install): AI generation of low-poly enemies, bosses and props, plus rigging and animation (§2a).
- **Blender** (scriptable, headless): batch post-processing of Meshy models (scale, flat shading, palette, polygon cap) and turntable previews for approval.

---

## 10. Questions for you
1. **Engine:** Godot 4.7 (now recommended) or Swift + RealityKit?
1b. **Meshy:** install the plugin and use a Meshy API key (paid credits) for enemies and props, or keep everything procedural?
2. **Scope:** go milestone by milestone with a check-in after M1, or build straight through?
3. **Theme:** the plan assumes a fantasy-medieval look (crystals, cannons, frost). Would you prefer sci-fi, toy-like, or something else?
4. **Input:** mouse and keyboard only, or also game-controller support?
