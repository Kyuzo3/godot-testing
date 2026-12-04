class_name WildEncounters
extends RefCounted
## The per-step grass check of REFERENCE §7.1, with its cool-down counter.
## check() logs every grass step and returns the wild creature that appears, or null.

const SPECIES_DIR := "res://data/species/%s.tres"

## Grass steps since the last battle (§7.1 `encounterInhibitSteps`).
var steps_since_battle: int = 0


func reset(reason: String) -> void:
	steps_since_battle = 0
	Log.info("encounter", "cool-down reset (%s)" % reason)


func check(table: WildEncounterTable, rng: RandomNumberGenerator, hour: int, cell: Vector2i) -> Creature:
	steps_since_battle += 1
	if steps_since_battle <= table.safe_steps:
		Log.info("encounter", "grass step %s: cool-down %d/%d, no check" % [cell, steps_since_battle, table.safe_steps])
		return null
	var gate := rng.randi_range(0, 99)
	var roll := rng.randi_range(0, 99)
	var hit := gate < table.gate_percent and roll < table.rate
	Log.info("encounter", "grass step %s: gate %d<%d %s, rate %d<%d %s -> %s" % [cell,
		gate, table.gate_percent, "pass" if gate < table.gate_percent else "fail",
		roll, table.rate, "pass" if roll < table.rate else "fail", "ENCOUNTER" if hit else "nothing"])
	if not hit:
		return null
	var period := table.period(hour)
	var list := table.list_for(period)
	var r := rng.randi_range(0, maxi(table.weight_total() - 1, 0))
	var slot := table.slot_for(r)
	if slot >= list.size() or slot >= table.levels.size():
		push_error("[encounter] table has no species or level for slot %d (%s list)" % [slot, period])
		return null
	var species := load(SPECIES_DIR % list[slot]) as Species
	if species == null:
		push_error("[encounter] no species %s" % list[slot])
		return null
	var creature := Creature.create(species, table.levels[slot], rng)
	Log.info("encounter", "slot %d (r=%d, %s list, hour %d): %s Lv%d" % [slot, r, period, hour,
		species.display_name, creature.level])
	return creature
