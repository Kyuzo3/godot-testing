# Roster

Numbers live in `data/species/<id>.tres` and `data/moves/<id>.tres`. Pictures are painted by
`data/art/make_art.gd` (run it, then import):

```
godot --headless --path . --script res://data/art/make_art.gd
```

## Species

Stats: HP / Atk / Def / SpA / SpD / Spe. EV yield in the same order. Growth: MS = Medium Slow, MF = Medium Fast.

| Species | Types | Stats | Total | Growth | Catch | Exp | EVs | Learnset (to Lv 15) |
|---|---|---|---|---|---|---|---|---|
| Leafawn | Grass | 45/49/65/49/65/45 | 318 | MS | 45 | 64 | 1 SpD | 1 Tackle, 1 Growl, 7 Tendril, 10 Drowsy Dust, 13 Leaf Cutter |
| Emberkit | Fire | 39/52/43/60/50/65 | 309 | MS | 45 | 62 | 1 Spe | 1 Scratch, 1 Stare Down, 4 Smoke Puff, 8 Ember, 12 Quick Dash |
| Ripplet | Water | 50/65/64/44/48/43 | 314 | MS | 45 | 63 | 1 Atk | 1 Scratch, 1 Tail Flick, 7 Spray, 11 Gnaw, 15 Scowl |
| Peckit | Normal/Flying | 40/45/40/35/35/56 | 251 | MS | 255 | 50 | 1 Spe | 1 Peck, 5 Kick Dirt, 9 Gust, 13 Quick Dash |
| Nibblet | Normal | 30/56/35/25/35/72 | 253 | MF | 255 | 51 | 1 Spe | 1 Tackle, 1 Tail Flick, 4 Quick Dash, 10 Gnaw, 15 Fang Snap |
| Squirmle | Bug | 45/30/35/20/20/45 | 195 | MF | 255 | 53 | 1 HP | 1 Tackle, 1 Silk Spray, 6 Leech Bite, 12 Toughen |
| Dozemoth | Bug/Poison | 40/35/30/50/50/45 | 250 | MF | 190 | 54 | 1 SpD | 1 Tackle, 1 Whine Buzz, 5 Venom Prick, 8 Drowsy Dust, 11 Mind Pulse, 14 Toxic Dust |
| Puffhog | Normal | 45/40/45/40/45/30 | 245 | MF | 225 | 55 | 1 Def | 1 Tackle, 1 Curl Up, 5 Growl, 8 Tumble, 12 Quill Volley |
| Zaplet | Electric | 35/40/32/58/45/70 | 280 | MF | 120 | 60 | 1 Spe | 1 Jolt, 1 Growl, 5 Tail Flick, 9 Static Field, 13 Quick Dash |

Learnsets are listed in level order: `Creature.create` keeps the last four moves in list order.

## Moves

Cat: P physical, S special, — status. Acc 0 = never misses (self-targeting moves).

| Move | Type | Cat | Pow | Acc | PP | Effect | Modelled on |
|---|---|---|---|---|---|---|---|
| Tackle | Normal | P | 35 | 95 | 35 | — | Tackle |
| Scratch | Normal | P | 40 | 100 | 35 | — | Scratch |
| Peck | Flying | P | 35 | 100 | 35 | — | Peck |
| Quick Dash | Normal | P | 40 | 100 | 30 | priority +1 | Quick Attack |
| Fang Snap | Normal | P | 80 | 90 | 15 | flinch 10 % | Hyper Fang |
| Quill Volley | Normal | P | 15 | 85 | 20 | hits 2–5 times | Fury Attack |
| Tumble | Rock | P | 30 | 90 | 20 | rollout, 5 turns | Rollout |
| Gnaw | Dark | P | 60 | 100 | 25 | flinch 30 % | Bite |
| Tendril | Grass | P | 35 | 100 | 15 | — | Vine Whip |
| Leaf Cutter | Grass | P | 55 | 95 | 25 | high crit (+1) | Razor Leaf |
| Leech Bite | Bug | P | 20 | 100 | 15 | drain 50 % | Leech Life |
| Venom Prick | Poison | P | 15 | 100 | 35 | poison 30 % | Poison Sting |
| Ember | Fire | S | 40 | 100 | 25 | burn 10 % | Ember |
| Spray | Water | S | 40 | 100 | 25 | — | Water Gun |
| Gust | Flying | S | 40 | 100 | 35 | — | Gust |
| Mind Pulse | Psychic | S | 50 | 100 | 25 | confuse 10 % | Confusion |
| Jolt | Electric | S | 40 | 100 | 30 | paralyse 10 % | ThunderShock |
| Growl | Normal | — | — | 100 | 40 | foe Atk −1 | Growl |
| Tail Flick | Normal | — | — | 100 | 30 | foe Def −1 | Tail Whip |
| Stare Down | Normal | — | — | 100 | 30 | foe Def −1 | Leer |
| Smoke Puff | Normal | — | — | 100 | 20 | foe accuracy −1 | Smokescreen |
| Kick Dirt | Ground | — | — | 100 | 15 | foe accuracy −1 | Sand Attack |
| Scowl | Normal | — | — | 90 | 10 | foe Spe −2 | Scary Face |
| Curl Up | Normal | — | — | 0 | 40 | self Def +1 (doubles Tumble) | Defense Curl |
| Toughen | Normal | — | — | 0 | 30 | self Def +1 | Harden |
| Whine Buzz | Normal | — | — | 55 | 20 | confuse | Supersonic |
| Silk Spray | Bug | — | — | 95 | 40 | foe Spe −1 | String Shot |
| Drowsy Dust | Grass | — | — | 75 | 15 | sleep | Sleep Powder |
| Toxic Dust | Poison | — | — | 75 | 35 | poison | Poison Powder |
| Static Field | Electric | — | — | 100 | 20 | paralyse | Thunder Wave |

## How the move fields are used

- `stat_changes`: key is `Types.Stat` (1 Atk … 5 Spe) or 6 accuracy / 7 evasion; value is stages (−6..6).
  `effect_target` SELF for Curl Up and Toughen, FOE otherwise.
- `effect_chance`: 100 for status moves and guaranteed effects; the % chance for secondary effects.
- `effect_amount`: MULTI_HIT = most hits (5), DRAIN = percent of damage healed (50),
  ROLLOUT = turns locked in (5). Unused (0) for the rest.
- `crit_stage`: Leaf Cutter is 1; all others 0.
- Not modelled (no `Effect` kind for them): trapping, Pursuit-style switching hits, crit-raising
  moves like Focus Energy. None of the learnsets need them.
