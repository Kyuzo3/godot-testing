# Risk of Rain 2 Reference Numbers (Huntress, Stage 1)

Target feel: RoR2 stage 1 with the Huntress, on **Rainstorm** (difficulty 2), single player.
All names, art and maps in our game are our own. This sheet holds the real game's numbers only.

**Status column key**
- **wiki**: quoted from riskofrain2.wiki.gg (checked 2026-12-04).
- **derived**: computed by us from a wiki formula. The working is shown.
- **mod-page**: a "vanilla" value stated on a Thunderstore mod page, not on the wiki. Treat it as likely but secondary.
- **unconfirmed**: not found in any source. The value given is our best estimate. Playtest it.

**Units**
- Distances are in meters (m) and speeds in m/s. RoR2's Unity units are meters.
- Times are in seconds (s).
- Damage values are % of the attacker's *base damage* stat (for example, 150% = 1.5 × damage).
- "+X/lvl" is the flat amount added per level above 1.

**Main sources**
- H = https://riskofrain2.wiki.gg/wiki/Huntress
- DIR = https://riskofrain2.wiki.gg/wiki/Directors
- DIF = https://riskofrain2.wiki.gg/wiki/Difficulty
- TP = https://riskofrain2.wiki.gg/wiki/Teleporter
- MOD1 = https://thunderstore.io/c/riskofrain2/p/HIFU/HIFUHuntressTweaks/
- MOD2 = https://thunderstore.io/c/riskofrain2/p/Groove_Salad/HuntressRebalance/
- Each enemy and item has its own page: `https://riskofrain2.wiki.gg/wiki/<Name>`.

---

## 1. Huntress base stats

| Stat | Base (lvl 1) | Per level | Status | Source |
|---|---|---|---|---|
| Max health | 90 | +27 (+30%) | wiki | H |
| Health regen (Rainstorm) | 1.0 HP/s | +0.2 HP/s | wiki | H |
| Health regen (Drizzle / Monsoon) | 1.5 / 0.6 HP/s | +0.3 / +0.12 | wiki | H; difficulty regen multiplier is 1.5 / 1 / 0.6 (wiki/Health) |
| Damage | 12 | +2.4 (+20%) | wiki | H |
| Armor | 0 (Drizzle: 70) | 0 | wiki | H |
| Move speed | 7 m/s | 0 | wiki | H |
| Acceleration | 80 | – | wiki | H |
| Sprint multiplier | ×1.45 (sprint = 10.15 m/s) | – | wiki | wiki/Movement_Speed |
| Base crit chance | 1% | 0 | wiki | wiki/Critical_Strike |
| Base attack speed | 1.0 | 0 | wiki | wiki/Attack_Speed |
| Jump count | 1 | – | derived: Hopoo Feather grants "+1 maximum jump count", so the base is 1 | wiki/Hopoo_Feather |
| Jump power | ~15 m/s | – | **unconfirmed** | – |
| Gravity | ~30 m/s² | – | **unconfirmed** (RoR2 uses gravity much stronger than 9.81) | – |
| Jump height | ~3.75 m (= 15² / (2·30)) | – | **unconfirmed** (derived from the two values above) | – |

- Huntress can fire while sprinting (Agile skills; see §2). Sprint works only forward or forward-to-the-side, never backward (wiki tip, H).
- Armor formula: damage taken × `1 − armor/(100+|armor|)`. For negative armor, damage taken × `2 − 100/(100 − armor)` (wiki/Armor).

## 2. Huntress skills

Defaults: **Strafe**, **Laser Glaive**, **Blink**, **Arrow Rain**. The alternates are Flurry, Phase Blink and Ballista.

### 2a. Core numbers

| Skill | Damage | Proc coeff | Cooldown | Stocks | Range / target | Status / source |
|---|---|---|---|---|---|---|
| **Strafe** (primary, default) | 150% per arrow | 1.0 | none. Fires once per **0.5 s** at base attack speed (= 2/s) | – | Auto-locks the closest enemy within **60 m**. Arrow homes on the target and ignores terrain and cover. Can only fire while locked on. | wiki (H). MOD1 also gives vanilla as "2/s". |
| Flurry (primary) | 3 × 100% (6 arrows on a crit) | 0.7 per arrow | none. Fires once per **1.3 s** at base attack speed | – | Same 60 m lock-on; arrows home. Crit is rolled once, before firing. | wiki (H). **Conflict:** MOD1 gives vanilla fire rate as 0.7/s (≈1.43 s). MOD2 agrees with 1.3 s. |
| **Laser Glaive** (secondary, default) | 250% on first hit, then +10% per bounce | 0.8 per hit | **7 s** | 1 (stock count unconfirmed; the wiki lists none) | Needs a lock-on (60 m). Bounces **up to 6 times**. Passes through terrain. Bounce search range **35 m** (mod-page, MOD2). | wiki (H), mod-page for bounce range |
| **Blink** (utility, default) | – | – | **7 s** | 1 (unconfirmed) | Teleports in the **camera** direction, straight up and down included. Resets vertical momentum. | wiki (H) |
| Phase Blink (utility) | – | – | **2 s per charge** | **3** | Horizontal only, in the facing direction. Shorter than Blink. Resets vertical momentum. | wiki (H) |
| **Arrow Rain** (special, default) | 110% per hit × 19 hits = 2090% over 6 s. (The in-game "225%/s" text is wrong, per the wiki.) | **Conflict:** infobox 0.7; wiki tips 0.5; MOD1 vanilla 0.2; MOD2 vanilla 0.2 (raised to 0.5 by the mod) | **12 s** | 1 (unconfirmed) | Zone radius **7.5 m**; must target solid terrain. Slows enemies. | wiki (H). Pick **0.5** (**unconfirmed**): the wiki version history lists a 0.2 → 0.5 change, but the infobox says 0.7. |
| Ballista (special) | 3 × 900% | 1.0 per bolt | **12 s** | 1 (unconfirmed) | Teleports backward into the sky, then fires up to 3 energy bolts. | wiki (H) |

