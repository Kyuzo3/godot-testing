# Haulaway — Reference Mechanics (from R.E.P.O., semiwork 2025)

The numbers and rules Haulaway's single-player Level 1 is built from. Cite sections as §N.n.

## §0 Conventions and sources

- **[S: Page]** means sourced from the R.E.P.O. Fandom wiki, `https://repo-2025horror.fandom.com/wiki/<Page>` (raw wikitext, read 2026-12-04). Several wiki figures cite the v0.3.2 decompiled source. The live game is v0.5.x, so small drifts are possible.
- **[S2: site]** means sourced from a third-party site. Lower trust.
- **[E]** means estimated. These are designer guesses from gameplay feel, not sourced. Tune them in playtests.
- **Units.** R.E.P.O. is Unity, so 1 wiki "unit" = 1 m. The wiki says "15 units is roughly the length of a room" [S: Valuables]. A module tile is ~15 m.
- **Terminology.**
  - "Level N" means run level N (the 1st level, 2nd level, ...).
  - Module "tiers" 1–3 are a separate thing (see §5).
  - Original names are used here only for reference. Haulaway uses its own names.

---

## §1 Player (the "Semibot")

### §1.1 Health
- **Max health is 100** [S: Semibot].
- Health Upgrade: +20 per upgrade [S: Upgrades]. Not in the demo.
- Health packs restore 25, 50 or 100 [S: Health Pack]. Optional for the demo.

### §1.2 Stamina ("energy")
- **Max stamina is 40** [S: Semibot].
- Stamina Upgrade: +10 per upgrade [S: Upgrades].
- **Drain.** Sprint drains stamina per second. The drain scales with acceleration, so no stamina is spent before you reach full sprint speed [S: Versions].
  - A Sprint Speed upgrade adds +1/s of drain [S: Upgrades], which means the base drain is a small integer per second.
  - **Base drain: 4/s [E]**, which gives about 10 s of sprint from full.
- **Regen.** No regen while sprinting [E].
  - After a ~1 s delay, regen is **~8/s standing [E]**.
  - Walking gives about half that rate [E]. Crouching while still gives more [E].
  - The Crouch Rest upgrade adds +1/s, or +0.5/s while moving [S: Upgrades], so crouch-resting is a real mechanic.
- **At 0 stamina** you cannot sprint until regen passes ~20% [E].

### §1.3 Movement speeds
All values here are **[E]**. Vanilla constants are unpublished.

| Mode | Speed | Notes |
|---|---|---|
| Walk | 3.0 m/s | Small noise bubble per step (§9.1) |
| Sprint | 5.5 m/s | Big noise bubble per step. Sprint Speed upgrade gives +20% [S: Upgrades] |
| Crouch | 1.5 m/s | **Silent** [S: Monsters] |
| Crawl | 1.0 m/s | Automatic when you are crouched under low geometry (tables, beds) [S: Semibot] |

- **Sprint + crouch = roll/slide.** This is a dive in the move direction that goes under tables [S: Semibot]. Give it ~1 s of momentum [E].
- **Jump.**
  - Height ~1.0 m [E].
  - Landing from a jump makes a **"GIANT" noise bubble** [S: Monsters]. Jumping is the loudest normal action.
- **Tumble / object mode (Q).** The player collapses into a physics ball that can be grabbed and thrown [S: Semibot].
  - Enemy hits can force tumble.
  - Sprint + jump + tumble gives a "tumble launch" [S: Semibot].
  - Optional for the demo.
- **Flashlight.** Always on, infinite, cannot be toggled. It is stowed while crouched or tumbled [S: Semibot].

### §1.4 Fall and physical damage
- **Fall damage exists** [S: Versions, patch notes]. The thresholds are unpublished.
  - **[E]:** no damage under 4 m.
  - **[E]:** 10 HP per metre above 4 m. A ~14 m drop kills.
- **Impact knock damage.** Many monster attacks add extra damage when the knocked-back player **hits a surface**. Examples:
  - Clown laser: 30 + 70 on wall impact.
  - Upscream: 10 on surface impact [S: Monsters].
  - So implement this as "player slammed above speed X takes Y" (X and Y are tunable).
- **Pits and hazardous liquid kill instantly**: the player explodes [S: Semibot].
- **Death.** The player bursts and leaves a grabbable **head** [S: Semibot].
  - The death explosion can damage nearby valuables [S: Extraction Point].

