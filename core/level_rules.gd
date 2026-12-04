class_name LevelRules
extends Resource
## The numbers of one level: how much has to be hauled out and how it is split over the extraction points.

## Total value that has to be extracted to finish the level.
@export_range(0, 100000, 100) var quota: int = 10000
## Value of all valuables placed in the level together, as a multiple of the quota (the spawner fills to this).
@export_range(1.0, 5.0, 0.05) var value_budget_factor: float = 2.0
## Seconds the extraction zone waits once its goal is met, before it takes the items.
@export_range(0.0, 10.0, 0.1) var extract_delay: float = 5.0