### 2b. Detailed behaviour

| Topic | Value | Status |
|---|---|---|
| Lock-on range (Strafe, Flurry, Glaive) | 60 m, nearest enemy | wiki |
| Lock-on cone angle | **20°** half-angle around the aim direction; the closest enemy inside the cone is picked | **unconfirmed**. The wiki says only "closest enemy within 60m". A guide calls the cone "pretty small". |
| Strafe / Flurry projectile | Homing arrow; ignores terrain on the way to the target | wiki |
| Arrow projectile speed | ~**150 m/s** (reads as near-instant at range) | **unconfirmed** |
| Glaive bounce damage growth | +10% per bounce. The wiki text does not say whether this is additive (250, 275, 300 ...) or multiplicative (250, 275, 302.5 ...). Use **multiplicative ×1.1 per bounce**. If 6 bounces means 7 hits in total (also an assumption), the last hit ≈ 443%. | wiki (rule) / **unconfirmed** (mode and hit count) |
| Glaive throw animation | 1.1 s (vanilla per MOD1 and MOD2). Blink or Arrow Rain can cancel its startup (wiki). | mod-page / wiki |
| Glaive travel speed | ~**60 m/s**, seeking | **unconfirmed** |
| Blink speed coefficient | 14 × move speed (vanilla per MOD1) | mod-page |
| Blink duration | **~0.2 s** → distance ≈ 14 × 7 × 0.2 ≈ **20 m** at base speed; it scales with move speed (wiki) | **unconfirmed** (duration) |
| Phase Blink distance | ~**10–12 m**, scales with move speed | **unconfirmed** |
| Huntress during Blink | Disappears (invisible), then reappears. Cannot attack during the teleport. | **unconfirmed** (wiki says only "Disappear and teleport") |
| Arrow Rain hop | Teleports Huntress up into the sky (works mid-air; extends jumps). Resets horizontal momentum. Height ~**10 m** | wiki (behaviour) / **unconfirmed** (height) |
| Arrow Rain aim | Enters targeting mode with a ground reticle and **auto-casts after 2 s**. Max aim range is unconfirmed (~**60 m**). | wiki / **unconfirmed** (range) |
| Arrow Rain zone | radius 7.5 m, lasts 6 s, 19 hits → one hit per ~**0.32 s** (6 / 19) | wiki / derived (tick) |
| Arrow Rain hitbox | A tall box aligned to the hit surface's normal (it stretches sideways if aimed at a wall) | wiki |
| Ballista window | Fire the 3 bolts within ~**3 s** or lose them. Bolts are hitscan. Range ~**200 m**. | **unconfirmed** |
| Attack speed effect | Shortens the Strafe interval (0.5 / AS) and the Flurry interval (1.3 / AS). Also speeds animations. **Does not** shorten cooldowns. | wiki (Attack_Speed: AS "mainly controls the animation duration"; cooldowns are only changed by cooldown items) |

### 2c. Sprinting

| Skill | Usable while sprinting? | Cancels sprint? | Status |
|---|---|---|---|
| Strafe, Flurry | Yes (Agile) | No | wiki |
| Laser Glaive | Yes (wiki tip) | No | wiki |
| Blink, Phase Blink | Yes (Agile) | No | wiki |
| Arrow Rain, Ballista | Yes (it can be pressed) | **Yes** | inferred: these are *not* marked Agile, and non-Agile skills end sprint in RoR2 |

## 3. General combat

| Rule | Value | Status / source |
|---|---|---|
| Crit damage | ×2.0 (200%) | wiki/Critical_Strike |
| Crit and procs | On-hit damage items crit only if the triggering hit crit. Proc coefficient does not scale crit chance. | wiki/Critical_Strike, wiki/Proc_Coefficient |
| Attack speed | Additive from 1.0; scales fire intervals and animations, not cooldowns | wiki |
| Out-of-combat regen | None in the base game. Only items add it (Cautious Slug: +3 HP/s once "out of danger" = **7 s without taking damage**). | wiki/Health |
| Burn | Disables health regen while active | wiki/Health |
| Fall damage | Based on **max health** only. **Non-lethal** on normal difficulties: Eclipse 3 / Artifact of Frailty make it "+100% and lethal", which implies the normal case is non-lethal. A double jump just before landing cancels it. | wiki (Eclipse, Hopoo_Feather) |
| Fall damage formula | Speed above a safe threshold (~jump power + 20 m/s ≈ 35 m/s), damage ≈ (excess / 60) × max HP, never lethal | **unconfirmed** |
| Jump count | 1 (+1 per Hopoo Feather) | derived |
| Enemy stat growth | +30% of base HP and +20% of base damage per level | wiki (DIF) |