### §1.5 Death in solo play
- A full team wipe ends the run: the team is "scrapped". A solo Semibot "simply dies" at the end screen [S: Semibot]. **In solo, death = run over (game over screen).**
- Revives need a living teammate to carry the head to an extraction point or the truck. A revive restores 1 HP [S: Semibot]. This is not possible in solo.
- **Haulaway: death → game-over screen → retry the level.**

---

## §2 Grab beam (physics grabber)

### §2.1 Controls
These come from [S: Semibot] and [S2: gamerch, exitlag control guides]:
- **LMB hold** grabs the object under the crosshair.
- **Mouse wheel** pushes the held object farther or pulls it closer.
- **RMB hold** enters rotate mode: mouse movement rotates the object and the camera is locked.
- **E** uses or activates the held item.
- **TAB** opens the map.
- **Q** tumbles.
- **Ctrl** crouches.
- Note: design/GAME.md assigns rotation to **R** + mouse in Haulaway. That deliberate rebind overrides the original's RMB.

### §2.2 Range
- **Base reach is 4 m [E].**
  - Range Upgrade: **+40% per upgrade** [S: Upgrades]. Not in the demo.
- Wheel hold-distance runs from ~1 m up to max reach [E].
- The beam auto-catches a target that enters reach while LMB is held [S: Spewer].
- The beam breaks when line of sight or range is lost, or when the object is ripped away [E].

### §2.3 Hold behaviour
- The beam is a **spring/PD force**, not a parent-attach [E: unverified]. It pulls the object toward a hold point at the chosen distance along the camera ray.
  - Small items "snap into the beam" [S: Semibot].
  - Big items stay subject to gravity, sag and drag [S: Semibot].
- **The held object keeps its physics.** It collides, swings and can hit walls. This is how fragile items get damaged in transit.
- **Grace period.** On an item's *first* grab, it has a **0.5 s grace window** in which impacts cost no value [S: Valuables].
- **Monsters see held items.** A held valuable counts as visible "player stuff" for detection [S: Monsters].

### §2.4 Strength vs mass
- Strength Upgrade: **+20% grab strength** each [S: Upgrades].
- Each valuable has a **strength breakpoint**: the upgrades needed for one player to lift it clear [S: item pages]. Below the breakpoint you can still drag or push it, and the beam sags [E]. Breakpoints for Manor items [S]:

| Item | Mass | Strength breakpoint |
|---|---|---|
| Goblet | 0.5 | 0 |
| Doll | 1 | 0 |
| Music Box | 1 | 0 |
| Radio | 3 | 0 |
| Television | 4 | 1 |
| Painting | 4 | 1 |
| Animal Crate | 4 | 1 |
| Dinosaur | 4 | 1 |
| Grandfather Clock | 5 | 2 |
| Chunky Vase | 6 | 4 |
| Piano | 6 | 4 |

- **Base player (0 upgrades) lifts mass ≤ 3 cleanly.** Mass 4–5 can be dragged but sags. Mass 6 can only be pushed or slid.
- **Haulaway rule [E, fitted to the table above].** It reproduces every sourced breakpoint:

  `capacity = 3.6 × (1 + 0.2 × upgrades)`

  - capacity ≥ mass: full lift.
  - mass up to 1.5 × capacity: sagging drag, with hold force scaled by capacity / mass.
  - mass above that: push only.
  - Alternative: store `strength_breakpoint` per item and skip the formula.

### §2.5 Throwing
- **There is no throw button.** You fling the object: move or turn the camera fast (or scroll it out) and release LMB, and it keeps the beam velocity [S: Monsters "must have momentum"; S: Semibot].
- **Cap release speed [E]:**
  - ~12 m/s for light items (mass ≤ 1).
  - Scaled down by mass for heavier items.

### §2.6 Grabbing monsters
- Small monsters can be grabbed and thrown or slammed. Gnome: strength 0, mass 0.65.
- Grabbing aggroes most monsters [S: Monsters].
- See §6.

---

## §3 Valuables

### §3.1 Value types
Each valuable has a value type. Its dollar value rolls uniformly in the type's range and is **rounded to the nearest $100** [S: Valuables].

| Value type | Range |
|---|---|
| Very Cheap | $250–500 |
| Cheap | $500–650 |
| Cheap+ | $850–1,100 |
| Cheap++ | $1,200–2,000 |
| Medium | $2,000–3,000 |
| Medium+ | $3,500–4,500 |
| Medium++ | $4,500–5,000 |
| High | $5,500–7,500 |
| High+ | $9,500–12,000 |
| Expensive | $18,000–25,000 |
| Expensive+ | $30,000–45,000 |

