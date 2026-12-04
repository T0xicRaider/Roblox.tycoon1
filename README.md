# Foundry

A hybrid Roblox tycoon synced with Rojo. Players claim a plot, buy droppers that stamp parts onto a belt, and earn cash when those parts reach the collector. Rebirth clears the plot and multiplies income.

The public store name, description, and thumbnail prompts live in `marketing/` once that pass lands. Code keeps the working title Foundry.

## Layout

| Path | Role |
| --- | --- |
| `src/shared/Contract.luau` | Frozen remotes, tags, attributes, and types |
| `src/shared/Config/Economy.luau` | Upgrade costs and rebirth curve |
| `src/server/` | Cash, purchases, rebirth, and the part simulation |
| `src/client/Ui/` | Mobile HUD, shop, and rebirth prompt |
| `src/client/TycoonClient.luau` | Local cosmetics only |
| `docs/CONTRACT.md` | Rules every lane follows |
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

Connect from Roblox Studio with the Rojo plugin. In Cursor, the Rojo control is the rocket button in the bottom-right status bar, or **Rojo: Open Menu** in the Command Palette. It appears when `default.project.json` is in the workspace.
