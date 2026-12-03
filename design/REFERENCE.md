# Wildbound — Mechanics Reference (modelled on Gen IV / HeartGold-SoulSilver)

Mechanics and numbers only. All creatures, names, art, maps and story in Wildbound are original.
Generation IV (HGSS) rules unless noted. **(unconfirmed)** = could not be verified against a source
in this research pass; treat as a sensible default, not a fact.

Sources: Bulbapedia refused automated fetches (HTTP 403), so numbers were checked against
Smogon DP articles, The Cave of Dragonflies mechanics pages, Serebii's DP AttackDex, PokémonDB,
PokéAPI (HGSS encounter data) and the pret/pokeheartgold decompilation (`src/field/encounter_check.c`,
`src/blackout.c`). Source list at the end.

All arithmetic in Gen IV is integer: **floor after every step** unless stated.

---

## 1. Stats

### 1.1 Formulas
```
HP    = floor((2*Base + IV + floor(EV/4)) * Level / 100) + Level + 10
Other = floor( (floor((2*Base + IV + floor(EV/4)) * Level / 100) + 5) * Nature )
```
| Term | Range / rule |
|---|---|
| Base | species base stat (1–255) |
| IV | 0–31 per stat, random at generation |
| EV | 0–255 per stat, 510 total (Gen IV caps; Gen VI+ uses 252) |
| Nature | 1.1 raised stat, 0.9 lowered stat, 1.0 otherwise; never affects HP |
| Recalc | Gen III–IV: stats are recalculated on level-up (also on PC deposit/withdraw, Rare Candy), so EVs earned in battle show up at the next level, not right away |

Example: Base 45, IV 15, EV 0, Lv 5 → HP = floor(105*5/100)+5+10 = 20; other stat (neutral) = floor(105*5/100)+5 = 10.

### 1.2 Natures (25)
| | −Atk | −Def | −SpA | −SpD | −Spe |
|---|---|---|---|---|---|
| **+Atk** | Hardy (neutral) | Lonely | Adamant | Naughty | Brave |
| **+Def** | Bold | Docile (neutral) | Impish | Lax | Relaxed |
| **+SpA** | Modest | Mild | Bashful (neutral) | Rash | Quiet |
| **+SpD** | Calm | Gentle | Careful | Quirky (neutral) | Sassy |
| **+Spe** | Timid | Hasty | Jolly | Naive | Serious (neutral) |

### 1.3 Stat stages (Atk, Def, SpA, SpD, Spe): range −6..+6
Multiplier = max(2, 2+s) / max(2, 2−s)

| Stage | −6 | −5 | −4 | −3 | −2 | −1 | 0 | +1 | +2 | +3 | +4 | +5 | +6 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| × | 2/8 | 2/7 | 2/6 | 2/5 | 2/4 | 2/3 | 1 | 3/2 | 4/2 | 5/2 | 6/2 | 7/2 | 8/2 |

Stages reset on switch-out. Using a stat move at ±6 fails ("won't go higher/lower").

### 1.4 Accuracy / evasion (Gen III–IV)
Combined stage = clamp(accuracyStage − evasionStage, −6, +6), then one multiplier:

| Combined | −6 | −5 | −4 | −3 | −2 | −1 | 0 | +1 | +2 | +3 | +4 | +5 | +6 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| × /100 | 33 | 36 | 43 | 50 | 60 | 75 | 100 | 133 | 166 | 200 | 250 | 266 | 300 |

(Gen III–IV quirk: +4 is 250, not 233.) Hit check: `rand(0..99) < MoveAcc * mult` → hit.
Moves with accuracy "—" skip the check. Foresight-type effects ignore the target's evasion stages.

---

## 2. Damage

### 2.1 Gen IV damage formula (Smogon DPP order)
```
base = floor( floor( floor(2*L/5 + 2) * Power * A / 50 ) / D )
dmg  = floor(base * Mod1) + 2
dmg  = floor(dmg * CH)        ; 2 on a crit (3 with Sniper), else 1
dmg  = floor(dmg * Mod2)      ; Life Orb 1.3 etc.  (ignore early)
dmg  = floor(dmg * R / 100)   ; R = random integer 85..100 (16 values)
dmg  = floor(dmg * STAB)      ; 1.5 if move type matches a user type
dmg  = floor(dmg * Type1)     ; 2 / 1 / 0.5 / 0 vs defender's first type
dmg  = floor(dmg * Type2)     ; same vs second type
dmg  = floor(dmg * Mod3)      ; Expert Belt, resist berries etc. (ignore early)
if dmg == 0 and not immune: dmg = 1
```
- **A / D**: Physical move → user Atk vs target Def. Special move → SpA vs SpD. The **move** decides (Gen IV
  physical/special split), not the type. Stat stages are applied to A and D before this.