### §3.2 Size classes
Size classes come from [S: Valuables]. Spawn points in each module are tagged by size.

| Size | Description | Typical value (Manor) | Mass (Manor) |
|---|---|---|---|
| Tiny | Fits anywhere | $500–2,000 | 0.5 |
| Small | Easy carry | $500–4,500 | 0.5–1.5 |
| Medium | Takes cart space | $850–4,500 | 0.65–3 |
| Big | Bulky, may not fit cart | $3,500–12,000 | 2–6 |
| Wide | Fills the extraction pad, tips over | $18,000–45,000 | 4–6 |
| Tall | Long, can be laid flat | $18,000–25,000 | 4 |
| Very Tall | Must stand upright to fit the pad, does not fit doors upright | $18,000–25,000 | 4–5 |

### §3.3 First-location (Manor) roster
The roster is [S: Valuables]. Damage = monster damage per impact tier (§3.5).

| Size | Items (value · mass · damage tiers) |
|---|---|
| **Tiny** | Bracelet, Goblet, Ocarina, Pocket Watch ($500–600 · 0.5 · 0/2/5/8); Uranium Mug ($1.2–2k · 0.5) |
| **Small** | Doll ($500–600 · 1); Frog ($1.2–2k · 0.5, trap: hops); Globe ($1.2–2k · 1); Instrument ($1.2–2k · 1.5); Money stack ($500–600 · 1); Music Box ($3.5–4.5k · 1, trap); Small Vase ($1.2–2k · 0.5, durability *Weak*); Toy Monkey ($900–1.1k · 1, trap: cymbals); Uranium Plate ($2–3k · 0.5) |
| **Medium** | Bottle, Trophy, Vase, Map, Kettle ($2–3k · 0.65–1); Clown Doll, Gramophone ($2–3k · 2); Magnifying Glass ($850–1.1k · 0.8); Old Camera ($3.5–4.5k · 2); Radio ($3.5–4.5k · 3, trap); Ship in a Bottle ($3.5–4.5k · 1) |
| **Big** | Big Vase, Scream Doll, Television ($5.5–7.5k · 2–4); Chunky Vase ($9.5–12k · 6); Diamond Display ($4.5–5k · 3); Telescope ($3.5–4.5k · 2) |
| **Wide** | Animal Crate, Dinosaur ($18–25k · 4); Piano ($30–45k · 6) |
| **Tall** | Harp, Painting ($18–25k · 4) |
| **Very Tall** | Coffin ($18–25k · 5); Golden Statue ($18–25k · 4); Grandfather Clock ($18–25k · 5, trap: bell) |

### §3.4 Level 1 generation
Generation rules are [S: Valuables, from v0.3.2 `ValuableDirector.SetupHost`].
- **Level 1 caps:** max total value **$35k**. Count caps per size:

| Size | Level 1 cap |
|---|---|
| Tiny | 15 |
| Small | 10 |
| Medium | 2 |
| Big | 0 |
| Wide | 0 |
| Tall | 0 |
| Very Tall | 0 |

- For comparison, level 3 allows 4 Medium, 3 Big and 1 each of Wide, Tall and Very Tall.
- **Faithful level 1 therefore has only tiny, small and 2 medium items.** Haulaway may add 1 Big as a set-piece; flag it as a deviation.
- **Hard cap: 50 valuables.**
- **Algorithm.** Shuffle all spots, then loop while total < max value and count < 50:
  1. Roll a random number per size. The ceiling is 100 for Tiny, Small and Medium, 75 for Big, and 50 for Wide, Tall and Very Tall.
  2. The highest roll wins. Skip a size if it is at its cap or out of spots.
  3. Place a random item of that size in a free spot of that size.
- **Level 1 total ≈ $33–35k.** With Manor items the count caps usually stop the loop before the $35k value cap: 15 Tiny + 10 Small + 2 Medium at average values is about $33.5k [derived].

### §3.5 Impact damage to value

**Sourced parts:**
- Impacts are bucketed into tiers: **none / light / medium / heavy** [S: Valuables "Damage" column, e.g. 0/2/5/8].
  - That column is the **damage the item deals to a monster** per tier. It scales with mass (0.5 → 0/2/5/8; 6 → 0/40/80/120).
  - It is not the value-loss figure.
- Each item has a **durability type**: Weak++, Weak, Default, Strong [S: item pages].
  - Small Vase = Weak, Dinosaur = Weak++, Doll/Money/Grandfather Clock = Strong, most items = Default.
