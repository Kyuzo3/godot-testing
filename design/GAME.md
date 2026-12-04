# Stormreach: game and code map

## The game

A third-person action roguelite. The goal is for it to play like the first stage of a horde shooter with an archer hero, so it follows that game's numbers, which are in `design/REFERENCE.md`. Names, looks and maps are our own.

- **The stage.** One open stage. The hero looks for the teleporter, opening chests on the way with gold from kills. Monsters keep spawning and get harder over time.
- **The teleporter.** Using the teleporter starts its charge and a boss fight. When it is charged and the boss is dead, using it again clears the stage. In this prototype that wins the run.

### Our names

| Ours | Role |
|---|---|
| Ranger | Archer hero |
| Strafe, Laser Glaive, Blink, Arrow Rain | Ranger skills |
| Fabricator | Second hero (builder with grenades, mines, a dome and sentries), in `heroes/engineer/` |
| Ricochet Grenades, Tripwire Mines, Ward Dome, Bolt Sentry | Fabricator skills |
| Stage 1 | The first stage |

Monster and item names are chosen by the agent that builds them, and listed in their folder.

## Code map

| Folder | What | Owner |
|---|---|---|
| `core/` | Contracts: Actor, Stats, DamageInfo, Combat, Run, Ability, Targeting, Projectile, Interactable, SpawnCard, Controls, Layers | lead |
| `hero/` | Hero movement, camera, tracking, Strafe | lead |
| `skills/` | Ranger's secondary, utility and special | skills agent |
| `enemies/` | Monsters, the boss, the Director | enemies agent |
| `level/` | Stage scenes, the teleporter | level agent |
| `items/` | Items, Inventory, chests, InteractableSpawner | items agent |
| `ui/` | HUD | items agent |
| `heroes/engineer/` | The Fabricator: hero scene, four skills, test arena | engineer agent |
| `tools/` | Scenario runner, scenario base, test arena | lead |

## Contracts in short

- **Actor** (`core/actor.gd`): the base of anything with health and a team.
  - Damage only goes through `Combat.deal(info, victim)`. That is where hits are logged, where items listen (`Combat.hit_landed`, `Combat.actor_killed`), and where monster kills pay gold and experience.
- **Stats** (`core/stats.gd`): `BaseStats` grown by level, plus modifiers from items and buffs.
  - Items call `stats.set_modifier(source, stat, flat, percent)`.
- **Ability** (`core/ability.gd`, `core/ability_def.gd`): one skill slot. It handles charges, cooldown, press, hold and release, and logs every use or refusal.
  - A skill script overrides `_activate()`, plus `is_busy()`, `_extra_refusal()`, `_on_release()` and `_tick()` when it needs them.
- **Targeting** (`core/targeting.gd`): finds who to hit.
  - Cone search, enemies near a point, line of sight, and what the crosshair is on.
- **Projectile** (`core/projectile.gd`): flying hits.
  - `launch(from, toward, damage, homing_target)`.
- **Interactable** (`core/interactable.gd`): what the interact key uses (chests, the teleporter).
  - Override `cost()`, `refusal(hero)` and `_use(hero)`.
- **SpawnCard** (`core/spawn_card.gd`): what the Director buys.
- **Run** (`core/run.gd`, autoload): run state and the signals between parts.
  - State: gold, experience and level, difficulty, objective.
  - Teleporter events: `teleporter_event_started` → `boss_spawned` → `bosses_defeated` → `teleporter_charged` → `stage_cleared`.
- **Stage** (`level/stage.gd`): navigation and markers.
  - `HeroSpawn`, plus groups `chest_spot` and `teleporter_spot`.
- **Test arena** (`tools/arena/arena_main.tscn`): the full game on a flat stage with known blocks. A scenario that relies on exact positions runs there with `play.ps1 -Scene res://tools/arena/arena_main.tscn`.
- **Scenario** (`tools/scenarios/scenario.gd`): the base for headless checks.
  - `tools/scenarios/core_chain.gd` proves the whole chain.
