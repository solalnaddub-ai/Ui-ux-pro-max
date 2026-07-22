# Brainrot Factory

A Roblox tycoon/collector game: a conveyor belt spawns "Brainrots" of
increasing rarity, you collect them into your base, they generate money per
second, and you sink that money into infinite upgrades, floors, terrain
tiers, and rebirths that push the numbers into the trillions and beyond.

This is a complete **Luau codebase** structured for [Rojo](https://rojo.space/),
not a `.rbxlx` place file — there are no pre-made Studio models here, every
part of the world (conveyor belt, base floors, slot pedestals, Brainrot
placeholders) is built procedurally by the server at runtime, and the whole
UI is built in code by a single LocalScript. That means you can open, read,
and edit this entire game as text, and sync it into Roblox Studio whenever
you want to playtest it.

## Getting it into Roblox Studio

1. Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/)
   (either the VS Code extension + the `rojo` CLI, or just the CLI).
2. From this folder, start the server:
   ```bash
   rojo serve
   ```
3. In Roblox Studio, install the **Rojo plugin** (Toolbox → search "Rojo"),
   open a new baseplate place, click **Connect** in the Rojo plugin panel,
   and it will sync `default.project.json` into the place instantly.
4. Press Play (or Play Solo) to test.

## What's implemented

| System | Where |
|---|---|
| Rarities (Common → OG + 3 rebirth-locked Exclusive tiers), mutations (Normal → Galaxy x1000) | `src/ReplicatedStorage/Modules/Config.lua` |
| Weighted rarity/mutation rolls, Luck-boosted reweighting | `src/ServerScriptService/Modules/RNG.lua` |
| Conveyor belt spawn loop, collection via `ProximityPrompt` | `src/ServerScriptService/Services/ConveyorService.lua` |
| Procedural plot/belt/base-floor/slot builder (50-plot pool) | `src/ServerScriptService/Services/PlotService.lua` |
| Passive income tick (slot bonus × run multiplier × rebirth multiplier × gamepasses) | `src/ServerScriptService/Services/EconomyService.lua` |
| Spawn Speed / Luck / Mutation Chance / Slot / Run upgrades + Base Floors | `src/ServerScriptService/Services/UpgradeService.lua` |
| Rebirths (cost `10^(3n+3)`, bonus `x2^n`, guarantees x1024 by Rebirth 10) | `src/ServerScriptService/Services/RebirthService.lua` |
| Robux gamepasses (VIP, Ultra Luck, 2x Money, Auto Collect, Extra Floor, Exclusive Brainrot Pack) | `src/ServerScriptService/Services/GamepassService.lua` |
| DataStore persistence with autosave + `BindToClose` | `src/ServerScriptService/Services/PlayerDataService.lua` |
| Big-number formatting up to Vigintillion (`NumberFormat.lua`) | `src/ReplicatedStorage/Modules/NumberFormat.lua` |
| Entire HUD/shop/rebirth/gamepass UI, built in code | `src/StarterPlayer/StarterPlayerScripts/Controllers/UIController.client.lua` |

## Before publishing

- **Gamepass IDs are placeholders (`id = 0`)** in `Config.Gamepasses`. Create
  the six gamepasses on the Creator Dashboard once this experience is
  published, then paste their real IDs in.
- **DataStores only work in a published, published-and-played experience**
  (or in Studio with "Enable Studio Access to API Services" turned on under
  Game Settings → Security). Without that, saves will fail silently after a
  few retries — money still works in-session, it just won't persist.
- Brainrot creature names in `BrainrotCatalog.lua` are original/invented
  (not copies of any specific existing meme character) and every Brainrot is
  currently a colored placeholder ball with a name tag — swap
  `createBrainrotModel` in `ConveyorService.lua` for real models once art
  exists.

## Design notes on the numbers

The design brief gave a handful of anchor points per upgrade (e.g. "Spawn
Speed level 1 costs $50, level 10 costs $50,000, level 50 costs 10^30") that
aren't all mutually consistent with a single exponential formula. Rather
than pick one anchor and ignore the rest, `Interpolate.lua` does log-linear
interpolation between the given keypoints (and extrapolates the last
segment's growth rate beyond them), so every stated anchor is hit exactly
and the curve in between still feels like smooth exponential idle-game
progression. Rebirths are the one system where the brief's numbers *are*
internally consistent (`cost = 10^(3n+3)`, `bonus = 2^n`), so those use a
plain closed-form formula instead.
