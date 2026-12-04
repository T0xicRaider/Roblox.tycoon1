# Foundry hybrid tycoon contract

Working title: **Foundry**. A player claims one plot, buys droppers that stamp parts onto a belt, and earns cash only when those parts reach the collector. Rebirth clears the plot and multiplies income. The public store name is decided in `marketing/` and does not rename modules.

`src/shared/Contract.luau` is frozen. Do not add required fields or rename remotes, tags, or attributes.

## Authority

The server owns cash, unlocks, rebirths, and part values. The client may send an upgrade id or a rebirth request. It never sends a price, a payout, or a multiplier.

`leaderstats` and player attributes are a display copy of server state.

## Economy module

`src/shared/Config/Economy.luau` returns a `Contract.EconomyConfig`.

- `upgrades` is the intended purchase order.
- `requires` may only name earlier ids.
- Droppers set `cashPerDrop` and `dropInterval`.
- Upgraders set `valueMultiplier`.
- Belts set `beltSpeed`.
- Kinds are only `dropper`, `belt`, `upgrader`, `collector`, and `floor`.

Income multiplier is `1 + rebirths * rebirth.multiplierPerRebirth`.

Rebirth cost is `baseCost * costGrowth ^ rebirths`. A rebirth is allowed only when the player owns at least `minimumOwnedDroppers` droppers and has at least that much cash. Rebirth sets cash back to `startingCash`, clears owned upgrades, and adds one rebirth.

## Remotes

The server creates `ReplicatedStorage.Remotes` with these RemoteEvents:

| Name | Direction | Payload |
| --- | --- | --- |
| `RequestPurchase` | client to server | `upgradeId: string` |
| `RequestRebirth` | client to server | none |
| `Snapshot` | server to that player | `TycoonSnapshot` |
| `PurchaseResult` | server to that player | `upgradeId: string`, `ok: boolean`, `reason: string` |

The server also sets player attributes `Cash`, `Rebirths`, `Multiplier`, and `IncomePerSecond`.

`IncomePerSecond` is an estimate: for every owned dropper, add `cashPerDrop / dropInterval`, multiply by the income multiplier, then multiply by the product of owned upgraders' `valueMultiplier`. Real cash is awarded only when a part touches the collector.

## World

Six plots, built in code. Each plot has a claim pad tagged `TycoonClaim`. Claiming is free and limited to one plot per player. Purchased objects use the tags and attributes in `Contract.luau`. Pad touches call the same server purchase function as `RequestPurchase`.

## Pacing targets

These targets assume a fresh profile, purchases in array order, and no extra idle time.

- The first six droppers are all affordable within 60 seconds, counting starting cash and the income of the droppers bought along the way.
- Each later upgrade, until the last one required before rebirth, takes 45–90 seconds of income at the rate the player has just after the previous purchase.
- From a new profile, buying through the pre-rebirth build and then paying `baseCost` lands the first rebirth at 45–60 minutes.

## Who writes what

| Lane | Owns | Leaves alone |
| --- | --- | --- |
| Server and world | `src/server/**`, `src/client/TycoonClient.luau` | Contract, economy, `src/client/Ui/**`, `src/client/init.client.luau`, marketing |
| Economy | `src/shared/Config/Economy.luau`, `docs/economy-pacing.md` | Every other file |
| UI | `src/client/Ui/**` | Every other file. Entry stays `Ui.start`. |
| Store listing | `marketing/**` | Every code file |

`src/client/init.client.luau` loads `Ui` and `TycoonClient`. `src/server/init.server.luau` loads `TycoonServer.start`.
