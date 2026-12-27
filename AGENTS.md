# Instructions for AI agents

These rules apply to every AI working in this repository: Claude, Codex, Gemini or any other. If you are working in a plain chat window, ask the owner to paste this file and the top of `HANDOFF.md`.

## This project

Open Range is a long-range target shooting sim in Lua. **This repository is public.** Never add private notes, personal details or unlicensed material.

- Lane: ship queue, third in line
- Lead AI: Claude, who builds and merges
- Reviewer: ChatGPT (Codex), who checks work before it merges
- This week's goal: run the release checks in `HANDOFF.md` on an RG35XX Pro and play all 16 campaign missions by hand
- Done when: the checks and the medal marks have recorded results
- Leave alone: new modes and the older modes hidden by `src/modes.lua`, until the owner decides whether to delete them

Platform: Anbernic RG35XX Pro, 640×480, LÖVE 11.5 through PortMaster. It must also run on desktop LÖVE 11.5.

## Before you start

1. Run `git fetch origin`, then `git branch -r --no-merged origin/main --sort=-committerdate`. If a listed branch overlaps your task, stop and tell the owner.
2. Read the first two sections of `HANDOFF.md`, then **Where to make changes**.
3. Start your own branch from the latest `main`, named `claude/<task>`, `codex/<task>` or `gemini/<task>`. If another agent is running on the same computer, use a separate folder: `git worktree add ../<task> -b claude/<task> origin/main`.

## What may go straight to `main`

Small changes to text and documentation may, when the owner asks for it. Game code always goes on a branch and gets a review first. **Every push to `main` publishes a new PortMaster build as a public pre-release.** Players' handhelds follow the release marked Latest. Only the owner marks one Latest. Do not replace the game with a web app, and do not let a web builder such as Google AI Studio commit to `main`. That overwrote another game once.

## While you work

- Do the task you were given. Put other ideas in `IDEAS.md`, not on a new branch.
- Agents working at the same time split up by file. Never edit a file another agent is working on.
- Only one agent at a time may change saves (`src/storage.lua`, `src/checkpoint.lua` and the career data), and only when the task says so. Test with a copy of an older save.
- Change `src/version.lua` only when the owner asks for a release, together with `CHANGELOG.md`. Do not commit anything in `dist/`.
- Never write "tested on device" unless a person did it and gave you the result. Otherwise say "desktop only" or "not tested".
- A branch should last three days at most. After that, merge it or tell the owner why it should be closed.

## Rules that keep the game working

- `ob/` is a port of the OpenBallistics solver and is checked against reference numbers. Do not tune it for gameplay. `ob/spin_tables.lua` is generated.
- Rifle codes store positions in lists such as `D.calibers` and `D.parts`. Only add to the end of those lists, or codes players have shared will build the wrong rifle.
- Two handhelds must run the same version to play over Wi-Fi. Keep the first fields of the network message as they are, so older builds can still say why they refused.
- If a campaign mission's event changes, raise `C.VERSION` and extend `C.migrate`. Old medals would otherwise count for a different target.
- `tools/range_art.py` and `tools/landscape.py` would overwrite the current range art. Do not run them on `src/art/`.
- `preview/` is a browser mock-up. It is not the game.
- Packages must stay under 10 MB. Record the source and licence of any new material, as `CONTRIBUTING.md` asks.

## Check your work

```sh
sh tools/run_checks.sh      # QUICK=1 skips the long scenarios
sh tools/build.sh
python3 tools/check_release.py
python3 tests/boot.py       # needs LÖVE 11; installs the ZIP and plays it
```

GitHub runs the checks on pull requests and again before publishing. Merge only when the checks pass and the reviewer has looked at the change.

## When a handheld test is needed

Testing on the RG35XX Pro is the most expensive step, and only the owner can do it. Do not ask for it when an automatic check can answer the question. Add the check instead. `tests/boot.py` installs the package, starts it with its launcher and plays every mission in real LÖVE. Its screenshots are attached to each pull request run.

Ask for a handheld test only for:

- changes to the launcher, packaging, LÖVE version or button handling
- large changes to graphics or memory use
- changes to sleep and resume
- a bug that only happens on the device

Say which of these applies and list the few things to check. Everything else can go to players once the checks pass and the reviewer has looked at it.

## Before you stop

1. Push your branch, even if the work is unfinished.
2. Update `HANDOFF.md`: what changed, what is next and what is untested. Put it at the top.
3. If you fixed the launcher, saves, menus or A/B handling, tell the owner. The fix may belong in `rg35xx-game-starter` and other games too.
