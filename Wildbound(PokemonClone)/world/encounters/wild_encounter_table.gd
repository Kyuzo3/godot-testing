class_name WildEncounterTable
extends Resource
## The wild creatures in one map's tall grass (REFERENCE §7). Set it on the map's `encounters`.
## 12 slots: each slot has a level and, per time of day, a species id (data/species/<id>.tres).

@export_group("Rate")
## The map's grass rate, 0-100: the second roll of §7.1 passes when rand(100) < rate. Early routes use 25.
@export_range(0, 100) var rate: int = 25
## The first roll of §7.1 (the "gate"): passes when rand(100) < gate. 40 with rate 25 gives ~10% per grass step.
@export_range(0, 100) var gate_percent: int = 40
## Grass steps after a battle with no check at all (§7.1 cool-down: a check needs more than this many).
@export_range(0, 20) var safe_steps: int = 3

@export_group("Slots")
## Chance weight of each slot, in percent (§7.2): 20/20/10/10/10/10/5/5/4/4/1/1.
@export var slot_weights: PackedInt32Array = [20, 20, 10, 10, 10, 10, 5, 5, 4, 4, 1, 1]
## Level of each slot.
@export var levels: PackedInt32Array = [2, 3, 2, 3, 3, 4, 2, 4, 3, 4, 4, 4]
## Species id per slot in the morning.
@export var morning: Array[StringName] = []
## Species id per slot by day and in the evening (HGSS uses the day list in the evening).
@export var day: Array[StringName] = []
## Species id per slot at night.
@export var night: Array[StringName] = []

@export_group("Time of day")
## Hour the morning list starts.
@export_range(0, 23) var morning_from: int = 4
## Hour the day list starts.
@export_range(0, 23) var day_from: int = 10
## Hour the night list starts.
@export_range(0, 23) var night_from: int = 20


## "morning", "day" or "night" for `hour`.
func period(hour: int) -> String:
	if hour >= night_from or hour < morning_from:
		return "night"
	if hour >= day_from:
		return "day"
	return "morning"


func list_for(period_name: String) -> Array[StringName]:
	match period_name:
		"morning":
			return morning
		"night":
			return night
	return day


## The slot for a roll r in 0..(sum of weights - 1).
func slot_for(r: int) -> int:
	var total := 0
	for i in slot_weights.size():
		total += slot_weights[i]
		if r < total:
			return i
	return slot_weights.size() - 1


func weight_total() -> int:
	var total := 0
	for w in slot_weights:
		total += w
	return total
