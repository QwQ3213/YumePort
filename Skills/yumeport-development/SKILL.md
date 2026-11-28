---
name: yumeport-development
description: Develop and verify YumePort's macOS game launcher. Use when evaluating a KiriKiri (KRKR) runtime, implementing game import, launch, or saves, or investigating game compatibility.
---

# Develop YumePort

Use the first-release scope and repository workflow in [AGENTS.md](../../AGENTS.md).

- When evaluating a runtime, start with [krkrsdl3's macOS build](https://github.com/krkrsdl3/krkrsdl3_build/blob/main/script/build-macos.sh). Check how the candidate accepts the game path, where it writes saves, and which architectures the build targets. Check redistribution terms for the runtime and its bundled dependencies before packaging it.
- For an external runtime, keep executable selection, arguments, working directory, and exit handling together at the launch boundary. Pass arguments separately so game paths with spaces or non-ASCII characters work. Preserve the imported game directory and existing saves.
- Verify the part of the game lifecycle affected by the change. For a launch change, check that the title screen loads and the runtime can exit. For a save change, create a save, relaunch, and reload it. When investigating compatibility, distinguish loose scripts from XP3 archives and record the first failure you observe.
- Use redistributable fixtures for repository tests. Keep privately supplied game files and saves local. Report which games and behaviors you exercised alongside the compatibility details required by `AGENTS.md`.