- **Mod1** (product): Burn 0.5 (physical only) · Reflect/Light Screen 0.5 (singles, not on crits) ·
  Weather: Rain → Water 1.5, Fire 0.5; Sun → Fire 1.5, Water 0.5 · Flash Fire 1.5.
- Sandstorm: Rock-types get SpD ×1.5 (Gen IV+).

### 2.2 Modifiers that matter early
| Effect | Value |
|---|---|
| STAB | ×1.5 |
| Type effectiveness | ×2 / ×0.5 per defender type; ×0 immune (stacks to ×4 / ×0.25) |
| Critical hit | ×2 damage (Gen II–V; Gen VI+ is 1.5). Ignores attacker's negative Atk/SpA stages, defender's positive Def/SpD stages, and screens |
| Random | 85–100 % (uniform integer) |
| Burn | physical damage ×0.5 |
| Type-boost held item (Charcoal, Mystic Water, Miracle Seed…) | ×1.2 (was 1.1 before Gen IV) |
| Starter abilities Overgrow/Blaze/Torrent | ×1.5 to matching-type moves when HP ≤ 1/3 max (applied to power; exact Gen IV slot **unconfirmed**) |

### 2.3 Critical-hit stages (Gen II–V)
| Stage | 0 | +1 | +2 | +3 | +4 or more |
|---|---|---|---|---|---|
| Chance | 1/16 | 1/8 | 1/4 | 1/3 | 1/2 |

Sources of stage: high-crit move (Razor Leaf) +1 · Focus Energy / Dire Hit +2 · Scope Lens +1 · Super Luck +1.

### 2.4 Type chart (Gen II–V, 17 types). Row = attacking type, column = defending type
`2` super effective, `½` not very effective, `0` no effect, `·` normal.

| Atk \ Def | Nor | Fir | Wat | Ele | Gra | Ice | Fig | Poi | Gro | Fly | Psy | Bug | Roc | Gho | Dra | Dar | Ste |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Normal** | · | · | · | · | · | · | · | · | · | · | · | · | ½ | 0 | · | · | ½ |
| **Fire** | · | ½ | ½ | · | 2 | 2 | · | · | · | · | · | 2 | ½ | · | ½ | · | 2 |
| **Water** | · | 2 | ½ | · | ½ | · | · | · | 2 | · | · | · | 2 | · | ½ | · | · |
| **Electric** | · | · | 2 | ½ | ½ | · | · | · | 0 | 2 | · | · | · | · | ½ | · | · |
| **Grass** | · | ½ | 2 | · | ½ | · | · | ½ | 2 | ½ | · | ½ | 2 | · | ½ | · | ½ |
| **Ice** | · | ½ | ½ | · | 2 | ½ | · | · | 2 | 2 | · | · | · | · | 2 | · | ½ |
| **Fighting** | 2 | · | · | · | · | 2 | · | ½ | · | ½ | ½ | ½ | 2 | 0 | · | 2 | 2 |
| **Poison** | · | · | · | · | 2 | · | · | ½ | ½ | · | · | · | ½ | ½ | · | · | 0 |
| **Ground** | · | 2 | · | 2 | ½ | · | · | 2 | · | 0 | · | ½ | 2 | · | · | · | 2 |
| **Flying** | · | · | · | ½ | 2 | · | 2 | · | · | · | · | 2 | ½ | · | · | · | ½ |
| **Psychic** | · | · | · | · | · | · | 2 | 2 | · | · | ½ | · | · | · | · | 0 | ½ |
| **Bug** | · | ½ | · | · | 2 | · | ½ | ½ | · | ½ | 2 | · | · | ½ | · | 2 | ½ |
| **Rock** | · | 2 | · | · | · | 2 | ½ | · | ½ | 2 | · | 2 | · | · | · | · | ½ |
| **Ghost** | 0 | · | · | · | · | · | · | · | · | · | 2 | · | · | 2 | · | ½ | ½ |
| **Dragon** | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 2 | · | ½ |
| **Dark** | · | · | · | · | · | · | ½ | · | · | · | 2 | · | · | 2 | · | ½ | ½ |
| **Steel** | · | ½ | ½ | ½ | · | 2 | · | · | · | · | · | · | 2 | · | · | · | ½ |

(Pre-Gen VI: Ghost and Dark are resisted by Steel. No Fairy type.)

---

## 3. Turn order
Each turn both sides choose an action, then actions resolve in this order:

1. **Run attempt** (wild battles) and **switching** and **item use** happen before any move.
   Switching is bracket +6; a Pursuit aimed at a switching target goes even earlier (+7) with doubled power.
   Using a bag item (Potion, Poké Ball) also consumes the turn before moves (exact relative order of run vs
   switch vs item **unconfirmed**; player before enemy is a safe default).
2. **Moves by priority bracket**, higher first:

