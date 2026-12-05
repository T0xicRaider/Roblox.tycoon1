# Foundry

A hybrid Roblox tycoon synced with Rojo. Players claim a plot, buy droppers that stamp parts onto a belt, and earn cash when those parts reach the collector. Rebirth clears the plot and multiplies income.

The public store name, description, and thumbnail prompts live in `marketing/` once that pass lands. Code keeps the working title Foundry.

## Layout

| Path | Role |
| --- | --- |
| `src/shared/Contract.luau` | Frozen remotes, tags, attributes, and types |
| `src/shared/Config/Economy.luau` | Upgrade costs and rebirth curve |
| `src/shared/Config/Layout.luau` | Plot size, belt, and button positions |
| `src/shared/Config/Palette.luau` | World colors |
| `src/shared/Format.luau` | Compact cash text (`1.2K`, `3.4M`) |
| `src/server/` | Cash, purchases, rebirth, saving, and the part simulation |
| `src/server/Ambience.luau` | Lighting, atmosphere, and baseplate size on play |
| `src/client/Ui/` | Mobile HUD, shop, rebirth prompt, and the opening hint |
| `src/client/TycoonClient.luau` | Button billboards and the next-machine highlight |
| `docs/CONTRACT.md` | Rules every lane follows |
| `docs/DROP_VISUALS.md` | Proposed shape of each dropper's drop |
| `marketing/` | Titles, description, and image prompts |

The server is the only authority for currency and unlocks. Clients send an upgrade id or a rebirth request, never an amount.

## Studio

Rojo 7.7.1 serves this place:

```bash
rojo serve
```

Build a place file:

```bash
rojo build -o Place.rbxlx
```

Connect from Roblox Studio with the Rojo plugin (7.7.1). In Cursor, the Rojo control is the rocket button in the bottom-right status bar, or **Rojo: Open Menu** in the Command Palette. It appears when `default.project.json` is in the workspace.

Plot spacing and button positions are in `src/shared/Config/Layout.luau`. Colors are in `src/shared/Config/Palette.luau`. Lighting is reapplied from `src/server/Ambience.luau` when the server starts.

Cash, rebirths, and owned machines save to the `Foundry_v1` DataStore. In Studio, turn on **Game Settings → Security → Enable Studio Access to API Services** before testing saves. The bay you claim is not saved; claim again and the machines come back.

From the repo root:

```bash
lune run tests/run.luau
selene src
stylua --check src tests
```