### Level-up XP curve (wiki/Level)

Total XP to reach level L: `XP(L) = (4 / 0.11) × (1.55^(L−1) − 1)`. Inverse: `L = log_1.55(1 + 0.0275 × XP) + 1`. The player level cap is 94.

| Level | Total XP | XP for this level | Status |
|---|---|---|---|
| 2 | 20 | 20 | derived |
| 3 | 51 | 31 | derived |
| 4 | 99 | 48 | derived |
| 5 | 174 | 75 | derived |
| 6 | 289 | 115 | derived |
| 7 | 468 | 179 | derived |
| 8 | 745 | 277 | derived |
| 9 | 1175 | 430 | derived |
| 10 | 1842 | 666 | derived |
| 11 | 2874 | 1033 | derived |

- **What level-up does:** max HP, regen and damage grow by the per-level amounts in §1 (wiki). Level-up also triggers Warbanner (wiki/Items).
- **Is health restored on level-up?** Not stated on the wiki. Best value: no full heal; current HP rises by the max-HP gain. **unconfirmed**.
- XP is shared equally among all players. Kills by non-player sources (fall damage, fog) give no XP.
- Unspent gold converts to XP when the teleporter is activated (wiki/Gold, wiki/Level).

## 4. The Director

Source: DIR and DIF unless noted.

### 4a. Difficulty coefficient

```
playerFactor = 1 + 0.3 × (playerCount − 1)
timeFactor   = 0.0506 × difficultyValue × playerCount^0.2      # difficultyValue: Drizzle 1, Rainstorm 2, Monsoon 3
stageFactor  = 1.15 ^ stagesCompleted
coeff        = (playerFactor + timeInMinutes × timeFactor) × stageFactor
enemyLevel   = 1 + (coeff − playerFactor) / 0.33               # ambient level, cap 99
```

Solo Rainstorm, stage 1: `coeff = 1 + 0.1012 × minutes`, so `enemyLevel ≈ 1 + 0.307 × minutes`.
- At 5 min: coeff 1.51, enemy level ≈ 2.5.
- At 10 min: coeff 2.01, enemy level ≈ 4.1.

### 4b. Difficulty tiers (HUD bar)

Tier names in order: Easy, Medium (shown as "Normal" in one place on the wiki), Hard, Very Hard, Insane, Impossible, I SEE YOU, I'M COMING FOR YOU, HAHAHAHA.

The wiki gives no minute thresholds. If one tier equals one point of coeff, solo Rainstorm with no stages cleared gives about **9.9 minutes per tier**:

| Tier | Starts at (min) |
|---|---|
| Easy | 0 |
| Medium | 9.9 |
| Hard | 19.8 |
| Very Hard | 29.6 |
| Insane | 39.5 |
| Impossible | 49.4 |
| I SEE YOU | 59.3 |
| I'M COMING FOR YOU | 69.2 |
| HAHAHAHA | 79.1 |

- Status: **derived and unconfirmed**. Each stage cleared multiplies coeff by 1.15, so real runs reach each tier earlier.
- The same rule gives about 20 min per tier on Drizzle and about 6.6 min per tier on Monsoon.

### 4c. Continuous (combat) directors

```
creditsPerSecond = creditMultiplier × (1 + 0.4 × coeff) × (playerCount + 1) / 2
```

| Director | Credit mult | Spawn interval during a wave | Spawn interval between waves | Exp/reward mult | Initial credits |
|---|---|---|---|---|---|
| Fast | 0.75 | 0.1–1 s | 4.5–9 s **or** 3–4.5 s (**conflict**: the wiki lists both) | 0.2 | 0 |
| Slow | 0.75 | 0.1–1 s | 22.5–30 s | 0.2 | 0 |
| Teleporter (during the event) | 2.0 | – | – | 0.11 | 0 |

- Solo at coeff 1, each director earns 0.75 × 1.4 = **1.05 credits/s** (derived).
- If Fast and Slow run at the same time (assumed, **unconfirmed**), that is **~2.1/s combined**. At coeff 2 it becomes ~2.7/s combined.
- Card selection:
  - Spawns only cards it can afford, and picks the highest elite tier it can afford.
  - Rejects a card as "too cheap" if its credits exceed 6 × the elite-tier cost of that card, unless it is the most expensive card available.
  - A failed spawn spends nothing.
- Spawn caps:
  - A wave ends after **5** spawns, but the wiki's director table lists "max spawns 6 or 15" (**conflict**).
  - Map cap is **40** monsters.
  - The retarget timer picks a new player target every 1–10 s.

### 4d. Scene director (stage start)

