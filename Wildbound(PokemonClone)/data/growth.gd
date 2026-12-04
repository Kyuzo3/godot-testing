class_name Growth
## Experience curves: total experience needed to be at a level (design/REFERENCE.md §6).


static func exp_for_level(rate: Species.GrowthRate, level: int) -> int:
	if level <= 1:
		return 0
	var n := float(level)
	match rate:
		Species.GrowthRate.FAST:
			return int(4.0 * n * n * n / 5.0)
		Species.GrowthRate.MEDIUM_FAST:
			return int(n * n * n)
		Species.GrowthRate.MEDIUM_SLOW:
			return maxi(int(6.0 / 5.0 * n * n * n - 15.0 * n * n + 100.0 * n - 140.0), 0)
		Species.GrowthRate.SLOW:
			return int(5.0 * n * n * n / 4.0)
	return int(n * n * n)


## Level a creature with `total_exp` experience is at.
static func level_for_exp(rate: Species.GrowthRate, total_exp: int) -> int:
	var level := 1
	while level < 100 and exp_for_level(rate, level + 1) <= total_exp:
		level += 1
	return level
