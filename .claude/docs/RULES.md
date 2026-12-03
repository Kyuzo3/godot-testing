# Working rules

Every session loads this file through `CLAUDE.md`. Change a rule here when it slows the work down.

## Build for this game

- Build what the game needs now. If the game needs a weight-only inventory, build a weight-only inventory, with no extra modes nobody asked for.
- Keep it easy to extend. Data goes in Resources, behaviour in small nodes, and nodes talk through signals. A system grows through these clean seams, not through extra features up front.
- Reuse in other projects is a bonus, not the goal. Keep each system in its own folder (for example `systems/inventory/`) with few ties to the rest of the game, so it can be copied into another project when one needs it.

## Tunable and easy to find

- A value someone may tune by feel is exported with `@export`, never written as a number inside the code. Group it with `@export_group`, bound it with `@export_range`, and give it a `##` comment, which shows as its tooltip in the Inspector.
- Shared data (an ability, an item, an effect) is a `Resource` script. Its numbers live in `.tres` files the developer edits in the Inspector. Any source can use the same Resource: an ability, an item, a trap.
- When asked where something is tuned, answer with the file and the property name. Search for `@export` and in the `.tres` files.

## Code that explains itself

Being fast does not mean dropping good practice. When the developer says "the inventory stopped opening", the log should already say why.

- Every refusal or failure path logs its reason with a system tag, for example `[inventory] open refused: a dialog holds input`. A function never silently returns when it was asked to do something it cannot do.
- Log the state changes that matter (opened, closed, item added, state entered). Never log every frame.
- A broken assumption is loud: `push_error` when something that should be set up is missing, `push_warning` for a strange but survivable state. A legitimate empty case is a plain return.
- When a bug is reported, read the log first (see `GODOT.md`), then the code.
- Clear names, short comments that say why, small functions. Clean code is still the default.

## Git

- Small work is committed straight to `main`. Open a branch only for big or risky work, such as several days of work, many files, or something that may be thrown away.
- One change per commit, with a short plain subject.
- Push only when the developer says so. Otherwise commits stay local.

## Checks and tests

- Run the smoke check before every commit: `powershell -File .claude/scripts/smoke.ps1` (or `pwsh`). It loads the project headless and fails on any script or loading error.
- Write a real test only where a bug would go unnoticed in play: save and load, formulas with limits, or a bug that came back. Nothing else.
- Never test feel, UI or tuned values, because the developer checks those by playing. A test never pins a number the developer tunes.

## Working with the developer

- Claude does most of the work. The developer has the final say on feel and design.
- Decide internals yourself. Ask only when the answer changes behaviour, design or scope.
- Keep answers short and plain.