| Item | Rule / value |
|---|---|
| Interactable credits | Map base, +50% per extra player. Titanic Plains **220**, Distant Roost **220**. |
| Monster credits | Map base × coeff (no player scaling; stage 1 uses the base). Titanic Plains **100**, Distant Roost **100**. |
| Monster rules | Never elite, never "too cheap"; stops at 40 monsters. Reward multiplier 0.0667 (one third of normal). |

### 4e. Spawn card costs (credits)

| Card | Cost | Card | Cost |
|---|---|---|---|
| Beetle | 8 | Small Chest | 15 |
| Lesser Wisp | 10 | Large Chest | 30 |
| Jellyfish | 10 | Category chest (Dmg/Heal/Util) | 15 |
| Lemurian | 11 | Multishop (white) | 20 |
| Stone Golem | 40 | Barrel / Equipment Barrel | 1 / 1 |
| Beetle Guard | 40 | Shrine of Chance / Blood / Mountain / Combat | 20 |
| Greater Wisp | 200 | Shrine of the Woods | 15 |
| Beetle Queen / Stone Titan / Wandering Vagrant | 600 | Shrine of Order | 30 |
| Scavenger (stage 6+) | 2000 | Gunner / Healing Drone | 15 |
| | | Missile Drone | 20 |
| | | 3D Printer (white) / Scrapper | 5 / 5 |

### 4f. Rewards

```
enemyXPReward   = coeff × monsterValue × rewardMultiplier
enemyGoldReward = 2 × coeff × monsterValue × rewardMultiplier
```

- monsterValue is the card cost × the elite cost multiplier.
- Worked examples (combat director, rewardMultiplier 0.2, coeff 1):

| Enemy | Gold | XP |
|---|---|---|
| Beetle | 3.2 | 1.6 |
| Lemurian | 4.4 | 2.2 |
| Stone Golem | 16 | 8 |

- Scene-director monsters give one third of that (a Beetle gives ~1.1 gold).
- The Teleporter Boss director's reward multiplier is listed as **0.02**. For a 600-credit boss at coeff 1 that gives only 24 gold and 12 XP. **Flagged:** this looks low, but it is the wiki value. Check it in playtest.

### 4g. Elites

| Tier | Cost mult | HP mult | Damage mult | When |
|---|---|---|---|---|
| Tier 1 | ×6 | 3, 4 or 5 (wiki lists all three) | ×2 | Any stage, once the director can afford 6 × cost (Beetle elite = 48 credits) |
| Tier 1 (Honor artifact) | ×3.5 | 1.5, 2.5 or 3.5 | ×1.5 | Only with the Honor artifact |
| Tier 2 | ×36 | ×18 | ×6 | Stage 6+ (second loop) |

- Elite affix names were not looked up.
- On stage 1, elites appear once the director bank can pay 6× a card's cost. Inferred: that means a few minutes in, and during the teleporter event (**unconfirmed**).

## 5. Stage 1 enemies

The first-stage maps (Titanic Plains, Distant Roost) both list Beetle, Lemurian, Lesser Wisp, Stone Golem, Greater Wisp and Jellyfish. Titanic Plains also has Hermit Crab (its stats are not covered here). Beetle Guard comes only with the Beetle Queen.

What can appear on stage 1:
- **At stage start** (scene director, 100 credits): Beetle, Lemurian, Lesser Wisp and Stone Golem. Jellyfish is **stage 2+ on Distant Roost** (wiki); its Titanic Plains timing is unconfirmed.
- **During play** (combat director): Greater Wisp (200 credits) only once the bank reaches 200, so it is rare early.

Stats below are at level 1. Per-level growth is +30% HP and +20% damage.

| Enemy | HP (+/lvl) | Dmg (+/lvl) | Armor | Speed (m/s) | Cost |
|---|---|---|---|---|---|
| Beetle | 80 (+24) | 12 (+2.4) | 0 | 6 | 8 |
| Lemurian | 80 (+24) | 12 (+2.4) | 0 | 7 | 11 |
| Lesser Wisp | 35 (+10) | 3.5 (+0.7) | 0 | 6 (flying) | 10 |
| Jellyfish | 60 (+18) | 5 (+1) | 0 | 10 (flying) | 10 |
| Stone Golem | 480 (+144) | 20 (+4) | 0 | 6.6 | 40 |
| Beetle Guard | 480 (+144) | 12 (+2.4) | 0 | 17 (wiki value; seems high) | 40 |
| Greater Wisp | 750 (+225) | 15 (+3) | 0 | 7 (flying) | 200 |

### Attacks