- Padded surfaces take **no collision damage**: the extraction pad and the cart interior [S: Extraction Point, C.A.R.T.].
  - Damage still applies from being jumped on, explosions and monsters.
- The first-grab 0.5 s grace period (§2.3) applies.
- Value-loss percentages and force thresholds **are not published**.

**Haulaway model [E]:**
- **Tier from impact speed** (relative velocity at contact):

| Tier | Impact speed |
|---|---|
| None | < 2.5 m/s |
| Light | 2.5–5 m/s |
| Medium | 5–9 m/s |
| Heavy | ≥ 9 m/s |

- **Loss as % of *original* value per hit, by durability type:**

| Durability | Light | Medium | Heavy |
|---|---|---|---|
| Weak++ | 6% | 20% | 50% |
| Weak | 4% | 12% | 35% |
| Default | 2% | 7% | 20% |
| Strong | 1% | 4% | 12% |

- **Debounce** hits on the same item for 0.15 s.
- Every hit shows a red "−$X" floating text plus a crack sound.
- A Medium or Heavy hit emits a noise bubble (§9.2).

### §3.6 Destroyed at 0
- At $0 the item **shatters** into particles and is removed [S: Valuables]. The Fragile Box "explodes once its value hits zero" [S2: Dot Esports].
- Breaking a valuable is loud. It also **cuts monster respawn timers by 5 s** [S: Monsters].

### §3.7 Discovery and the map counter
- A valuable appears on the map (as a yellow dot) **only after a player has seen it** [S: Map].
  - Small dot = small or medium item. Large dot = large item.
- On first sight, show a "discovered" popup: item name and value pop in screen-space over the item [E: based on in-game UI].
- The map uses marker colours [S: Map, Semibot]:
  - Unexplored rooms show "?".
  - Extraction points: active (blue/cyan), not activated (orange/red), completed (red).
  - When a point is active or the final extraction is on, a white-dot trail runs from the player to the target.
- **Map counter.** No "found X of Y valuables" counter is documented on the pages read.
  - **[E]:** if wanted, show `discovered / total` on the map as a Haulaway addition.

---

## §4 Level loop

### §4.1 Start
- **The level opens at the truck**, which "creates an entrance" into the building [S: Truck].
- The truck room is the start module, and **an extraction point spawns in the truck's arrival room** [S: Extraction Point].
- One C.A.R.T. is supplied at the start of every level [S: C.A.R.T.].
- **Monster idle at Level 1** [S: Monsters]:
  - Monsters spawn as far from the truck as possible.
  - They stay idle for **240–360 s** (~4–6 min).
  - A 20% chance cuts that to 0.1–0.25× (24–90 s).
  - Getting within **20 m** of an idle monster wakes it immediately.

### §4.2 Haul goal (quota)
The formula is [S: $ per Level Table]:

`total_quota = total_map_value × 0.7 × difficulty_curve`

- The difficulty curve is **0.4 at Level 1**, rising to ~0.7 at Level 10 and 1.0 at Level 20.
- The quota is split evenly across the extraction points.
- **Level 1 calculation:** goal = **0.28 × spawned total** ≈ $9.4–9.8k for the single extraction point. The quota uses the actual spawned total.
  - Observed range: **$8k–12k** [S: Extract Levels].
  - **Haulaway Level 1 goal: $10,000** (rounded to $1k).
- Extraction points by level [S: Extraction Point]:

| Level | Extraction points |
|---|---|
| 1 | 1 |
| 2–3 | 2 |
| 4–5 | 3 |
| 6–14 | 4 |
| 15+ | 5 |

### §4.3 Extraction point
**Sourced rules** [S: Extraction Point, Final Extraction]:
- A padded platform with a monitor, under a big vent/chute.
- **Only one point active at a time.** Others show as locked.
  - The player activates a point by pressing its button [E: unverified; locked points refuse activation per S: Versions].
  - The first extraction is in the truck room. Later ones spawn as far as possible from each other.
- **Live counter.** The monitor shows the value of items currently inside the zone versus the goal, plus a mood emoji (crying → laughing as the goal nears).
  - Items can be added or removed freely and the sum updates live.
- **Goal met:**
  1. A green check appears.
  2. A countdown runs with an alarm. The **alarm is a noise source** that draws monsters.
  3. A dashed red line marks the danger edge.
  4. The chute slams down and collects everything inside.
  5. The point is then used up (completed/red).
- **Crush rules.** Anything on the edge is destroyed. A **player inside dies**.
  - If a crushed valuable drops the sum below the goal, the extraction cancels.
