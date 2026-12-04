class_name AbilityDef
extends Resource
## Numbers every skill has. A skill with more numbers extends this (see skills/).
## One .tres per skill; the hero's skill slots point at them.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Color of the HUD icon until skills have art.
@export var icon_color: Color = Color.WHITE

@export_group("Timing")
## Seconds before a used charge comes back.
@export_range(0.0, 120.0, 0.05) var cooldown: float = 1.0
## Charges held at once.
@export_range(1, 10) var stocks: int = 1
## For attacks whose rate is the attack: attack speed shortens the cooldown (a primary fire).
@export var cooldown_scales_with_attack_speed: bool = false
## Keep firing while the button is held.
@export var fire_while_held: bool = false

@export_group("Damage")
## Damage as a multiple of the user's damage stat (1.5 means 150%).
@export_range(0.0, 50.0, 0.05) var damage_coefficient: float = 1.0
## How strongly on-hit item effects trigger (1 = full).
@export_range(0.0, 1.0, 0.05) var proc_coefficient: float = 1.0

@export_group("Sprint")
## Can be used while sprinting.
@export var usable_while_sprinting: bool = true
## Stops sprinting when used.
@export var cancels_sprint: bool = false
