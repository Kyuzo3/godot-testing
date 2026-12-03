class_name ItemDef
extends Resource
## One item: what the player sees and the numbers of its effect.
## Each effect kind is a small script that extends this one (see items/effects/) and overrides the hooks
## it needs. The Inventory calls the hooks with how many the hero carries. A def holds no run state:
## per-run state (buff stacks, timers) lives in the Inventory, keyed by the item id.
## Stacking follows design/REFERENCE.md §7: linear is first + per_stack * (count - 1),
## hyperbolic is 1 - 1 / (1 + first * count) for chances.

enum Rarity { COMMON, UNCOMMON, LEGENDARY }
enum Stacking { LINEAR, HYPERBOLIC }

@export var id: StringName = &""
@export var display_name: String = ""
## Shown on the pickup log and the run-end screen.
@export_multiline var description: String = ""
@export var rarity: Rarity = Rarity.COMMON
## Color of the HUD icon until items have art.
@export var icon_color: Color = Color.WHITE
## Letter drawn on the HUD icon.
@export var icon_letter: String = "?"

@export_group("Stacking")
## How the main number grows with more copies.
@export var stacking: Stacking = Stacking.LINEAR
## The main number with one copy (percent, meters or health, as the effect says).
@export_range(0.0, 1000.0, 0.01) var amount: float = 10.0
## Added per extra copy (linear). Ignored for hyperbolic, which reuses `amount`.
@export_range(0.0, 1000.0, 0.01) var amount_per_stack: float = 10.0


## The main number at `count` copies, by this item's stacking rule.
func stacked(count: int) -> float:
	return stack_value(amount, amount_per_stack, count, stacking)


## Linear: first + per_stack * (count - 1). Hyperbolic (a chance in percent): 100 * (1 - 1 / (1 + first/100 * count)).
static func stack_value(first: float, per_stack: float, count: int, rule: Stacking = Stacking.LINEAR) -> float:
	if count <= 0:
		return 0.0
	if rule == Stacking.HYPERBOLIC:
		return 100.0 * (1.0 - 1.0 / (1.0 + first / 100.0 * count))
	return first + per_stack * (count - 1)


## A number for logs: no decimals when whole.
static func num(value: float) -> String:
	return ("%.0f" if is_equal_approx(value, roundf(value)) else "%.2f") % value


static func rarity_name(value: Rarity) -> String:
	return ["common", "uncommon", "legendary"][value]


# --- Hooks the Inventory calls. Override the ones the effect needs. -------------

## The hero's count changed (an item added or removed). Set stat modifiers here.
func apply(_inv: Inventory, _count: int) -> void:
	pass


## The effect at `count` copies, for the log ("attack_speed +45% (now 1.45)").
func effect_text(_inv: Inventory, _count: int) -> String:
	return ""


## The hero hit `victim` and dealt `dealt` (after armor).
func on_hit(_inv: Inventory, _info: DamageInfo, _victim: Actor, _dealt: float, _count: int) -> void:
	pass


## The hero killed `victim`.
func on_kill(_inv: Inventory, _info: DamageInfo, _victim: Actor, _count: int) -> void:
	pass


## The hero was hit and took `dealt`.
func on_owner_hit(_inv: Inventory, _info: DamageInfo, _dealt: float, _count: int) -> void:
	pass


## Every physics frame while carried. Only items that set `wants_tick` get it.
func tick(_inv: Inventory, _delta: float, _count: int) -> void:
	pass


## True for items that need tick().
func wants_tick() -> bool:
	return false
