# Addon bookmarks

Open-source Godot addons worth knowing before writing a system from scratch. Nothing here is installed. When a game needs one of these systems, check this list first, then decide: take the addon, borrow ideas or code from it, or write our own.

Checked 2026-12-04 against GitHub (stars, last push, license). Recheck before installing.

## How to choose

- Prefer addons that keep their data in text files (`.tres`, `.tscn`, plain text scripts). Claude can read, edit and diff those.
- An addon must be MIT or similar, maintained in the last few months, and work on our Godot version.
- A big framework we only use a slice of is worse than 300 lines of our own code.
- Read the addon's code before adopting it. If we cannot explain how it works, we cannot debug it from the log.

## Abilities, attributes, effects (GAS-like)

| Addon | Link | Notes |
|---|---|---|
| GodotGAS | https://github.com/yulrun/godot-gas | The closest port of Unreal's GAS, in GDScript: ability system component, hierarchical tags, effects with stacking, exec calcs, cues. MIT (stated in the README; no LICENSE file). Godot 4.6+, about 120 stars, one maintainer, active in 2026-10. |
| godot-gameplay-abilities | https://github.com/OctoD/godot-gameplay-abilities | Lighter, node-based abilities. MIT, about 80 stars, last push 2026-01. |

**Decision:** we write our own small GAS-like layer when the first game needs it, and use GodotGAS as the reference to borrow from (MIT, keep its notice on borrowed code). It covers attributes with modifiers, effects as Resources, tags as `StringName`, and abilities with cost and cooldown. GodotGAS's network payload pipeline and editor dashboard are more than a fast-moving game needs. A single-maintainer dependency at the core of every game is a risk, and our own layer follows our log and tuning rules.

## AI and state machines

| Addon | Link | Notes |
|---|---|---|
| LimboAI | https://github.com/limbonaut/limboai | Behaviour trees plus state machines (`LimboHSM`), with a visual editor and debugger. C++ (GDExtension or engine module), MIT, about 3,200 stars, builds for Godot 4.7.2. The first choice for enemy AI and for player and boss states. |
| Beehave | https://github.com/bitbrain/beehave | Behaviour trees as nodes in the scene, GDScript. MIT, about 3,300 stars. Simpler, with no state machines. |

## Camera

| Addon | Link | Notes |
|---|---|---|
| Phantom Camera | https://github.com/ramokz/phantom-camera | Cinemachine-style 2D and 3D cameras: follow, framing, blends, shake. MIT, about 3,700 stars, active. Useful in every genre below. |

## Inventory

| Addon | Link | Notes |
|---|---|---|
| GLoot | https://github.com/peter-kish/gloot | Inventory with weight, grid and stack constraints, plus UI controls. MIT, about 1,000 stars. A weight-only inventory is one constraint. |
| Inventory System (Expresso Bits) | https://github.com/expressobits/inventory-system | Inventory with crafting and multiplayer support. MIT, about 740 stars, last push 2026-02. |

## Dialogue

| Addon | Link | Notes |
|---|---|---|
| Dialogue Manager | https://github.com/nathanhoad/godot_dialogue_manager | Dialogue written as plain text scripts with branches and conditions. MIT, about 4,000 stars, active. Preferred: text that Claude can write and diff. |
| Dialogic 2 | https://github.com/dialogic-godot/dialogic | A larger visual framework for characters, portraits and timelines. MIT, about 6,200 stars. Edited mostly through its editor UI. |

## Multiplayer and platform

| Addon | Link | Notes |
|---|---|---|
| netfox | https://github.com/foxssake/netfox | Rollback, lag compensation and timing on top of Godot's own multiplayer. MIT, about 1,100 stars, active. Only for real-time online co-op or PvP. |
| GodotSteam | https://codeberg.org/GodotSteam/GodotSteam | Steamworks for Godot: lobbies, achievements, P2P. Development moved to Codeberg, and the GitHub repo is archived. |

## Worlds and levels

| Addon | Link | Notes |
|---|---|---|
| Terrain3D | https://github.com/TokisanGames/Terrain3D | Large 3D terrain with sculpting and texture painting. C++, MIT, about 5,000 stars. For open worlds. |
| ProtonScatter | https://github.com/HungryProton/scatter | Scatters foliage, rocks and props over a level. MIT, about 3,000 stars. |
| SmartShape2D | https://github.com/SirRamEsq/SmartShape2D | 2D terrain shapes with textured edges. MIT, about 1,800 stars. |
| LDtk importer | https://github.com/heygleeson/godot-ldtk-importer | Imports 2D levels made in the LDtk editor. MIT. |
| YATI (Tiled importer) | https://github.com/Kiamo2/YATI | Imports Tiled maps. MIT. |

Godot's own `TileMapLayer` is enough for most 2D levels. An importer is only worth it if we design levels in LDtk or Tiled.

## Templates to learn from

| Addon | Link | Notes |
|---|---|---|
| COGITO | https://codeberg.org/Phazorknight/Cogito | First-person immersive-sim template: interaction, inventory (slot and grid), doors, save slots. MIT. A reference for first-person interaction, not a base to build a whole game on. It moved from GitHub to Codeberg. |

## Input, tests, tooling

| Addon | Link | Notes |
|---|---|---|
| G.U.I.D.E | https://github.com/godotneers/G.U.I.D.E | Input contexts, controller support and rebinding. MIT, active. |
| gdUnit4 | https://github.com/godot-gdunit-labs/gdUnit4 | Test framework, for the few tests we write. MIT, active. |
| gdtoolkit | https://github.com/Scony/godot-gdscript-toolkit | `gdlint` and `gdformat` for GDScript. MIT. |

## By game type

- **Risk of Rain 2 style** (3D third-person roguelite, co-op, stacking items): our GAS-like layer for items and procs, LimboAI, Phantom Camera, netfox and GodotSteam if co-op is online, G.U.I.D.E. The risk is many enemies on screen: keep enemy logic light and measure early.
- **Dying Light style** (first-person parkour, melee, hordes, open world): COGITO as reference, GLoot, LimboAI, Terrain3D and ProtonScatter for the world. The risk is open-world streaming and large hordes, which are Godot's weaker areas: prove both in a prototype first.
- **Mega Man X4 style** (2D action platformer): Godot's own `CharacterBody2D` and `TileMapLayer`, LimboAI state machines for the player and bosses, Phantom Camera. No GAS layer needed: weapons are simple Resources.
- **Pokémon FireRed / LeafGreen style** (top-down grid RPG, turn-based battles): Dialogue Manager, `TileMapLayer` (or LDtk), creatures and moves as Resources, our GAS-like layer for status effects. Save and load is ours to write. Its names, creatures and art are not ours to use: only the genre is.
- **Hades style** (isometric action roguelite, stacking upgrades): our GAS-like layer is the heart (upgrades as effects that stack), LimboAI, Phantom Camera, Dialogue Manager for the large amount of dialogue.
