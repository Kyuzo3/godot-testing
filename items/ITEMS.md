# Items

Our names for the items, and the effect from `design/REFERENCE.md` §7 each one copies.
Numbers live in `items/data/<id>.tres`; the effect code is in `items/effects/`.

| Item | Rarity | Effect (1 copy, + per extra copy) | Stacking | Script |
|---|---|---|---|---|
| Taut Bowstring | common | +15% attack speed (+15%) | linear | `stat_item.gd` |
| Farsight Monocle | common | +10% crit chance (+10%) | linear | `stat_item.gd` |
| Hare's Foot | common | +14% move speed (+14%) | linear | `stat_item.gd` |
| Lucky Button | common | 15% block chance | hyperbolic | `block_item.gd` |
| Splitting Wedge | common | +75% (+75%) damage to enemies above 90% health | linear | `damage_bonus_item.gd` |
| Colossus Bane | common | +20% (+20%) damage to bosses | linear | `damage_bonus_item.gd` |
| Ember Prism | common | +20% (+20%) damage to enemies within 13 m | linear | `damage_bonus_item.gd` |
| Thorn Barb | common | 10% (+10%) on-hit chance to bleed for 240% base damage over 3 s | linear | `bleed_item.gd` |
| Clinging Charge | common | 5% (+5%) on-hit chance to stick a charge for 180% of the hit | linear | `sticky_bomb_item.gd` |
| Hunter's Trophy | common | Kills drop an orb healing 8 + 2% (+2%) max health | linear | `heal_orb_item.gd` |
| Pitch Jar | common | Kills burst in 12 m (+4 m) for 150% base damage, burn 150% (+75%) | linear | `ignite_on_kill_item.gd` |
| Resting Moss | common | +3 (+3) HP/s after 7 s without damage | linear | `safe_regen_item.gd` |
| Gull Plume | uncommon | +1 (+1) jump | linear | `stat_item.gd` |
| Storm Lyre | uncommon | 25% on-hit chance: lightning to 3 (+2) enemies in 20 m (+2 m) for 80% of the hit, proc 0.2 | linear | `chain_lightning_item.gd` |
| Seeker Pod | uncommon | 10% on-hit chance: missile for 300% (+300%) of the hit, proc 1.0 | linear | `missile_item.gd` |
| Bloodthirst Hook | uncommon | +5% crit; crits heal 8 (+4) x proc | linear | `crit_heal_item.gd` |
| Leech Vine | uncommon | Hits heal 1 (+1) x proc | linear | `heal_on_hit_item.gd` |
| Frenzy Totem | uncommon | +5% crit; crits stack +12% attack speed, up to 36% (+24%) | linear | `crit_frenzy_item.gd` |

Chests: **Supply Cache** ($25, 79.2 / 19.8 / 0.99%) and **Sealed Strongbox** ($50, 0 / 80 / 20%).
There are no legendary items yet: a legendary roll drops an uncommon and logs it.
