class_name SpawnCard
extends Resource
## One kind of monster the director may buy: what to spawn and what it costs.
## The director spends credits on these; one .tres per monster lives next to its scene.

enum Category { BASIC, MINIBOSS, CHAMPION }

## The monster scene. Its root extends Actor.
@export var scene: PackedScene
## Director credits to spawn one.
@export_range(1, 2000) var cost: int = 10
## Relative chance among affordable cards of the same category.
@export_range(0.0, 10.0, 0.1) var weight: float = 1.0
@export var category: Category = Category.BASIC
## Spawns in the air instead of on the navigation mesh.
@export var flying: bool = false
## First stage it can appear on (1 is the first stage).
@export_range(1, 10) var min_stage: int = 1