- **Surplus.** Value above the goal drops back as a **"tax return" money bag**. It is a valuable worth the surplus and is briefly invulnerable for 2–3 s.
- Monsters never wander into extraction rooms on their own. They come only if they hear noise there or see a player through the door.

**Haulaway parameters [E]:**
- Zone 3 × 3 m.
- Countdown 5 s.
- Chute slam 0.6 s.
- The haul (sum) is banked to "level money" when the chute closes.

### §4.4 Sequence and the final return
- **Level 1 has one point**, so the sequence is: activate → fill to $10k → extract → **Final Extraction** [S].
- **Level 2–3 behaviour (later levels):** the next point unlocks after the previous one completes. Players pick the order. The wiki advises doing the one near the truck last [S].
- **Final Extraction** [S: Final Extraction]:
  - Lights go out. The objective reads "Get back to the truck". A chase ambience loops.
  - The truck emits 4 huge noise pings over 10 s.
  - After that, a ping lands at a random point in the player's room. The interval starts at 3 s and grows +2 s per ping up to 30 s.
  - **Monster respawn timers drop to 1 s.** Monsters cannot spawn in rooms adjacent to the player.
- **Truck heals the player** once, by **+50 HP at Levels 1–4** [S].
- In the truck, the player presses the screen button and the truck leaves → level complete.
  - Haulaway: a 1-button "Depart" at the truck screen. It is enabled only after the final extraction has finished.

### §4.5 Level timer
- **There is no hard timer** [S: inferred from Monsters/Final Extraction; none documented].
- There is a **soft timer**: monster respawn time shrinks with elapsed time [S: Monsters]:

| Elapsed | Respawn timer |
|---|---|
| 0–10 min | 4–5 min |
| 10–20 min | 3.2–4 min |
| 20–30 min | 2.4–3 min |
| 30–40 min | 1.6–2 min |
| 40–50 min | 0.8–1 min |
| 50+ min | 1 s |

### §4.6 C.A.R.T.
These rules are [S: C.A.R.T.]:
- **Two grab modes.**
  - **STRONG**: grab the handle. The cart snaps in front of the player, kept upright and yaw-only, and is driven like a shopping cart. The beam shows blue-green.
  - **WEAK**: grab anywhere else. The cart behaves like a normal physics object and can be lifted. The beam shows orange.
- **Items inside take no collision damage**, except from being jumped on.
- The cart only rotates parallel to the ground, so it never tips.
- A cart fast enough can stun the player. It clips through monsters.
- It is crushed if left under the extraction chute.
- It does not need to be returned to the truck.

**Haulaway parameters [E]:**
- Inner bed ~1.2 × 0.8 m.
- Mass 8.
- Strong-mode max speed = player walk speed; sprinting with it is allowed.
- The cart shows the summed value of its contents on a small display [E: unverified recall that the original cart has such a display].

---

## §5 Level layout

### §5.1 Module generation
- **The level is built from modules (tiles) on a grid.** One module ≈ one room, ~15 m [S: Valuables footnote; S: Headman Manor - Rooms].
- **Module types** [S: Headman Manor - Rooms]:
  - **Start room**: the truck room. Manor examples: Corridor, Bathroom, Fireplace, Kitchen Dining Room, Lounge, Small Room.
  - **Passage**: connectors.
  - **Normal room**.
  - **Dead-end room**.
  - **Extraction room**.
- Each type comes in **difficulty tiers 1–3**. Tier 3 adds pits and drops: "Nook Pits", "The Pit", "Outside Deathpit".
- **Level 1 should use tier-1 modules only [E]**: no pits.
- Manor tier-1 module names:
  - Normal rooms: Big Kitchen, Octagon Library, Master Bedroom, Wardrobes, Sauna Shower, Hallway Siderooms, Cross Corridors, Diagonal Hallway, Congregation Room, Rooms 1.
  - Dead ends: Attic, Boilers, Sauna, Small Bedroom, Small Kitchen, Wardrobe.
  - Passages: Dirt Hall, Ground Floor Attic, Nook, Outside Alley, Tight Corridor, Two Ways.
- **Level 1 size: ~6–8 modules [E]**: start + extraction + 4–6 normal/dead-end/passage.
  - A LevelScaling mod lists "4 modules" at Level 1 [S2: Thunderstore LevelScaling 0.6.2]. Its extraction counts do not match vanilla, so do not trust it as vanilla.
