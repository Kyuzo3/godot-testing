class_name Types
## The 17 creature and move types, and the six stats, in the order every table uses.

enum Type { NORMAL, FIRE, WATER, GRASS, ELECTRIC, ICE, FIGHTING, POISON, GROUND, FLYING, PSYCHIC, BUG, ROCK, GHOST, DRAGON, DARK, STEEL, NONE }

enum Stat { HP, ATTACK, DEFENSE, SP_ATTACK, SP_DEFENSE, SPEED }

const STAT_NAMES := ["HP", "Attack", "Defense", "Sp. Atk", "Sp. Def", "Speed"]


static func type_name(type: Type) -> String:
	return String(Type.keys()[type]).capitalize()
