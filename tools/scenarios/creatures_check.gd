## Checks every species and move: data loads with sane numbers, creatures made at level 5 and 15
## have sane stats and 1-4 usable moves, the HP formula matches REFERENCE §1, and the pictures are set.
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/creatures_check.gd -Seconds 60
extends Scenario

const SPECIES_DIR := "res://data/species/"
const MOVES_DIR := "res://data/moves/"
const BATTLE_PICTURE := Vector2i(64, 64)
const ICON_PICTURE := Vector2i(24, 24)
const LEVELS: Array[int] = [5, 15]


func run() -> void:
	step("moves")
	var moves := _load_all(MOVES_DIR)
	check(moves.size() >= 25, "%d moves in %s" % [moves.size(), MOVES_DIR])
	for path: String in moves:
		_check_move(path, moves[path] as MoveData)

	step("HP formula, fixed case from REFERENCE §1")
	var probe := Species.new()
	probe.display_name = "Probe"
	var c := Creature.create(probe, 5, GameState.rng)
	c.ivs = PackedInt32Array([15, 15, 15, 15, 15, 15])
	c.evs = PackedInt32Array([0, 0, 0, 0, 0, 0])
	c.nature = 0
	check(c.max_hp() == 20 and c.stat(Types.Stat.ATTACK) == 10,
		"base 45, IV 15, EV 0, Lv 5: HP %d (want 20), Attack %d (want 10)" % [c.max_hp(), c.stat(Types.Stat.ATTACK)])

	var all_species := _load_all(SPECIES_DIR)
	check(all_species.size() == 9, "%d species in %s" % [all_species.size(), SPECIES_DIR])
	for path: String in all_species:
		var kind := all_species[path] as Species
		if kind == null:
			check(false, "%s is a Species" % path)
			continue
		step("species %s" % kind.id)
		_check_species(path, kind)
		for level in LEVELS:
			_check_creature(kind, level)


func _load_all(dir_path: String) -> Dictionary:
	var found := {}
	var dir := DirAccess.open(dir_path)
	if dir == null:
		push_error("[creatures] missing folder %s" % dir_path)
		return found
	for file in dir.get_files():
		if file.get_extension() == "tres":
			found[dir_path + file] = load(dir_path + file)
	return found


func _check_move(path: String, m: MoveData) -> void:
	if m == null:
		check(false, "%s loads as MoveData" % path)
		return
	var problems: PackedStringArray = []
	if String(m.id) != path.get_file().get_basename():
		problems.append("id %s does not match file" % m.id)
	if m.display_name.is_empty() or m.description.is_empty():
		problems.append("no name or description")
	if m.pp < 1 or m.pp > 64 or m.accuracy < 0 or m.accuracy > 100:
		problems.append("pp %d / accuracy %d out of range" % [m.pp, m.accuracy])
	if m.type == Types.Type.NONE:
		problems.append("no type")
	var damaging := m.category != MoveData.Category.STATUS
	if damaging != (m.power > 0):
		problems.append("category %s with power %d" % [MoveData.Category.keys()[m.category], m.power])
	if m.effect_chance < 1 or m.effect_chance > 100:
		problems.append("effect chance %d" % m.effect_chance)
	match m.effect:
		MoveData.Effect.STAT_CHANGE:
			if m.stat_changes.is_empty():
				problems.append("stat change with no stats")
			for key in m.stat_changes:
				var stages: int = m.stat_changes[key]
				if int(key) < 1 or int(key) > 7 or stages == 0 or absi(stages) > 6:
					problems.append("bad stat change %s: %s" % [key, stages])
		MoveData.Effect.INFLICT_STATUS:
			if m.status == MoveData.Status.NONE:
				problems.append("inflicts no status")
		MoveData.Effect.MULTI_HIT, MoveData.Effect.DRAIN, MoveData.Effect.RECOIL, MoveData.Effect.ROLLOUT:
			if m.effect_amount <= 0:
				problems.append("effect amount %d" % m.effect_amount)
	check(problems.is_empty(), "move %s (%s %s %d/%d/%d): %s" % [m.display_name, Types.type_name(m.type),
		MoveData.Category.keys()[m.category], m.power, m.accuracy, m.pp, "ok" if problems.is_empty() else ", ".join(problems)])


func _check_species(path: String, kind: Species) -> void:
	var total := 0
	for s in 6:
		total += kind.base_stat(s as Types.Stat)
	check(String(kind.id) == path.get_file().get_basename() and not kind.display_name.is_empty() and not kind.description.is_empty(),
		"%s has id, name and description" % kind.display_name)
	check(total >= 180 and total <= 330, "%s base stat total %d is an early-game total" % [kind.display_name, total])
	var ev_total := 0
	for v in kind.ev_yield:
		ev_total += v
	check(kind.ev_yield.size() == 6 and ev_total >= 1 and ev_total <= 3, "%s EV yield %s" % [kind.display_name, kind.ev_yield])
	check(kind.base_exp >= 30 and kind.base_exp <= 100, "%s base exp %d" % [kind.display_name, kind.base_exp])

	var ascending := true
	var all_moves := true
	var last := 0
	var listed: PackedStringArray = []
	for entry in kind.learnset:
		if entry == null or entry.move == null:
			all_moves = false
			continue
		ascending = ascending and entry.level >= last
		last = entry.level
		listed.append("%d %s" % [entry.level, entry.move.display_name])
	check(all_moves and ascending and not kind.learnset.is_empty() and kind.learnset[0].level == 1,
		"%s learnset in level order from 1: %s" % [kind.display_name, ", ".join(listed)])

	_check_picture(kind.display_name + " front", kind.front_texture, BATTLE_PICTURE)
	_check_picture(kind.display_name + " back", kind.back_texture, BATTLE_PICTURE)
	_check_picture(kind.display_name + " icon", kind.icon_texture, ICON_PICTURE)


func _check_picture(what: String, tex: Texture2D, want: Vector2i) -> void:
	var got := Vector2i(tex.get_size()) if tex != null else Vector2i.ZERO
	check(got == want, "%s picture is %s (want %s)" % [what, got, want])


func _check_creature(kind: Species, level: int) -> void:
	var c := Creature.create(kind, level, GameState.rng)
	var stats: PackedInt32Array = []
	var sane := c.hp == c.max_hp() and c.max_hp() > level
	for s in 6:
		var v := c.stat(s as Types.Stat)
		stats.append(v)
		sane = sane and v >= 5 and v < 120
	check(sane, "%s Lv%d stats %s (%s)" % [kind.display_name, level, stats, c.nature_name()])

	# HP from REFERENCE §1 with known IVs and EVs, worked out here from the species' own base.
	c.ivs[0] = 31
	c.evs[0] = 102
	var want := int((2 * kind.base_hp + 31 + 102 / 4) * level / 100) + level + 10
	check(c.max_hp() == want, "%s Lv%d HP with IV 31 / EV 102 is %d (want %d)" % [kind.display_name, level, c.max_hp(), want])

	var usable := c.moves.size() >= 1 and c.moves.size() <= Creature.MAX_MOVES and c.move_pp.size() == c.moves.size()
	var attacks := 0
	for i in c.moves.size():
		var m := c.moves[i]
		usable = usable and m != null and c.move_pp[i] == m.pp and m.pp > 0
		if m != null and m.power > 0:
			attacks += 1
	check(usable and attacks > 0, "%s Lv%d knows %s" % [kind.display_name, level, c.describe()])