- **Haulaway Level 1 (hand-made, R.E.P.O.-like) [E]:**
  - 1 truck room, which holds the extraction pad. For better tension you may instead place the single pad ≥ 2 rooms away; flag it as a deviation.
  - 5 rooms, 2 passages and 1 dead end, on a 15 m grid.
- Valuable spots are pre-tagged per size inside each module (§3.4).

### §5.2 Doors and the map
- **Doors are hinged physics doors.**
  - Players push them open.
  - Monsters open them; the Headman opens doors slowly [S: Headman].
  - The Trudge and others can smash blocking objects and doors.
  - **[E]:** door mass 10. It swings freely and auto-damps.
- **The map tool is held, not an overlay** [S: Map, Semibot].
  - TAB raises a handheld map on the arm, so the player can still move.
  - It shows a top-down view of explored modules: walls in green lines, doors as white lines, unexplored rooms as "?".
  - It shows seen valuables in yellow, extraction-point states (§3.7), the truck, and the player arrow.
  - It also shows the current objective.

---

## §6 Monsters (Level 1)

### §6.1 Count
Spawn counts are [S: Monsters]:

| Level | Danger-1 | Danger-2 | Danger-3 |
|---|---|---|---|
| **1–2** | **1** | **0** | **1** |
| 3–5 | 1 | 1 | 1 |

- **Level 1 is one danger-1 monster plus one danger-3 monster.** Every monster in a tier has an equal chance [S: Monsters].
  - Danger-1 pool: Apex Predator, Bella, Birthday Boy, Elsa, Gnome, Peeper, Shadow Child, Spewer, Tick.
  - Danger-3 pool: Cleanup Crew, Clown, Headman, Huntsman, Loom, Pony, Reaper, Robe, Trudge.
  - Some of these were added in later updates. Whether a monster is tied to a location is not documented.
- A danger-1 "monster" can be a group: **Gnomes always come as 4** [S: Gnome].
- There is a 2.1% chance at Level 1 that the danger-3 slot is replaced by a horde of low-tier monsters (e.g. 10 Gnomes, 4 Spewers). Skip this in the demo.

### §6.2 Spawn, idle, despawn, respawn
These rules are [S: Monsters]:
- **Spawn and idle:** monsters spawn far from the truck and idle 240–360 s at Level 1 (§4.1).
- **Despawn.** After spawning, a monster cannot despawn for ~3–4 min. Then a 20–40 s despawn timer runs.
  - That timer **freezes while the player is within 20 m**.
  - Once it runs out, the monster despawns and respawns elsewhere.
- Despawn timers keep running while a monster is idle. At Level 1 a monster can therefore despawn without ever becoming active [S].
- **Respawn after despawn:** 4–5 min (early in the level, §4.5).
  - **Killed → respawn timer ×3** (~12–15 min).
  - Respawns land 18–35 m from the player.
- **Respawn shortening:**
  - Loud valuable noise or breaking a valuable cuts the respawn timer by 5 s each time.
  - Continuous noise cuts it by 5 s per second of noise.
- **Orb drops.** A kill drops an orb ("Enemy Valuable"):
  - Danger-1 orb: small, $2–3k.
  - Danger-3 orb: large, $5.5–7.5k.
  - Orbs are invulnerable for 5 s, then fragile.
  - Max 3 orbs per monster per level. Gnomes drop none.
- **Leave state.** A shared "action timer" ticks +1/s per danger level for each monster in the player's room. At its limit, all monsters go to Leave: they vacate the player's rooms and go several rooms away.
  - The limit value is unpublished. **[E]:** 30.

### §6.3 Detection
These rules are [S: Monsters, Semibot]:
- **Sight cone.** Required time in the cone before detection:

| Player state | Time to detect |
|---|---|
| Standing | ~1 s |
| Crouched or tumbled | ~2–2.5 s (wiki pages say 2 and 2.5) |
| Hiding / crawling under furniture | ~5 s |

  - Crouching also narrows the cone. Thin chair legs can break sight.
  - Held items are seen too.
  - **[E]:** view range 15 m, cone 90° full width standing, scaled ×0.7 crouched and ×0.5 hiding.
- **Proximity.** A monster detects anyone within a short radius regardless of facing.
  - **[E]:** 2.0 m standing, 1.5 m crouched, 1.0 m hiding.
- **Noise.** Every noise is a sphere. A monster inside the sphere walks to its centre, waits a few seconds and resumes roaming.
  - Noise alone never triggers an attack; the monster then needs sight or proximity. The Huntsman is the exception.
  - Radii: §9.
- **Stuck monsters** attack blocking objects: doors, carts, valuables. This damages valuables.