| Enemy | Attack | Damage | Range / area | Wind-up | Cooldown / notes |
|---|---|---|---|---|---|
| Beetle | Headbutt | 200%, proc 1.0 | 2 m melee | 1.5 s animation (scales with AS) | No cooldown |
| Lemurian | Fireball | 100% | Used at 15–30 m with line of sight. Projectile 45 m/s, lives 5 s. | 0.6 s charge, 0.5 s end lag | No cooldown |
| Lemurian | Bite (swipe) | 200% | Within 3–6 m | 1 s animation | 1 s |
| Lesser Wisp | 3 fireballs | 150% each (= 5.25 dmg at lvl 1), proc 0.33 | Flees within 20 m, strafes at 20–30 m, chases out to 40 m. **Conflict:** the wiki says both "damage falloff" and "hitscan regardless of distance". | Aims 1.6 s, 2 s end lag | 4 s |
| Jellyfish | Self-detonation (it dies) | 1200%, proc 2.0 | 10 m radius, sweet-spot falloff | 1 s | 5 s. "Dies" is inferred from the Self-Destruct class. |
| Stone Golem | Clap | 300% | 5.5 m radius; used within 6 m | 2 s animation | 1 s |
| Stone Golem | Laser | 250% | Used at 10–45 m with line of sight. 4 m blast, force 5000. | Tracks for 3 s, 2 s end lag | 5 s |
| Beetle Guard | Ground Slam | 440% | Used within 10 m | 2.7 s animation | 3 s |
| Beetle Guard | Sunder | 300% | Used at 10–40 m. Spike wave travels 40 m/s for 1.5 s (60 m). | 2.05 s | 8 s, 2 charges |
| Greater Wisp | 2 fireballs | 300% each | Used at 15–50 m. 7 m blast. | 2 s charge | 3 s |

- Beetle Guard is stunned by any single hit over 15% of its max HP.

## 6. Teleporter event

Source: TP and DIR.

| Rule | Value | Status |
|---|---|---|
| Charge time | **90 s** minimum, with all living players inside | wiki |
| Radius | ~120 m diameter = **60 m radius**. Eclipse 2 and Focused Convergence shrink it by 50%. | wiki |
| Leaving the radius | Charge rate = fraction of living players inside. Solo and outside means the charge **pauses** (wiki: "does not charge"). Progress is kept (inferred, **unconfirmed**). | wiki / inferred |
| At 99% | Natural monster spawning stops for the stage | wiki |
| Boss director | One burst of `600 × sqrt(coeff) × (1 + mountainShrines)` credits. Ignores the enemy cap; max 6 spawns. Boss HP × number of living players. | wiki |
| Continuous teleporter director | Credit mult 2.0 → solo ~2.8 credits/s at coeff 1 | wiki / derived |
| Boss spawn delay | "after a short delay", ~2–3 s | **unconfirmed** |

### Stage 1 boss candidates (600 credits each)

| Boss | HP (+/lvl) | Dmg (+/lvl) | Armor | Speed (m/s) |
|---|---|---|---|---|
| Beetle Queen | 2100 (+630) | 25 (+5) | 20 | 6 |
| Stone Titan | 2100 (+630) | 40 (+8) | 20 | 5 |
| Wandering Vagrant | 2100 (+630) | 6.5 (+1.3) | 15 | 6 (flying) |

| Boss | Attack | Details | Cooldown |
|---|---|---|---|
| Beetle Queen | Acid Shot | 6 balls × 130% in a 30° arc at 50 m/s. 6 m blast. Leaves acid pools: 26% per 0.5 s for 15 s. 2 s wind-up. Used within 80 m with line of sight. | 10 s, 3 charges |
| Beetle Queen | Beetle spit | Homing flyers that apply Beetle Juice (−5% speed, damage and attack speed per stack). Used under 75% HP. | 20 s |
| Beetle Queen | Summon | 2 Beetle Guards. Used at 10–130 m. | 28 s |
| Stone Titan | Fist | 100% in a 5.5 m area. Tracks 0.5 s, lands 1.5 s later. | 10 s |
| Stone Titan | Laser beam | 24 ticks × 12.5% over 3 s (proc 0.15). 3 s charge. Used at 20–80 m, under 95% HP. | 20 s |
| Stone Titan | Rock turret | 13 homing lasers × 30%, 1 per 1.5 s, lasts 25 s. Used under 60% HP. | 40 s |
| Wandering Vagrant | Orb volley | 6 × 400%, 8 m blasts, 80 m/s. Used at 15–100 m. | 10 s |
| Wandering Vagrant | Tracking bomb | 600%, 15 m blast. Moves 10 m/s; has 75 HP and can be shot down. 2 s charge. | 12 s |
| Wandering Vagrant | Genesis Supernova | 2000%, **80 m** radius. 4 s charge. Used under 25% HP. | 15 s |

- Beetle Queen's Acid Shot ends with 2 s of end lag.
- Stone Titan's Fist has 4.2 s of end lag.

### Boss kill and completion