| Priority | Gen IV moves (examples) |
|---|---|
| +5 | Helping Hand |
| +4 | Magic Coat, Snatch |
| +3 | Protect, Detect, Endure, Fake Out, Follow Me |
| +2 | Feint |
| +1 | Quick Attack, ExtremeSpeed, Mach Punch, Bullet Punch, Aqua Jet, Ice Shard, Shadow Sneak, Sucker Punch, Vacuum Wave, Bide |
| 0 | everything else |
| −1 | Vital Throw |
| −3 | Focus Punch |
| −4 | Revenge, Avalanche |
| −5 | Counter, Mirror Coat |
| −6 | Roar, Whirlwind |
| −7 | Trick Room |

3. **Within a bracket**: higher effective Speed first (Speed × stage multiplier; **paralysis ÷4** before Gen VII).
   **Speed tie**: random 50/50. Quick Claw: 20 % chance to go first in its bracket.
4. End of turn: weather, poison/burn damage, Leech Seed, etc.

---

## 4. Status conditions (Gen IV)

Only one **major** status at a time; it persists after battle (except confusion/flinch, which are volatile).

| Status | Effect | Numbers |
|---|---|---|
| **Sleep** | Cannot act | Lasts **1–4 turns** of being unable to move (internal counter 2–5, decremented each turn it tries to act). Counter kept while switched out in Gen IV. Rest = exactly 2 turns. |
| **Poison** | End-of-turn damage | 1/8 max HP per turn. **Toxic** (bad poison): n/16 max HP, n = 1,2,3… (cap 15). Poison/Steel immune. **Overworld**: −1 HP every 4 steps; in Gen IV it cannot faint the creature, it is cured at 1 HP. |
| **Burn** | End-of-turn damage + weaker physical hits | 1/8 max HP per turn; physical damage ×0.5. Fire immune. |
| **Paralysis** | May skip turn, slower | 25 % chance per turn to be fully paralysed; Speed ×1/4. Electric types *can* be paralysed in Gen IV (immunity from Gen VI). Ground is immune to Thunder Wave only through the type chart. |
| **Freeze** | Cannot act | 20 % chance to thaw at the start of each of its turns; a damaging Fire move hitting it thaws it; Flame Wheel thaws the user. Ice immune. |
| **Confusion** (volatile) | May hit itself | Lasts **1–4 turns** (counter 2–5). Each turn **50 %** chance to hit itself instead (33 % from Gen VII) for a typeless 40-power physical hit using its own Atk/Def, no crit. Ends on switch-out. |
| **Flinch** (volatile) | Loses this turn | Only if the flincher has **not yet moved** this turn; i.e. the attacker must move first. Lasts one turn. |
| Leech Seed (volatile) | Drain | 1/8 target max HP per turn to the seeder's side; Grass immune. |

Status moves fail on a target that already has a major status.

---

## 5. Moves

- **PP**: each use costs 1 PP; 0 PP → can't select. If no move has PP, the creature uses *Struggle*
  (typeless 50 power, user takes recoil; Gen IV recoil = 1/4 of max HP **(unconfirmed)**). PP restored at a heal.
- **Accuracy** as in §1.4. Status moves hit even through "no effect" type immunity in some cases; use the type
  chart for damaging moves and an explicit immunity list for status (e.g. Poison/Steel vs poison).
- **Secondary effect chance** rolls only if the move hit and dealt damage; target must not already have a status.
- **Multi-hit 2–5** distribution in Gen IV: 2 = 37.5 %, 3 = 37.5 %, 4 = 12.5 %, 5 = 12.5 % **(unconfirmed)**.

### 5.1 Reference moves (Gen IV / DP values)
Cat: P = physical, S = special, — = status. Acc "—" = never misses / no check.