### §6.4 Damage to monsters from thrown items
These rules are [S: Valuables Combat, Monsters]:
- A thrown or swung valuable deals its **impact-tier damage** to the monster.
  - Range across all items: 5–120 per hit.
  - Damage tiers scale with mass (§3.3).
- Any valuable stuns **small** monsters. Only items with **heavy-tier damage ≥ 30** stun **big** monsters.
  - Below Level 5 that is all valuables vs small, and mass ≥ 2 items vs big [E: which monsters count as "small" and "big" is not documented; use weight class ≤ Light (1) as small].
- **Killing with Level 1 loot.** Tiny, Small and Medium items deal only 8–45 per heavy hit [derived].
  - Only the Gnome (20 HP), Peeper (30) and Spewer (65) are realistic throw kills.
  - A 250 HP danger-3 monster is effectively unkillable by throws. Pits and stuns are the answer.
- **Physics damage.** A monster slammed into things takes physics damage; the Shadow Child takes 10 instead of the usual 25.
  - **Pits kill monsters instantly.**
- **Hitting a monster also damages the valuable** (same impact tiers, §3.5).
- **A tap with no momentum** = no damage, and the monster aggroes on you.

### §6.5 Representative monsters
- Haulaway reskins these.
- Speeds are **[E]** (unpublished); everything else is [S] from the individual monster pages and the Monsters page.
- Choose 1 danger-1 monster and 1 danger-3 monster per run.

| Origin (tier) | HP | Damage | Behaviour summary | Speed [E] | Haulaway notes |
|---|---|---|---|---|---|
| **Gnome** (1) | 20 each, ×4 | 10 per pickaxe hit | Roams as a pack and **prioritises valuables over players**: alerts the pack, then swings at items, can jump into the cart. Mass 0.65, strength 0, so grabbable and killable by slamming or throwing. Drops no orb. | 3.5 m/s | Item-griefer swarm. Teaches carts and pads. |
| **Spewer** (1) | 65 | 10 per vomit hit | Floats erratically. On sight, chases and **latches onto the face** for up to ~40 s, vomiting at random (10 damage; knocks held items out). Cooldown after release. Any valuable stuns it. Easily shoved, and loses track fast. Orb $2–3k. | 2.5 m/s float | Nuisance. Low lethality, high item risk. |
| **Peeper** (1) | 30 | 2/s after 3 s of gaze | **Stationary ceiling eye.** Opens on sight, **forces the camera onto itself** and **force-drops held items**. Damages after 3 s until line of sight breaks. Despawns ~3 s after losing sight. Killable by a hit to its body. Orb $2–3k. | 0 | Room hazard, cheap to build. |
| **Apex Predator** "duck" (1) | 150 | 10 per bite, up to 3 bites/s | Docile and follows the player's crosshair. **If grabbed or hurt it enrages for 10 s**, flies, ignores hiding and always knows the target. Cannot be lifted. Orb $2–3k. | Follow 3 m/s; enraged 6 m/s | "Don't touch it" trap monster. |
| **Headman** (3) | 250 | 50 per bite + knockback | Silent floating head, faint teeth-clack. On sight: scream stinger, **fast chase**, flies over obstacles. Bites into hiding spots. Stays angry and searches nearby rooms after losing the player. Opens doors slowly. Orb $5.5–7.5k. Strength to grab: 13. | Roam 2 m/s; chase 5.0 m/s (just under sprint) | Main chaser. Iconic for the Manor. |
| **Huntsman** (3) | 250 | 100 per shot + stun (= kills a 100 HP player) | **Blind, hearing ×5.** On a noise within **12 m** in a clear line, aims 0.25–1 s then fires; 1.5 s cooldown. Otherwise walks to the noise, listens 2–8 s, resumes. After 4 shots → Leave state. **Crouch-walk is silent** and it walks faster than crouch speed. Trips and takes damage going down stairs. Orb $5.5–7.5k. | Roam 2.5 m/s | Stealth/noise monster. Showcases §9. |
| *Robe* (3), alternative | 250 | 100 sweep; 50 into hiding spots + stun | Stalks slowly after spotting the player. **Speeds up drastically when looked at.** | Stalk 1.5; enraged 6 m/s | Optional third design. |

---

## §7 Hiding and stealth
- **The main hiding method is crouching or crawling under furniture**: tables, beds, desks [S: Semibot, Monsters].
- **Closable hiding places exist.** The Gnome page advises hiding "in a chest, a cabinet, or a closable hiding place" [S: Gnome], and the Manor has Wardrobe modules. No special detection rule is documented for them. **[E]:** treat a closed cabinet as the "hiding" state (5 s to detect).
  - Crawl activates automatically under low geometry.
  - Detection timings: §6.3.