- **Boss killed:** one random **Uncommon (green)** item drops from the teleporter per player (+100% per Shrine of the Mountain). If the boss has a boss item, each drop has a 15% chance to be that item instead: Beetle Queen → Queen's Gland, Stone Titan → Titan's Knurl (the Titan's item is unconfirmed).
- **Completion** needs both: the boss is dead **and** the charge is at 100%. Then pressing E on the teleporter moves to the next stage (wiki).
- **Charge done but boss alive:** the teleporter stays at 100% and cannot be used until all boss-group monsters die. A "kill the remaining enemies" style objective shows. **unconfirmed** (the wiki does not say).
- Remaining non-boss enemies when the event completes: best value is that they stay alive. **unconfirmed**.

## 7. Economy and items

### 7a. Chests

| Chest | Base cost ($) | Common | Uncommon | Legendary | Source |
|---|---|---|---|---|---|
| Chest (small) | 25 | 79.2% | 19.8% | 0.99% | wiki/Chest |
| Large Chest | 50 | 0% | 80% | 20% | wiki/Chest |
| Legendary Chest | 400 (stage 4+) | – | – | 100% | search snippet whose source game is uncertain (the same snippet gave small chests as $30); **unconfirmed** |

- Cost scaling: `cost = baseCost × coeff^1.25` (DIF).
  - At coeff 1.5 (~5 min): small chest $41, large chest $83.
  - At coeff 2: small chest $59, large chest $119.
- **Starting gold:** **$15**. **unconfirmed** (no source found).
- **Gold → XP:** unspent gold converts to XP at 2:1 when the teleporter is activated.

### 7b. Common (white) items

| Item | Effect (1 stack, +per extra stack) | Stacking | On-hit? |
|---|---|---|---|
| Soldier's Syringe | +15% attack speed (+15%) | linear | no |
| Lens-Maker's Glasses | +10% crit chance (+10%) | linear | no |
| Paul's Goat Hoof | +14% move speed (+14%) | linear | no |
| Tougher Times | 15% (+15%) block chance. Real chance = `1 − 1/(1 + 0.15n)`. | hyperbolic | no |
| Bustling Fungus | (Trigger condition, standing still, is unconfirmed.) Heal 4.5% (+2.25%) max HP/s in a 3 m (+1.5 m) zone | linear | no |
| Monster Tooth | On kill: healing orb for 8 HP + 2% (+2%) max HP | linear | no (on kill) |
| Crowbar | +75% (+75%) damage to enemies above 90% HP | linear | no (conditional) |
| Tri-Tip Dagger | 10% (+10%) chance to bleed for 240% base damage over 3 s | linear | **yes** |
| Sticky Bomb | 5% (+5%) chance to attach a bomb for 180% TOTAL damage | linear | **yes** |
| Gasoline | On kill: ignite enemies in 12 m (+4 m) for 150% base damage, plus burn 150% (+75%) | linear | no (on kill) |
| Armor-Piercing Rounds | +20% (+20%) damage to bosses | linear | no |
| Bundle of Fireworks | 8 (+4) fireworks × 300% when opening an interactable | linear | no |
| Cautious Slug | +3 (+3) HP/s regen after 7 s without damage | linear | no |
| Energy Drink | +25% (+25%) sprint speed | linear | no |
| Focus Crystal | +20% (+20%) damage to enemies within 13 m | linear | no |
| Warbanner | On level-up or teleporter start: banner with 16 m (+8 m) radius, +30% attack and move speed | linear | no |
| Topaz Brooch | On kill: 15 (+15) temporary barrier | linear | no |
| Personal Shield Generator | Shield = 8% (+8%) max HP | linear | no |
| Stun Grenade | 5% (+5%) chance to stun 2 s | hyperbolic | **yes** |
| Repulsion Armor Plate | −5 (+5) flat damage per hit (minimum 1) | linear | no |

### 7c. Uncommon (green) items

| Item | Effect (1 stack, +per extra stack) | Stacking | On-hit? |
|---|---|---|---|
| Hopoo Feather | +1 (+1) jump | linear | no |
| Ukulele | 25% chance: chain lightning for 80% TOTAL to 3 (+2) targets within 20 m (+2 m). Lightning proc 0.2. | linear | **yes** |
| AtG Missile Mk. 1 | 10% chance: missile for 300% (+300%) TOTAL. Missile proc 1.0. | linear | **yes** |
| Predatory Instincts | +5% crit (unconfirmed). Crits give +12% attack speed, capped at 36% (+24%). | linear | crit-trigger |
| Harvester's Scythe | +5% crit. Crits heal 8 (+4) HP. | linear | crit-trigger |
| Kjaro's Band | Hits that deal ≥400% damage spawn a fire tornado for 300% (+300%) TOTAL. 10 s recharge. | linear | **yes** (threshold) |
| Runald's Band | Hits that deal ≥400% damage: ice blast, 80% slow for 3 s (+3 s), 250% (+250%) TOTAL. 10 s recharge. | linear | **yes** (threshold) |
| Leeching Seed | Each hit heals 1 (+1) HP × proc coefficient | linear | **yes** |
| Wax Quail | Jumping while sprinting boosts you forward 10 m (+10 m) | linear | no |
| Old Guillotine | Instantly kills elites below 13% (+13%) HP | hyperbolic | no |
| Red Whip | +30% (+30%) move speed out of combat | linear | no |
| Will-o'-the-wisp | On kill: lava pillar, 12 m (+2.4 m) radius, 350% (+280%) base damage | linear | no (on kill) |
| Berzerker's Pauldron | 4 kills within 1 s: frenzy for 6 s (+4 s), +50% move speed, +100% attack speed | linear | no |
| Infusion | +1 (+1) permanent max HP per kill, up to 100 (+100) | linear | no |
| Death Mark | Enemies with 4+ debuffs (threshold unconfirmed) take +50% damage for 7 s (+7 s) | linear | no |
| Chronobauble | On hit: −60% move speed for 2 s (+2 s) | linear | **yes** |

- Kjaro's Band and Runald's Band: the ≥400% trigger threshold is from the item text, which was only partly quoted. Confirm on wiki/Kjaro's_Band and wiki/Runald's_Band.

### 7d. Proc coefficient rules (wiki/Proc_Coefficient)

- For chance-based on-hit items: **effective chance = item chance × skill proc coefficient**. It can also scale duration (for example, bleed duration = 3 s × proc).
- Huntress hit proc coefficients:

| Skill | Proc coeff | Example: Ukulele 25% becomes |
|---|---|---|
| Strafe | 1.0 | 25% |
| Flurry | 0.7 | 17.5% per arrow |
| Glaive | 0.8 per bounce | 20% per bounce |
| Arrow Rain | 0.5 per tick (disputed, see §2) | 12.5% per tick |
| Ballista | 1.0 | 25% |

- An item's own hits have their own proc coefficient, so chains are limited. Ukulele lightning is 0.2, AtG missile 1.0, Sticky Bomb 0.
- Gasoline, Kjaro's Band, Runald's Band, bleed and burn are **0.0** and never chain.
- Proc coefficient does **not** scale crit chance. Healing items (Leeching Seed) scale with the proc coefficient.

## 8. Map scale (Titanic Plains)

| Topic | Value | Status |
|---|---|---|
| Size | ~300–400 m across the playable area, with large open grassland, arches and rock rings. Two variants (original and altered). | **unconfirmed** |
| Chests per stage | 220 interactable credits ÷ 15–30 per chest, shared with shrines, drones, barrels and printers → typically **~6–10 chests** (mostly small) plus 3–6 other interactables | derived / **unconfirmed** |
| Teleporter spots | ~**5–7** predefined spots; one is chosen per load | **unconfirmed** |
| Newt Altars | 3 possible spots (original variant), 4 (altered variant) | wiki |

---

## Notes for implementers

**What matters most for feel**
1. **Strafe:** 150% every 0.5 s with homing, a 60 m lock and a narrow cone, usable while sprinting. Huntress kites at 10.15 m/s sprint while auto-firing. This is the core loop. Get the target picker and the sprint-fire together first.
2. **Mobility timing:**
   - Blink: a near-instant ~20 m teleport in the camera direction, 7 s cooldown, kills vertical momentum.
   - Arrow Rain: the up-teleport resets horizontal momentum. Speedrunners chain it with Blink.
3. **Enemy pressure:**
   - Lemurian fireballs: 0.6 s tell, 45 m/s.
   - Stone Golem laser: 3 s track, then a 4 m blast.
   - Jellyfish: 1200% detonation, which hurts at 90 HP.
4. **Director rate:**
   - About 2 credits/s solo at the start, if both directors run. That is roughly one Beetle every 4 s, arriving in waves (derived).
   - Difficulty climbs ~10% per minute on Rainstorm, and enemy level rises by 1 every ~3.3 min.
5. **Chest pacing:** $25 chests against ~3–4 gold per early kill means roughly one chest per 6–8 kills. Cost scales as coeff^1.25, slightly faster than gold (coeff¹), which pushes the player to keep moving.

**Surprises**
- Arrow Rain's in-game tooltip is wrong (the wiki says 2090% total). Its proc coefficient is disputed (0.2 / 0.5 / 0.7).
- Attack speed never touches cooldowns. Only Strafe and Flurry fire rate and animations scale with it.
- No natural out-of-combat regen exists. Fall damage is non-lethal on Rainstorm.
- The teleporter boss HP multiplies by the number of living players. The boss-director reward multiplier is only 0.02.
- Laser Glaive passes through terrain.
- Beetle Guard's 17 m/s wiki speed looks odd; verify it before copying.
- A Tier-1 elite costs 6× and has ~4× HP and 2× damage.

**Unconfirmed values to tune in playtest**
- Movement: lock-on cone (20°), jump power and gravity, fall damage formula.
- Huntress skills: Blink and Phase Blink distances, Arrow Rain hop height and aim range, Ballista window, arrow and glaive speeds.
- Level-up heal, starting gold.
- Teleporter: boss-alive behaviour.
- Map: size, chest count, teleporter spots.

---

## 9. Engineer (our Fabricator)

Sources: E = https://riskofrain2.wiki.gg/wiki/Engineer, T = https://riskofrain2.wiki.gg/wiki/TR12_Gauss_Auto-Turret, MOD3 = https://thunderstore.io/c/riskofrain2/p/SeekingUpdates/HIFUEngineerTweaks/ (vanilla values read from its "X => Y" changes). Checked 2026-12-04. Status keys as at the top.

Our names: Fabricator (hero), Ricochet Grenades, Tripwire Mines, Ward Dome, Bolt Sentry. Files are in `heroes/engineer/`.

### 9a. Base stats

| Stat | Value | Status | Tuned in |
|---|---|---|---|
| Max health | 130 (+39/lvl) | wiki (E) | `engineer_stats.tres` max_health, max_health_per_level |
| Regen (Rainstorm) | 1.0 HP/s (+0.2/lvl) | wiki (E) | regen, regen_per_level |
| Damage | 14 (+2.8/lvl) | wiki (E) | damage, damage_per_level |
| Armor | 0 | wiki (E) | armor |
| Move speed | 7 m/s | wiki (E) | move_speed |
| Movement, jump, camera | same as the Ranger | inferred | `engineer_tuning.tres` (HeroTuning defaults) |

### 9b. Skills

| Skill | Number | Value | Status | Tuned in (`heroes/engineer/`) |
|---|---|---|---|---|
| Bouncing Grenades (primary) | Damage per grenade | 100%, proc 1.0 | wiki (E) | `grenades.tres` damage_coefficient, proc_coefficient |
| | Max grenades | 8 | wiki (E) | max_grenades |
| | Grenades at a tap | 1 | **unconfirmed** | min_grenades |
| | Full charge time | 2 s | wiki (E) | charge_time |
| | Fires itself after | 3 s of holding | wiki (E) | auto_fire_time |
| | Burst duration | 0.7 s at attack speed 1 | wiki (E) | fire_duration |
| | Blast radius | 3.5 m | wiki (E); MOD3 confirms vanilla 3.5 m | blast_radius |
| | Spread | 2° random cone | **unconfirmed** (no source gives it) | spread_degrees |
| | Bounces off the world | 2, then blows up on the next contact; blows up at once on an enemy | **unconfirmed** | max_bounces, bounce_keep |
| | Speed / gravity / fuse | 40 m/s, 20 m/s², 2 s | **unconfirmed** | speed, gravity, fuse |
| Pressure Mines (secondary) | Damage | 300% weakly armed, 900% fully armed, no falloff, proc 1.0 | wiki (E) | `mines.tres` weak_coefficient, damage_coefficient |
| | Cooldown / charges | 8 s, 4 charges | wiki (cooldown, E); mod-page (4 charges, MOD3) | cooldown, stocks |
| | Max out at once | 4 (the oldest goes) | wiki (E: "Can place up to 4") | max_active |
| | Trigger radius, full arm | 7.5 m | wiki (E) | full_trigger_radius |
| | Trigger radius, weak arm | 3 m | **unconfirmed** | weak_trigger_radius |
| | Arm times | weak 0.5 s, full 3 s after landing | **unconfirmed** (wiki: "a few seconds") | weak_arm_time, full_arm_time |
| | Blast radius | 8 m | **unconfirmed** (kept ≥ the trigger radius so the trigger is always hit) | blast_radius |
| | Throw | 25 m/s + 4 m/s up, 25 m/s² gravity; sticks to the world, passes enemies | **unconfirmed** (wiki: does not stick to enemies) | throw_speed, throw_lift, gravity |
| Bubble Shield (utility) | Cooldown | 25 s, 1 charge | wiki (E) | `dome.tres` cooldown, stocks |
| | Duration / radius | 15 s, 10 m | wiki (E); MOD3 confirms both | duration, radius |
| | Max out at once | 1 | wiki (E) | max_active |
| | Blocks | enemy shots and hits coming in from outside; shots from inside go out; enemies that walk in can hit | wiki (E) | `dome.gd` |
| | Warning flash | last 2 s | wiki (behaviour) / **unconfirmed** (time) | warn_time |
| | Placement | on the ground under the crosshair, up to 12 m away (RoR2 throws it) | **unconfirmed** | place_range |
| TR12 Gauss Auto-Turret (special) | Cooldown / charges | 30 s, 2 charges | wiki (T) | `sentry.tres` cooldown, stocks |
| | Max out at once | 2 (a third removes the oldest) | wiki (cap, T) / **unconfirmed** (what a third does) | max_active |
| | Health | 130 (+39/lvl) | wiki (T) | `sentry_stats.tres` max_health |
| | Regen (Rainstorm) | 1.0 (+0.2/lvl) | derived: the wiki lists 1.5 (+0.3), the same figure it gives for the Engineer on Drizzle; ×1/1.5 for Rainstorm | `sentry_stats.tres` regen |
| | Damage stat | 16 (+3.2/lvl) | wiki (T) | `sentry_stats.tres` damage |
| | Shot | 70% per shot, proc 1.0, every 0.35 s (≈3/s, ≈200%/s) | wiki (T notes; the tooltip says 100%) | damage_coefficient, proc_coefficient, shot_interval |
| | Range | targets within 60 m; shots reach 200 m | wiki (T) | target_range, shot_range |
| | Items | copies all the Engineer's items when placed; later pickups only reach a new turret | wiki (T) | `sentry.gd` _copy_items |
| | Level | follows its builder | inferred | `sentry.gd` _follow_level |
| | Placement | on the ground under the crosshair, up to 12 m away (RoR2 uses a blueprint) | **unconfirmed** | place_range |
| | Shot falloff | not modelled | wiki says default falloff applies | – |
