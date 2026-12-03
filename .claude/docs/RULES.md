# Working rules

Every session loads this file through `CLAUDE.md`. Change a rule here when it slows the work down.

## Build for this game

- Build what the game needs now. If the game needs a weight-only inventory, build a weight-only inventory, with no extra modes nobody asked for.
- Keep it easy to extend. Data goes in Resources, behaviour in small nodes, and nodes talk through signals. A system grows through these clean seams, not through extra features up front.
- Before writing a system from scratch, check `.claude/docs/ADDONS.md` for an open-source addon that already does it.
- Reuse in other projects is a bonus, not the goal. Keep each system in its own folder (for example `systems/inventory/`) with few ties to the rest of the game, so it can be copied into another project when one needs it.

## Tunable and easy to find

- A value someone may tune by feel is exported with `@export`, never written as a number inside the code. Group it with `@export_group`, bound it with `@export_range`, and give it a `##` comment, which shows as its tooltip in the Inspector.
- Shared data (an ability, an item, an effect) is a `Resource` script. Its numbers live in `.tres` files the developer edits in the Inspector. Any source can use the same Resource: an ability, an item, a trap.
- When asked where something is tuned, answer with the file and the property name. Search for `@export` and in the `.tres` files.

## Code that explains itself

Being fast does not mean dropping good practice. The log tells the story of a run: when the developer says what happened in play, the log alone shows what the game did and why, with no need to play again.

- Log every decision a system makes, with its reason and a system tag, whether it goes through or not:
  - `[inventory] opened: key I, no dialog holds input`
  - `[inventory] item added: sword (weight 4, total 12/20)`
  - `[inventory] pickup refused: over weight (24/20)`
- Log the inputs and events that start things (an action pressed, a body entered, a timer fired), and the state changes that follow.
- Things that happen every frame are not logged one by one. Log when they start, stop or change.
- A broken assumption is loud: `push_error` when something that should be set up is missing, and `push_warning` for a strange but survivable state.
- When a bug is reported, read the log first (see `GODOT.md`), then the code. If the log cannot explain it, the logging was missing: add it as part of the fix.
- Clean code is still the default: clear names, short comments that say why, small functions.

## Claude runs the game itself

- Never ask the developer to press play to check something. Run the game headless with `powershell -File .claude/scripts/play.ps1` and read its log.
- To reproduce a bug or check a change, write a short scenario script that calls the game's own functions (open the inventory, add an item, move the player), run it with `play.ps1 -Scenario res://tools/scenarios/<name>.gd`, and read the log. `tools/scenarios/example.gd` shows the shape. Keep a scenario that is worth running again, and delete one-off ones.
- The developer plays for feel, not to collect information for Claude.

## Agents

Claude leads, and sub-agents build parts in parallel when that is faster. Small work, and work that has to feel right as one piece (the hero's movement, camera and main attack), stays with the lead.

- **Skeleton first.** Before splitting, the lead builds the contracts every part shares and proves one full chain with a scenario (input, ability, hit, damage, death, reward). The contracts are code, not prose: damage and health, stats, abilities, targeting, interactables, run state signals, physics layers, input actions and autoloads. The lead also builds a test arena where each part can be checked on its own.
- **Split by folder.** Each agent owns one folder (`enemies/`, `items/`, `level/` ...). Two agents never edit the same file. Shared files (`project.godot`, `core/`, autoloads, layers, inputs) belong to the lead: an agent that needs a change there asks in its report and works around it.
- **Its own worktree.** Each agent runs in its own git worktree on its own branch (`git worktree add ../<project>-<part> -b agent/<part>`), so headless imports never share a `.godot/` folder. It commits on that branch only. It never pushes and never merges.
- **The brief.** The agent knows only what its brief says. A brief names:
  - the goal
  - the folder the agent owns
  - the contracts to use and the files that hold them
  - the reference numbers to follow
  - how to check its work: smoke check, plus a scenario in its own folder
  - what not to touch
  - these rules
- **The report.** It is short and lists:
  - what was built
  - where each value is tuned (file and property)
  - what the log shows when it works
  - what failed or is missing
  - what it needs from the lead
- **The machine rules travel with every brief.** Godot runs headless only and never opens a window. The agent never lists all processes, and stops a process only by its PID after checking the command line. It never pushes.
- **The lead checks.** A report is not proof. The lead merges the branches, runs the smoke check and every scenario, reads the diffs, and removes the worktrees.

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
- When the next step is clear, such as closing a dialog, restarting the editor or reloading files, do it. Don't ask first and don't hand it to the developer.
- When the developer asks a question, answer it. Don't start work they did not ask for.
- Keep answers short and plain.