| Move | Type | Cat | Pow | Acc | PP | Effect | Chance |
|---|---|---|---|---|---|---|---|
| Tackle | Normal | P | 35 | 95 | 35 | — (Gen V: 50/100) | |
| Scratch | Normal | P | 40 | 100 | 35 | — | |
| Pound | Normal | P | 40 | 100 | 35 | — | |
| Growl | Normal | — | — | 100 | 40 | target Atk −1 | |
| Leer | Normal | — | — | 100 | 30 | target Def −1 | |
| Tail Whip | Normal | — | — | 100 | 30 | target Def −1 | |
| Quick Attack | Normal | P | 40 | 100 | 30 | priority +1 | |
| Defense Curl | Normal | — | — | — | 40 | user Def +1; later Rollout ×2 | |
| Harden | Normal | — | — | — | 30 | user Def +1 | |
| Focus Energy | Normal | — | — | — | 30 | user crit stage +2 | |
| Smokescreen | Normal | — | — | 100 | 20 | target accuracy −1 | |
| Supersonic | Normal | — | — | 55 | 20 | confuse target | |
| Foresight | Normal | — | — | — | 40 | target's evasion ignored; Normal/Fighting can hit Ghost | |
| Fury Attack | Normal | P | 15 | 85 | 20 | hits 2–5 times | |
| Wrap | Normal | P | 15 | 85 | 20 | traps 2–5 turns, 1/16 max HP per turn **(per-turn fraction unconfirmed)** | |
| Headbutt | Normal | P | 70 | 100 | 15 | flinch | 30 % |
| Hyper Fang | Normal | P | 80 | 90 | 15 | flinch | 10 % |
| Body Slam | Normal | P | 85 | 100 | 15 | paralyse | 30 % |
| Take Down | Normal | P | 90 | 85 | 20 | user takes 1/4 of damage dealt | |
| Swift | Normal | S | 60 | — | 20 | never misses | |
| Scary Face | Normal | — | — | 90 | 10 | target Spe −2 | |
| Sing | Normal | — | — | 55 | 15 | sleep | |
| Ember | Fire | S | 40 | 100 | 25 | burn | 10 % |
| Flame Wheel | Fire | P | 60 | 100 | 25 | burn; thaws user | 10 % |
| Water Gun | Water | S | 40 | 100 | 25 | — | |
| Bubble | Water | S | 20 | 100 | 30 | target Spe −1 | 10 % |
| Water Pulse | Water | S | 60 | 100 | 20 | confuse | 20 % **(chance unconfirmed)** |
| Withdraw | Water | — | — | — | 40 | user Def +1 | |
| Vine Whip | Grass | P | 35 | 100 | 15 | — (Gen VI: 45/25 PP) | |
| Razor Leaf | Grass | P | 55 | 95 | 25 | high crit (+1 stage) | |
| Absorb | Grass | S | 20 | 100 | 25 | heal 1/2 of damage dealt | |
| Sleep Powder | Grass | — | — | 75 | 15 | sleep | |
| Stun Spore | Grass | — | — | 75 | 30 | paralyse | |
| Leech Seed | Grass | — | — | 90 | 10 | seed (1/8 per turn drain) | |
| Poison Powder | Poison | — | — | 75 | 35 | poison | |
| Poison Sting | Poison | P | 15 | 100 | 35 | poison | 30 % |
| Smog | Poison | S | 20 | 70 | 20 | poison | 40 % |
| Gust | Flying | S | 40 | 100 | 35 | — | |
| Peck | Flying | P | 35 | 100 | 35 | — | |
| Wing Attack | Flying | P | 60 | 100 | 35 | — | |
| Sand Attack | Ground | — | — | 100 | 15 | target accuracy −1 | |
| Mud-Slap | Ground | S | 20 | 100 | 10 | target accuracy −1 | 100 % |
| String Shot | Bug | — | — | 95 | 40 | target Spe −1 | |
| Leech Life | Bug | P | 20 | 100 | 15 | heal 1/2 of damage dealt | |
| ThunderShock | Electric | S | 40 | 100 | 30 | paralyse | 10 % |
| Thunder Wave | Electric | — | — | 100 | 20 | paralyse | |
| Spark | Electric | P | 65 | 100 | 20 | paralyse | 30 % |
| Confusion | Psychic | S | 50 | 100 | 25 | confuse | 10 % |
| Hypnosis | Psychic | — | — | 60 | 20 | sleep (Serebii's DP page lists 70; **regional value unconfirmed**, use 60) | |
| Bite | Dark | P | 60 | 100 | 25 | flinch (Gen III: special/Dark) | 30 % |
| Pursuit | Dark | P | 40 | 100 | 20 | ×2 power and hits first if target switches | |
| Rollout | Rock | P | 30 | 90 | 20 | locks 5 turns; power doubles each consecutive hit (30→480); ×2 after Defense Curl; stops on miss | |
| Rock Throw | Rock | P | 50 | 90 | 15 | — | |
| Lick | Ghost | P | 20 | 100 | 30 | paralyse | 30 % |
| Astonish | Ghost | P | 30 | 100 | 15 | flinch | 30 % |

---

## 6. Experience

### 6.1 Experience gained (Gen I–IV "flat" formula)
```
ΔExp = floor( (a * t * b * e * L) / (7 * s) )
```
| Var | Meaning |
|---|---|
| b | defeated species' base experience yield (first-stage early creatures ≈ 50–65 in Gen IV **(exact values unconfirmed)**) |
| L | defeated creature's level |
| a | 1 wild, **1.5 trainer-owned** |
| t | 1 own creature, 1.5 traded (1.7 international, Gen IV) |
| e | 1.5 if holding Lucky Egg, else 1 |
| s | number of non-fainted creatures that participated (Exp. Share: half goes to participants, half to holder) |

Not dependent on the winner's level (that scaling arrived in Gen V). No exp for catching in Gen IV (exp on catch arrived in Gen VI).
Example: wild Lv 3 creature with b = 55 → floor(55*3/7) = 23 exp.

### 6.2 Growth rates (total exp to reach level n)
| Group | Formula | Exp at Lv 100 |
|---|---|---|
| Fast | 4n³/5 | 800,000 |
| Medium Fast | n³ | 1,000,000 |
| Medium Slow | 6n³/5 − 15n² + 100n − 140 | 1,059,860 |
| Slow | 5n³/4 | 1,250,000 |

Medium Slow quirk: the formula is negative at n = 1 (−54); treat level-1 total as 0. It is slightly *above*
Medium Fast up to Lv 5 (Lv 5: 135 vs 125), then *below* it from Lv 6 to about Lv 68 (Lv 6: 179 vs 216; Lv 10: 560 vs 1000),
so Medium Slow starters level quickly in the early game.
Starters use Medium Slow; early birds/rodents mostly Medium Fast; early bugs Medium Fast.

### 6.3 EVs
- Each species yields 1–3 EV points in one or more stats (first-stage: usually 1 point, e.g. a fast bird → 1 Spe,
  a starter → 1 in its best stat).
- Every participating creature gets the **full** yield (not split); Exp. Share holder also gets it **(unconfirmed for Gen IV)**.
- Caps 255/stat, 510 total. Pokérus ×2, Macho Brace ×2 (later items, skip early).
- Stats only update on recalculation (level-up), see §1.1.

### 6.4 Level-up and moves
- On reaching a level, recalc stats; HP max increases and current HP increases by the same amount.
- Multiple levels from one battle are processed one at a time (each shows stat gains, each checks moves and evolution).
- Each species has a learnset (level → move). On a level with a new move:
  - fewer than 4 moves → learned automatically ("X learned Y!").
  - 4 moves → prompt: *"X is trying to learn Y. But X can't learn more than four moves. Delete an older move to make room for Y?"*
    Yes → pick a move to forget ("1, 2 and… Poof! X forgot Z. And… X learned Y!"); No/cancel → confirm *"Stop learning Y?"* → "X did not learn Y."
  - A declined move is not offered again at the next level (needs a relearner).
- Evolution happens after battle; the player can cancel it with B.

---

## 7. Wild encounters

### 7.1 Per-step encounter check (HGSS decomp, `encounter_check.c`)
Every step onto a grass tile (or water while surfing):
1. **Cool-down**: no check unless `encounterInhibitSteps > 3`; reset to 0 after each encounter → roughly the
   first ~4 steps after a battle are safe (where the counter is incremented was not found; **partly unconfirmed**).
2. `rate` = the map's grass rate (0–100), modified: abilities ×2 or ×½, Black Flute ×½, White Flute ×1.5,
   Cleanse Tag ×2/3. Cap 100.
3. **Roll 1 (gate)**: `gate = 40`; −20 when on foot and a helper check (`sub_0205DE98`, likely the running/walking state,
   **unconfirmed**) is false; +40 in very tall grass, else +30 on a bicycle; + a step-counter boost (+30 at ≥2, +40 at ≥3,
   +60 at ≥4 on `reverseTurnFrameSteps`, a counter reset on each encounter whose exact meaning is **unconfirmed**);
   cap 100. Pass if `rand(100) < gate`.
4. **Roll 2**: pass if `rand(100) < rate`. Encounter only if **both** pass.

Early route: Route 29 grass rate = **25** (Route 30 also 25). Effective per-step chance is therefore roughly
`gate% × 25%` = 5 % (gate 20) to 20 % (gate 80), i.e. one encounter every ~5–20 grass steps.
Design target: ~10 % per grass step (1 per ~10 steps) reproduces the feel.

### 7.2 Encounter slots (grass, 12 slots)
Roll `r = rand(100)`:

| Slot | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| % | 20 | 20 | 10 | 10 | 10 | 10 | 5 | 5 | 4 | 4 | 1 | 1 |
| r range | 0–19 | 20–39 | 40–49 | 50–59 | 60–69 | 70–79 | 80–84 | 85–89 | 90–93 | 94–97 | 98 | 99 |

Each slot has a fixed species and a single level (HGSS grass slots have min = max). A species' spread of levels
comes from appearing in several slots.

**Time of day (HGSS)**: each map stores three species lists for the 12 slots (levels shared):
Morning → morning list; Day **and Evening** → day list; Night (and late night) → night list.
(HGSS: morning 04:00–09:59, day 10:00–19:59, night 20:00–03:59 **(hour boundaries unconfirmed)**.)
Slots 2–5 (the four 10 % slots) can be swapped by the radio "Hoenn/Sinnoh Sound" or by a swarm — not needed for us.

### 7.3 Early route levels (HGSS Route 29, for scale)
| Time | Species mix | Levels |
|---|---|---|
| Morning/Day | bird 55 %, scout rodent 40 %, rat 5 % | 2–4 |
| Night | owl 85 %, rat 15 % | 2–4 |

Starter is Lv 5. First route wild levels 2–4, second route 2–4 (with 3–5-ish bugs), first gym area ~ 5–9.

### 7.4 Running away (Gen III–IV)
```
A = player's active creature's Speed (raw stat, no stages, paralysis ignored)
B = wild creature's Speed (raw); if B == 0 → 1   (Gen III–IV uses B directly, Gen I–II used B/4 mod 256)
C = number of escape attempts this battle, including this one
if A >= B: escape
F = floor(A * 128 / B) + 30 * C
if F > 255: escape   else escape if rand(0..255) < F
```
The 128 constant comes from a single (Japanese wiki) source; **unconfirmed** against Bulbapedia.
Failed escape uses the turn (the enemy attacks). Cannot run from trainer battles. Smoke Ball / Run Away: always escape.

---

## 8. Catching (Gen III–IV)

```
X = floor( floor( (3*M - 2*H) * C * Ball ) / (3*M) ) * Status       (floor every step; if X < 1 → 1)
if X >= 255: caught, no shakes
Y = floor( 1048560 / floor( sqrt( floor( sqrt( floor(16711680 / X) ) ) ) ) )   ≈ 65535 / (255/X)^(1/4)
4 shake checks: each rand(0..65535) < Y → shake; first failure → breaks free after that many shakes
all 4 pass → caught.   P(catch) = (Y/65536)^4 ≈ X/255
```
| Term | Value |
|---|---|
| M, H | max HP, current HP (full HP → factor 1/3; 1 HP → ≈ 1) |
| C | species catch rate 3..255 (early birds/rodents 255, starters 45) |
| Ball | Poké Ball 1, **Great Ball 1.5**, Ultra Ball 2 |
| Status | Sleep/Freeze **2**, Paralysis/Poison/Burn **1.5**, none 1 |

Shake display: 0–3 wobbles shown before break-out; 3 wobbles + "click" on success.
Gen IV has no critical captures (Gen V+). Trainer-owned creatures cannot be caught ("Don't be a thief!"; ball is used up? **unconfirmed** — in-game the ball is blocked).

Example: C = 255, full HP, Poké Ball → X = 85 → ≈ 33 %; at 1 HP → X ≈ 255 → ~100 %.

---

## 9. Trainers

### 9.1 Line of sight
- Each trainer has a facing direction and a **sight range in tiles** stored per trainer (straight line in the facing
  direction only; blocked by obstacles). Typical values 1–5 tiles; exact Gen IV maximum **unconfirmed**.
- Flow when the player steps into the line (and the trainer is undefeated):
  1. Player input locks; player stops at the end of the current step.
  2. "!" balloon pops above the trainer (≈ 1 s), trainer's encounter music starts.
  3. Trainer walks toward the player until adjacent; player turns to face the trainer.
  4. Intro text box → battle transition → battle.
  5. After a win: defeat text in battle, prize money; trainer is flagged defeated and never re-triggers
     (in HGSS some can rematch via phone — skip).
- Trainers who turn on a timer (spinners) check sight each time they face a new direction.
- Talking to an undefeated trainer from any side also starts the battle.

### 9.2 Prize money
```
Prize = BasePayout(trainer class) × Level of the trainer's LAST creature   (not the highest)
```
Amulet Coin ×2 (later). Double battle with two trainers = sum of both prizes. Gen IV base payouts per class
**unconfirmed** (Gen IV values appear to be ~4× the Gen III class bases, e.g. a Youngster ≈ 16; treat as unconfirmed).
Design default: weak classes 16, mid 24–48, rival/gym leader ≈ 80–100+.

### 9.3 Losing (whiting out)
- Triggered when every party creature has fainted (wild or trainer battle).
- **Money lost** (FRLG and Gen IV+): `lost = BadgeBase × level of the player's highest-level creature`, capped at what the player has.

| Badges | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|---|
| Base | 8 | 16 | 24 | 36 | 48 | 60 | 80 | 100 | 120 |

  (Lv 5 starter, 0 badges → lose 40.)
- Screen fades to black, BGM fades (20 frames), message "…whited out!", party is **fully healed**, player warps to the
  **blackout spawn** = last heal spot used (last Center healed at; at the start it is the home). Home spawn plays
  a "Mom" scene, otherwise the Center nurse scene (decomp `blackout.c`). The following creature is cleared and re-spawns.
- Defeated trainers stay defeated; undefeated ones keep waiting. The rival story battle does not end the game if lost
  (the first rival fight continues the story either way).

---

## 10. Overworld

| Topic | Rule |
|---|---|
| Grid | Strict tile grid, one tile per step, 4 directions. Gen IV art: 16×16 px tiles (DS units); Wildbound: 16×16 px recommended. |
| Walk speed | ≈ **3.75 tiles/s**: 16 frames/tile at 60 fps (Gen III, confirmed in pokeemerald) = 8 frames/tile at the DS's 30 fps **(Gen IV value unconfirmed)** |
| Run (Running Shoes, hold B) | ≈ **7.5 tiles/s** (8 frames/tile at 60 fps); surf uses run speed. Bike ≈ 2× run. |
| Tap vs hold | A short tap of a new direction turns the player in place without moving; holding moves. Pressing the direction already faced moves immediately. Turn takes ≈ a few frames (exact threshold **unconfirmed**; ~6–8 frames at 60 fps feels right). |
| Bump | Walking into a wall plays a bump sound and the walk animation in place, no movement. |
| Ledges | One-way: walking into the ledge from the high side jumps **2 tiles** (over the ledge onto the tile beyond) with a hop arc, shadow and sound; ~2× a step's duration. From below it is a wall. Whether a trainer's sight passes over a ledge is **unconfirmed**; letting it pass is a fine default. |
| Talking | Press A while facing an adjacent NPC → NPC turns to face the player, text box opens; A/B advance text. Counter-style NPCs (shop, nurse) are talked to across the counter (2 tiles). |
| Signs | Press A facing the sign (Gen IV signs are read from the front/below; some show automatically when walking onto them **(unconfirmed)**). |
| Doors | Stepping up into a door tile: door opens, player steps in, fade out, load interior, appear on the inside mat. Leaving: walking onto the exit mat in the exit direction warps outside, player appears on the door tile and steps out one tile. |
| Warps | Edge-of-map connections (seamless), mats/stairs (step on), caves (enter tile). Facing direction preserved. |
| Healing | Pokémon Center nurse: full HP, PP, status for the party; sets blackout spawn. Home: talking to Mom heals the party ("take a rest") in HGSS. |
| Poison outside battle | −1 HP / 4 steps, screen flash; cured at 1 HP in Gen IV. |

---

## 11. HGSS opening flow (as reference for our own beats)
1. **Home**: player wakes in their room upstairs. Downstairs, Mom gives the phone/map device (Pokégear), explains
   time/day, and the running ability (HGSS: Running Shoes are available from the start, Mom explains them
   **(exact moment unconfirmed)**). Talking to Mom later heals.
2. **Town**: a suspicious rival is seen peeking at the lab window (planted for later). Trying to leave town
   toward Route 29 without a creature → an NPC stops you and walks you back.
3. **Professor's lab**: the professor explains an errand (visit an acquaintance two routes away) and offers
   **three starters: grass, fire, water** (Lv 5). Choose one; the aide gives Potions. The friend/neighbour
   character is present.
4. **First route (Route 29)**: now allowed. The friend character meets you and demonstrates catching a wild
   creature (tutorial). Route 29 has tall grass, ledges (one-way shortcut back toward town) and **no trainers**.
   Next town: a guide gives a tour (map, Center, Mart), then the route north.
5. **Second route (Route 30)**: first trainers (a youngster type), two trainers mid-battle block a side path;
   the errand house at the end gives an egg; a famous professor gives the creature-dex.
6. **Return**: the phone rings (professor: "something terrible happened"). In the town you just passed, the
   **rival battles you** with the starter **strong against yours** (the one he stole from the lab), Lv 5.
   Losing still advances the story. At the lab, police ask the rival's name; you get Poké Balls.
7. **Gating**: early gating is by NPCs (can't leave without a creature), one-way ledges, the errand
   (the path past the second town is open, but story triggers come in order), then a tree/odd obstacle and the first gym.

**Following partner (HGSS)**: the first creature in the party walks one tile behind the player along the exact
path (stops when the player stops, hops ledges after the player). Pressing A while facing it shows a short
reaction line based on mood/location/time (happy, sleepy, found an item…), which can raise friendship. Large
creatures follow only outdoors. Only the lead party slot follows; what happens when the lead has fainted is
**unconfirmed** (a simple default: it goes back in its ball and nobody follows until the party changes).

---

## 12. Stat shapes for design

### 12.1 First-stage starters (Gen II reference, Gen IV values)
| Role | HP | Atk | Def | SpA | SpD | Spe | **Total** | Shape |
|---|---|---|---|---|---|---|---|---|
| Grass (leaf) | 45 | 49 | 65 | 49 | 65 | 45 | **318** | bulky defender |
| Fire (shrew) | 39 | 52 | 43 | 60 | 50 | 65 | **309** | fast special attacker |
| Water (croc) | 50 | 65 | 64 | 44 | 48 | 43 | **314** | physical bruiser |

Gen I starters use the same totals (318/309/314). All three: catch rate 45, Medium Slow, 87.5 % male.

### 12.2 Typical early wild creatures
| Role | HP | Atk | Def | SpA | SpD | Spe | Total |
|---|---|---|---|---|---|---|---|
| Worm bug (cocoon line) | 45 | 30 | 35 | 20 | 20 | 45 | 195 |
| Poison bug | 40 | 35 | 30 | 20 | 20 | 50 | 195 |
| Water newt | 55 | 45 | 45 | 25 | 25 | 15 | 210 |
| Scout rodent | 35 | 46 | 34 | 35 | 45 | 20 | 215 |
| Bat | 40 | 45 | 35 | 30 | 40 | 55 | 245 |
| Spider | 40 | 60 | 40 | 40 | 40 | 30 | 250 |
| Small bird | 40 | 45 | 40 | 35 | 35 | 56 | 251 |
| Rat | 30 | 56 | 35 | 25 | 35 | 72 | 253 |
| Owl | 60 | 30 | 30 | 36 | 56 | 50 | 262 |
| Ladybug | 40 | 20 | 30 | 40 | 80 | 55 | 265 |
| Wool sheep | 55 | 40 | 40 | 65 | 45 | 35 | 280 |
| Rock / tadpole / sprout (route 3+) | ≈40–50 | — | — | — | — | — | 300 |

Rule of thumb: route-1 commons 195–265, rarer early catches ~280–300, starters 309–318; evolved
first stage +~100–130 total, final stage ≈ 405–535.

---

## Notes for implementers

**What makes it feel right**
1. **Integer math, floor at every step**, and the 85–100 % random roll. Early fights feel "chunky" because
   level-5 numbers are tiny (stats ~10–12, HP ~20); 1-point differences matter. Never use floats for battle math.
2. **Crits ×2, 1/16 base**, and **STAB 1.5** — early fights are decided by these.
3. Early wild creatures open with **stat-lowering moves** (Growl/Tail Whip/Sand Attack). Get stages and the Gen III–IV
   accuracy table exactly right or the early game feels off.
4. **Encounter pacing**: no encounter in the first steps after a battle, then roughly one per 10 grass steps, and
   only on grass tiles. Slot weights 20/20/10/10/10/10/5/5/4/4/1/1 give a "common / uncommon / rare" feel.
5. **Movement**: exact grid, ~3.75 tiles/s walking, ~2× running, tap-to-turn. Input buffering of the next
   direction at the end of a step is what makes it feel smooth.
6. **Trainer "!" walk-up** with music sting; trainers stay beaten.
7. Starters are **Medium Slow**, which is *faster* than Medium Fast before ~Lv 68: early levels come quickly.

**Surprising details**
- Tackle is 35 power / 95 % accuracy in Gen IV (50/100 later); Vine Whip is 35 power / 15 PP.
- Bite is **physical** in Gen IV (Dark was special before), Gust/Ember/Water Gun special. Category is per move.
- Evasion and accuracy stages are **subtracted** into one stage (Gen III+); +4 accuracy = 2.5×.
- Paralysis **quarters** Speed (halved only from Gen VII); Electric types can be paralysed in Gen IV.
- Sleep 1–4 turns, confusion 1–4 turns with a **50 %** self-hit (33 % later).
- Poison outside battle cannot kill in Gen IV; the creature recovers at 1 HP.
- Prize money uses the trainer's **last** creature's level, not the highest.
- Whiteout money uses **badge count × your highest level**, not "half your money" (that was Gen I–III except FRLG).
- Exp in Gen IV does **not** scale with the winner's level; trainer battles give ×1.5.
- Running: if your Speed ≥ the wild creature's, escape is guaranteed; each failed try adds +30.
- Catch at full HP is only 1/3 as effective as at ~1 HP; sleep doubles it. Catch rate 255 + Poké Ball at full HP ≈ 33 %.
- HGSS evening uses the **day** encounter list.

---

## Sources
- Smogon, DPP damage formula: https://www.smogon.com/dp/articles/damage_formula
- Smogon, DPP stats: https://www.smogon.com/dp/articles/stats
- Smogon, DPP move priority: https://www.smogon.com/dp/articles/move_priority
- The Cave of Dragonflies: stats, stat stages, battle mechanics, status ailments, Gen III/IV capture
  (https://www.dragonflycave.com/mechanics/…)
- Serebii: DP AttackDex type pages (https://www.serebii.net/attackdex-dp/), experience (https://www.serebii.net/games/exp.shtml), Route 29 HGSS
- PokémonDB: natures, Gen II–V type chart, move effect chances, base stats
- PokéAPI: HGSS location-area data for Route 29/30 (encounter rate 25, slots, time conditions)
- pret/pokeheartgold decompilation: `src/field/encounter_check.c`, `src/blackout.c`
- Bulbapedia (via search snippets only; direct fetch blocked): black-out money table, prize money formula, sleep duration, experience formula