- **Crouch-walk is silent** [S: Monsters].
- Some monsters reach into hiding spots: Headman, Robe, Trudge [S].
- Hide under **open-ended furniture** so you can exit the other side [S].
- The truck interior has a table "possibly intended for hiding" [S: Truck].
- **Stealth rules** for Haulaway: break line of sight, crouch, avoid jumps and sprints near monsters, and keep loud trap valuables still.

---

## §8 HUD
This layout is [E] (unverified recall) unless tagged [S].

- **Top-left: health and stamina** as compact icon+number readouts. R.E.P.O. shows numeric counters "health and energy counters" [S: Versions].
  - Format: `♥ 100` (green) and `⚡ 40` (yellow).
  - They animate and flash on damage or when stamina is exhausted.
- **Top-centre: haul / goal.**
  - While an extraction is active: `$ in zone / $ goal`, e.g. `$6,200 / $10,000`.
  - Otherwise: banked level money.
  - During the final extraction: total money secured [S: Final Extraction].
- **Bottom-left: objective line**, e.g. "Focus: Get back to the truck" [S: Final Extraction] or "Activate the extraction point".
- **Centre: crosshair dot.** It changes to a grab-hand when a grabbable is in reach.
  - While holding: the item name and **current value** sit near the crosshair [E].
  - Value-loss hits pop "−$X" in red.
- **"Discovered" popup:** on first sight of a valuable, show a brief world-anchored label `Name — $value` [E].
- **Map (TAB):** handheld 3D map, §5.2.
- **Extraction monitor:** in-world screen with value / goal, a mood face and a check mark (§4.3).
- **Feedback effects:** screen glitch or static when a monster spots the player, or a loud valuable fires [S: Monsters]. Vignette at low HP [E].

---

## §9 Audio and feel that affect gameplay

### §9.1 Player noise bubbles
The relative sizes are [S: Monsters]; the radii are [E] with 1 room ≈ 15 m.

| Action | Size per the wiki | Radius [E] |
|---|---|---|
| Crouch-walk | None | 0 |
| Walk step | "Small", about a floor-tile | 2 m |
| Sprint step | "Big", about a hallway width | 5 m |
| Jump landing | "GIANT" | 10 m |
| Talking or voice | Big, over a threshold | Skip in the demo |

### §9.2 Item noise
- **Trap valuables** have published noise ranges, in m [S: Valuables Traps table]:
  - Frog: 15.
  - Music Box, Toy Monkey, Radio, Gramophone, Television, Animal Crate: 35.
  - Grandfather Clock: 60.
  - Bottle cork: 15.
- **Traps fire on a random timer** that runs only while the item is held and does not reset on re-grab [S]. **[E]:** 20–60 s of cumulative hold time.
- **Valuable impact noise [E]:**

| Hit tier | Radius |
|---|---|
| Light | 3 m |
| Medium | 8 m |
| Heavy | 15 m |
| Break (value → 0) | 20 m, plus a 5 s monster-respawn cut [S] |

### §9.3 Event noise
These are [S]:
- Extraction countdown alarm: a noise source. **[E]:** 25 m.
- Final extraction: truck pings (§4.4).

### §9.4 Feel notes
- **Huntsman hearing = 5× normal radius** [S].
- **Monster cues** [S]:
  - Headman: occasional teeth-clack.
  - Huntsman: hums.
  - Gnomes: chatter.
  - Peeper: blinks.
  - Spotted: piano stinger, scream and a screen glitch.
- **Weighty grabbing.** The beam has stretch/flex visuals and heavy items lag behind the aim; "grab lead" exists in settings [S: Versions].
- **Rotating** a held item gives sound feedback [S: Versions].

---

## §10 Not sourced (all [E] in this file)
- Walk, sprint, crouch, crawl and jump values.
- Stamina drain and regen rates.
- Fall-damage thresholds.
- Grab reach, base grab force and throw speed.
- Impact-speed thresholds and value-loss percentages per tier.
- Monster move speeds, sight ranges and cones, and the action-timer limit.
- Noise radii for walk, sprint and impacts (only relative sizes and trap ranges are sourced).
- Vanilla Level 1 module count.
- Extraction countdown length.
- Any "found X of Y" map counter.
- Activation button details, the cart value display and the HUD layout (unverified recall).
