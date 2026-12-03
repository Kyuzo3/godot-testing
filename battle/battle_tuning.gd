class_name BattleTuning
extends Resource
## Feel knobs for the battle: text and animation speeds. The rules' numbers are in BattleRules.
## The scene uses battle/battle_tuning.tres.

@export_group("Text")
## Characters typed per second in the battle text box.
@export_range(5, 400) var chars_per_second: float = 50.0
## Seconds a finished message stays before the next one (A skips).
@export_range(0.0, 3.0, 0.05) var message_hold_seconds: float = 0.8

@export_group("Bars")
## Seconds for the HP bar to drain or fill its whole length.
@export_range(0.1, 5.0, 0.05) var hp_drain_full_seconds: float = 1.2
## Seconds for the EXP bar to fill its whole length.
@export_range(0.1, 5.0, 0.05) var exp_fill_full_seconds: float = 1.4

@export_group("Animation")
## The flash and wipe into battle.
@export_range(0.1, 3.0, 0.05) var transition_seconds: float = 0.9
## Creatures and trainers sliding onto the field.
@export_range(0.1, 3.0, 0.05) var slide_in_seconds: float = 0.7
## Blinking and shaking when hit.
@export_range(0.05, 2.0, 0.05) var hit_seconds: float = 0.45
## Pixels the hit sprite shakes sideways.
@export_range(0, 8) var hit_shake_pixels: int = 3
## A fainting creature dropping out of sight.
@export_range(0.05, 2.0, 0.05) var faint_seconds: float = 0.45
## Each wobble of a thrown capsule.
@export_range(0.1, 2.0, 0.05) var ball_wobble_seconds: float = 0.55
## Capsule flight from the player to the foe.
@export_range(0.1, 2.0, 0.05) var ball_throw_seconds: float = 0.5
