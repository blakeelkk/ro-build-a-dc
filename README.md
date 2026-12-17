# Build a Data Center

A Roblox tycoon: chop the forest, sell wood, buy racks and servers, and keep them powered and cool.
The repo files are the only source. Argon syncs `src/` into Studio; nothing is built by hand in Studio.

Design and plan: [docs/designs/build-a-data-center-v0.4.md](docs/designs/build-a-data-center-v0.4.md).
Release history: [docs/CHANGELOG.md](docs/CHANGELOG.md).

## Setup

1. Install [Argon](https://argon.wiki) and [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` (installs Wally).
2. Run `wally install` (fetches ProfileStore into `ServerPackages`).
3. Run `argon serve`, then connect the Argon plugin in Studio.
4. In Studio: publish the place, turn on **Game Settings → Security → Enable Studio Access to API Services**, and set **Max Players to 8** (one per plot).
5. In Studio, set **Lighting → Technology** to **Future** (scripts can't set it). Everything else about lighting is in `src/Server/Services/LightingService.luau`.

## Layout

| Folder | Synced to | Holds |
| --- | --- | --- |
| `src/Shared` | `ReplicatedStorage` | `DataCenterConfig`: every item, balance number and shared maths |
| `src/Server` | `ServerScriptService` | `Main`, services, `Inventory` (save rules), `SelfChecks`, `Fixtures` (example saves) |
| `src/Client` | `StarterPlayerScripts` | `UIController` (HUD, shop, inventory) and `TutorialController` |

## Self-checks

Start a Studio playtest and read Output. `[DC][SelfChecks] all passed` means every check passed;
the first failure stops the server with the check's name. They use fake data and never touch the DataStore.

## Debug commands (Studio only)

Type these in chat during a Studio playtest. Every use is logged.

| Command | Does |
| --- | --- |
| `/givecash n` | Adds $n |
| `/resetplot` | Back to a brand-new player's save, and restarts the tutorial |
| `/away hours` | Pays offline earnings as if away that long, and shows the popup |
| `/loadsave name` | Replaces your save with an example from `src/Server/Fixtures`, e.g. `/loadsave save_v1` |
| `/skiptutorial` | Marks the tutorial done |

## Changing the save layout

From v0.4 the store name (`DataCenter_live`) is frozen: renaming it wipes every player.
To change the layout, raise `Config.SaveVersion`, add an upgrade step to `src/Server/Services/Migrations.luau`
(never edit a shipped step), and add a new example save to `src/Server/Fixtures`. Never edit an old example save.

## Release checklist

1. All self-checks pass, and the version's "done when" list in the design doc is done.
2. Max players is 8 (one per plot, `Config.MaxPlots`).
3. Publish. When the save layout changed, use **Migrate to latest update** so old servers close.
4. Tag `vX.Y.0` and add the line to `docs/CHANGELOG.md`.
