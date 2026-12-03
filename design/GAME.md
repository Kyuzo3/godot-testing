# Wildbound: game and code map

## The game

A top-down creature-collecting RPG. It should play like the opening of a classic handheld monster-catching game, so it follows that series' mechanics and numbers (`design/REFERENCE.md`). Creatures, people, places, art and words are our own.

The slice covers:
- **Waking up at home.** Talk to Mom.
- **The first town.** Townsfolk and signs.
- **The professor's lab.** Pick one of three starters (grass, fire, water), then the first battle with the rival.
- **The first route.** Tall grass with wild creatures, catching them, a few trainers who battle on sight, ledges, and healing at home.

## Code map

| Folder | What | Owner |
|---|---|---|
| `core/` | Autoloads (Controls, GameState, Battles, World), BattleRequest | lead |
| `data/` | Types, Species, MoveData, LearnEntry, Creature, Growth | lead (contracts) |
| `data/species/`, `data/moves/`, `data/art/` | The creatures and moves themselves, their pictures | creatures agent |
| `overworld/` | MapObject, GridWalker, Player, Npc, MapSign, Warp, GameMap | lead |
| `battle/` | The battle scene, damage, type chart, catching, experience, the battle UI | battle agent |
| `world/` | Maps, tiles, people, trainers, story events, wild encounters, the start menu | world agent |
| `ui/` | Dialog box (lead); menus that are not battle or world specific | lead |
| `tools/` | Scenario runner, scenario base, test arena | lead |

## Contracts in short

- **A map** (`overworld/game_map.gd`) is a scene with TileMapLayer children. Tile custom data:
  - `blocked`, `grass`, `ledge` (Facing + 1), `counter` (talk over it)
  - People, signs and doors are MapObject scenes on the grid. Spawns are Marker2D nodes named after the spawn.
- **The player** (`overworld/player.gd`):
  - grid steps; a tap turns; B runs; A calls the faced object's `interact()`; Start emits `menu_requested`
  - after each step it emits `stepped(cell)`: encounters, trainers' sight and story triggers listen there
- **World** (`core/world.gd`):
  - `go_to(map, spawn)` changes maps with a fade
  - `input_free()` is false while a text box, battle, menu or map change is up; menus and story scripts raise `busy_count`
- **Dialog** (`ui/dialog/dialog.gd`): `await Dialog.say(lines)` and `await Dialog.choose(question, options)`.
- **Battles** (`core/battles.gd`): `var result: Battles.Result = await Battles.start(request)`.
  - Builds `battle/battle_scene.tscn`, whose root has `run(request) -> Result`.
  - `BattleRequest.wild(creature)` and `BattleRequest.trainer(name, team, prize)`.
- **GameState** (`core/game_state.gd`): party, bag, money, story flags, names, and the heal point for losing.
- **Data:**
  - `Species` and `MoveData` resources, one `.tres` each
  - `Creature.create(species, level, rng)` makes a creature with random IVs and nature; stats follow REFERENCE §1
- **Test arena** (`tools/arena/arena_main.tscn`): a field and a room built by `tools/arena/build_arena.gd`. `tools/scenarios/core_chain.gd` proves the skeleton there.
