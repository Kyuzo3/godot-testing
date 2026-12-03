# The work library

The library is a separate repo that holds two things:
- this Claude working kit, under `kit/`;
- game systems that more than one project can use, under `systems/<name>/`, for example an inventory or an interaction system.

## Taking a system

- Copy `systems/<name>/` into the project's `addons/<name>/` and add a `LIBRARY_SOURCE.md` there naming the library commit it came from.
- From then on the project owns the copy. Change it freely to fit the game.

## Giving back

- A project's own changes never go back to the library.
- An improvement that helps every game, such as a bug fix or a cleaner seam, is made again in the library itself, written cleanly and without anything specific to that game.
- A system enters the library only after a game has built and used it. Do not write library systems ahead of need.

## The kit

- `.claude/kit/` is a copy of the library's `kit/` folder. `.claude/kit/SOURCE.md` records which library commit it came from.
- Do not edit the files there. Change the kit in the library, then run the library's `tools/install.ps1` again to update the project.
- Project rules go in `PROJECT.md`, which wins over the kit.
