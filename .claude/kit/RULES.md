# Working rules

Every session loads this file through `CLAUDE.md`. The library owns it, so an update overwrites it. A project changes a rule in its own `PROJECT.md`, which wins over this file.

## Build for this game

- Build what the game needs now. If the game needs a weight-only inventory, build a weight-only inventory, with no extra modes nobody asked for.
- Keep it easy to extend. Data goes in Resources, behaviour in small nodes, and nodes talk through signals. A system grows through these clean seams, not through extra features up front.
- Reuse in other projects is a bonus, not the goal. A system moves into the library only after a game has built and used it (see `LIBRARY.md`).

## Tunable and easy to find

- A value someone may tune by feel is exported with `@export`, never written as a number inside the code. Group it with `@export_group`, bound it with `@export_range`, and give it a `##` comment, which shows as its tooltip in the Inspector.
- Shared data (an ability, an item, an effect) is a `Resource` script. Its numbers live in `.tres` files the developer edits in the Inspector. Any source can use the same Resource: an ability, an item, a trap.
- When asked where something is tuned, answer with the file and the property name. Search for `@export` and in the `.tres` files.

## Git

- Small work is committed straight to `main`. Open a branch only for big or risky work, such as several days of work, many files, or something that may be thrown away.
- One change per commit, with a short plain subject.
- Push only when the developer says so. Otherwise commits stay local.

## Checks and tests

- Run the smoke check before every commit: `powershell -File .claude/kit/scripts/smoke.ps1` (or `pwsh`). It loads the project headless and fails on any script or loading error.
- Write a real test only where a bug would go unnoticed in play: save and load, formulas with limits, or a bug that came back. Nothing else.
- Never test feel, UI or tuned values, because the developer checks those by playing. A test never pins a number the developer tunes.

## Working with the developer

- Claude does most of the work. The developer has the final say on feel and design.
- Decide internals yourself. Ask only when the answer changes behaviour, design or scope.
- Keep answers short and plain.
