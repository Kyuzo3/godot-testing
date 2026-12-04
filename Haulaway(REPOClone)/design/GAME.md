# Haulaway: game and code map

## The game

A first-person physics extraction game, played solo. It should play like one level of a co-op horror hauling game, so it follows that game's mechanics and numbers (`design/REFERENCE.md`). Names, looks and the level are our own.

- **The level.** The truck parks outside a dark building. Inside are fragile valuables. Every knock costs value, and a valuable at 0 breaks.
- **The grab beam.** Hold left mouse to hold an item in front of you:
  - the wheel moves it nearer or farther
  - R and the mouse turn it
  - letting go keeps its speed, which is how you throw
  - heavy items are slow and swing
- **Extraction.** Press a point's button to activate it. It takes a share of the quota as its goal. Loot inside the zone, held or dropped, counts. When the goal is met it takes the loot after a short countdown. Only one point runs at a time.
- **Leaving.** When every point is done, go back to the truck and pull the lever.
- **Monsters.** They hunt by sound (footsteps, knocks, breaks) and sight. Thrown items hurt them. Dying ends the level.

## Code map

| Folder | What | Owner |
|---|---|---|
| `core/` | Autoloads (Controls, Hearing, Haul); Health, Grabbable, Valuable, ImpactRules, LevelRules, Level, ValuableSpot, Layers, Log | lead |
| `player/` | Player movement, stamina, crouch, the grab beam, discovering valuables, interact | lead |
| `extraction/` | Extraction points, the truck | lead |
| `monsters/` | Monsters, their director | monsters agent |
| `level/` | The level scene, its rooms, doors, lights, spots | level agent |
| `loot/` | Valuable scenes, the valuable spawner, the cart | loot agent |
| `ui/` | HUD, map, end screens | loot agent |
| `tools/` | Scenario runner, scenario base, test arena | lead |

## Contracts in short

- **Hearing** (`core/hearing.gd`, autoload): every sound monsters can hear goes through `Hearing.make(position, radius, source, reason)`; monsters listen to `Hearing.made`.
- **Health** (`core/health.gd`): a child node named `Health` on the player and monsters.
  - `hurt(amount, source, reason)`; signals `hurt_taken`, `died`.
  - `Health.of(body)` finds it from a collider.
- **Grabbable** (`core/grabbable.gd`): a RigidBody3D on layer `item` that the beam can hold.
  - It measures knocks and calls `_on_impact(speed_change, other)`.
  - A hard knock hurts what it hits (ImpactRules `hurt_*`).
- **Valuable** (`core/valuable.gd`): a Grabbable with `base_value`, `size` and `value()`.
  - Knocks cost a share of the base value (`core/impact_rules.tres`) and make noise; at 0 it breaks.
  - It registers with Haul. `discover()` is called by the player's view.
- **Haul** (`core/haul.gd`, autoload): level state and signals.
  - `start_level`, `request_activation`, `complete_extraction`, `leave_refusal`, `win`, `lose`.
  - Signals for discovered, damaged and destroyed valuables, extraction, won and lost.
- **Level** (`core/level.gd`): the level scene's root, holding:
  - `rules: LevelRules`, a `NavigationRegion3D` and a `Truck` (with `PlayerSpawn`)
  - `ExtractionPoint`s, `ValuableSpot` markers and `monster_spot` markers
- **Player** (`player/player.gd`):
  - `health`, `beam` (GrabBeam), `crouching`, `sprinting`
  - `eye_position()`, `look_toward(point)`, `interact()`
  - Anything with `interact(by)` in the collider or its parents can be used with E.
- **Main** (`main.gd`): instances `level_scene`, puts the player in the truck, starts Haul.
- **Test arena** (`tools/arena/arena_main.tscn`): a flat room with the truck, two extraction points, test vases, a crate and a target dummy. `tools/scenarios/core_chain.gd` proves the chain there.
