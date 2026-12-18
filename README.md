# Goddess Trainer for macOS

[简体中文](README.zh-CN.md) · [Steam](https://store.steampowered.com/app/4150720/)

A SwiftUI trainer for the single-player game **PUKEY GODDESS SHOT TRICK** (Drunken Goddess Reflux) running under Sikarugir/Wine. Use it to explore ending branches, speed up the 99-round challenge, or back up saves before a decision.

| Control | What it changes |
| --- | --- |
| Lives and coins | Raising lives above the cap also raises the cap. |
| Your drink level and limit | The current value must stay below the limit. |
| Rival drink level | **Max − 1** leaves the rival one point below the limit. |
| Challenge round | Set 1–99 in challenge mode. The label distinguishes the current battle from the next one. |

## Build and run

Use macOS 14 or later with Xcode Command Line Tools. Install your own Steam copy in the [Sikarugir wrapper](https://github.com/DALLI-KAKTUS/drunken-goddess-reflux-macOS). The expected app location is `~/Applications/Sikarugir/PUKEY GODDESS SHOT TRICK.app`. CrossOver bottles and other layouts are untested.

```sh
git clone https://github.com/rryuliu/pukey-goddess-trainer-macos.git
cd pukey-goddess-trainer-macos
app="$(./build.sh)" && open "$app"
```

The build script prints a temporary app path. Copy the app to Applications to keep it. The interface defaults to Chinese for a Chinese preferred language and English otherwise. Quit the trainer before overriding the language for one launch.

```sh
open "$app" --args -trainerLanguage en
# or
open "$app" --args -trainerLanguage zh
```

## Before editing

1. Start the game and load a run. The trainer reads and writes the running game process. The build uses an ad hoc signature and a debugger entitlement. macOS may ask for debugger access. Review the code before granting it.
2. Pause with Esc and choose **Back up**. Backups in `~/Documents/PUKEY-GODDESS-Backups/` contain the latest on-disk game and system saves plus the challenge save when present. Unsaved battle actions are excluded.
3. Use a preset or enter a value and press **Set**. **Undo** works for the last edit while the relevant state remains unchanged. The scoreboard can lag behind live values. The optional overlay reports differences.
4. To try the final challenge battle, wait for **Next round** between battles and choose **99**. The trainer backs up saves before changing the round. Skipping rounds can affect progression. Ending unlocks are not guaranteed.

## Compatibility and tests

The trainer checks the executable SHA-256 before connecting. Only this Windows build is supported.

```text
9c657b7870bdf0cb08d55b69c1507cf6adcf12938b225bd1109d7616cc5aa082
```

Game updates can change the memory layout. Leave the version check in place. Run offline tests without the game using the following commands.

```sh
tests="$(mktemp -d)/tests"
swiftc Memory.swift Tests.swift -o "$tests"
"$tests" -trainerLanguage en
"$tests" -trainerLanguage zh
```

Unofficial personal project, provided as-is under the [MIT License](LICENSE). No game files or saves are included. Future game updates may break compatibility.
