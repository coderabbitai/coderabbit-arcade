# Hoppy’s Adventure Arcade

[![CI](https://github.com/coderabbitai/coderabbit-arcade/actions/workflows/ci.yml/badge.svg)](https://github.com/coderabbitai/coderabbit-arcade/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/code-MIT-blue.svg)](LICENSE)
[![Godot 4.7.1](https://img.shields.io/badge/Godot-4.7.1-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/)

A Godot 4 arcade collection starring Hoppy, the CodeRabbit mascot. It has a reactive main menu, three Platformer levels (**Bay Area Blitz**, **Orbital Ops** and **The Enchanted Repo**) and the **Endless Runner** (The Codebase Corridor). The Beat’em Up includes playable v1 modes: [Code City Brawl](docs/code-city-brawl.md) and [Heroes vs. Villains](docs/heroes-vs-villains.md), with three stages each.

![Main menu](docs/previews/main-menu.png)

## Play

1. Install [Godot **4.7.1**](https://godotengine.org/download/archive/) (standard build).
2. Open `hoppys-adventure-arcade/project.godot` and press **F5**, or run:
   ```sh
   godot --path hoppys-adventure-arcade
   ```
3. Pick a game tile: **Bay Area Blitz**, **Orbital Ops**, **The Enchanted Repo**, **Endless Runner**, **Code City Brawl** or **Heroes vs. Villains**. Esc, P or Start pauses any game; **Main Menu** on the pause menu or a results screen returns to the hub.

| Action | Keyboard | Controller |
|---|---|---|
| Move | A/D or arrow keys | Left stick / D-pad |
| Jump | Space | A / Cross |
| Attack | J / X | X / Square |
| Pause | Escape or P | Start |

Each game opens with a short **How to Play** card: a few animated pages showing the goal, these controls for keyboard and controller, and tips. Jump, attack or confirm turns the page, ←/→ flip back and forth, and pause skips straight to play. Pages turn by themselves every 7 seconds, and the pause menu's **How to Play** button shows the card again. See [main-menu.md](docs/main-menu.md#how-to-play-cards).

In Orbital Ops' zero-gravity bay, hold Jump or Up to rise, hold Down to descend, and release to brake.

## Builds

**Play in your browser:** the latest `main` is live at [coderabbitai.github.io/coderabbit-arcade](https://coderabbitai.github.io/coderabbit-arcade/) (WebGL 2; click once to start the audio).

Versioned macOS, Windows, Linux and Web builds come from the [Build workflow](.github/workflows/build.yml): releases for `v*` tags, artifacts for every `main` push, the Web build of every `main` push on GitHub Pages, and preview builds for PRs labelled `preview-build`. To build locally, run `python3 tools/build/export_game.py --smoke`. See [docs/builds.md](docs/builds.md).

### Run it at a booth

To run a build as an unattended kiosk, pass `--booth` after `--`. Add `--route=<name>` to open a game straight away:

```sh
open -a "Hoppy’s Adventure Arcade.app" --args -- --booth --route=heroes_vs_villains   # macOS
HoppysAdventureArcade.exe -- --booth --route=heroes_vs_villains                       # Windows
./HoppysAdventureArcade.x86_64 -- --booth --route=heroes_vs_villains                  # Linux
```

Booth mode runs fullscreen with no **Quit Game** on the hub, so staff close the window instead, and the hub shows a small QR code to the event's link. After 90 seconds without input, any game returns to the hub's attract screen, and a lost game sends the player there after a thank-you card instead of offering endless retries. [Run it at a booth](docs/builds.md#run-it-at-a-booth) lists every route and flag.

For a machine that runs unattended all day, follow the [booth runbook](docs/booth-runbook.md). It sets up a watchdog that restarts the game if it closes or freezes, along with the Mac's kiosk settings, and covers the staff checklist.

## Docs

- Platformer: [Bay Area Blitz](docs/bay-area-blitz.md), [Orbital Ops](docs/orbital-ops.md), [The Enchanted Repo](docs/enchanted-repo.md)
- [Endless Runner](docs/endless-runner.md): how to run it, asset budgets, verification. See also its [contract](docs/endless-runner-contract.md) and [systems](docs/endless-runner-systems.md).
- [Code City Brawl](docs/code-city-brawl.md): controls, combat, stages, audio and verification.
- [Heroes vs. Villains](docs/heroes-vs-villains.md): controls, capabilities, four villains, audio and verification.
- [Heroes vs. Villains asset pack](docs/heroes-vs-villains-assets.md): Mode 2 art, boss moveset catalog and Godot previews; assets only.
- [Main menu / arcade hub](docs/main-menu.md)
- [Soundtrack plan](docs/soundtrack.md): the theme song, its 8-bit derivatives, level music and how to produce and deliver them.

## Tests

```sh
python3 tools/tests/run_tests.py --godot /path/to/Godot
```

CI discovers the suites in `hoppys-adventure-arcade/tests/`: every script that extends `SceneTree` or `MainLoop`. Helpers such as `tests/support/` are not suites. It runs all of them on every PR, except the few listed with a reason in [`tools/tests/suites.toml`](tools/tests/suites.toml). A suite fails on a nonzero exit, an engine or script error, or a leak. See [CONTRIBUTING.md](CONTRIBUTING.md#tests) for details.

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and our [Code of Conduct](CODE_OF_CONDUCT.md). To report a security issue, see [SECURITY.md](SECURITY.md).

## License

- Code: [MIT](LICENSE)
- Assets: individual licenses; see [ASSETS_LICENSES.md](ASSETS_LICENSES.md)
- The CodeRabbit name and the Hoppy mascot are trademarks; see [TRADEMARKS.md](TRADEMARKS.md)
