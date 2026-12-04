# Saturday playtest

Studio cannot run in the agent environment. This is the checklist for the build on `main`.

## Sync

1. Fetch `main`.
2. In the repo, run `rojo serve` (Rojo 7.7.1). In Cursor that is the rocket button, or **Rojo: Open Menu**.
3. In Studio, connect the Rojo plugin. The bays are built when the server starts, so press **Play**.
4. For saves: **Game Settings → Security → Enable Studio Access to API Services**.

## Reset test data

The DataStore name is `Foundry_v1`. Studio and the published game do not share keys unless you are playing the published place. To start clean in Studio, use a different test account, or in the Creator Dashboard open the experience's Data Stores, find `Foundry_v1`, and delete the key `u_<your user id>`.

## What landed

### Belt speed

The line starts at speed 16. Each belt is faster than the one before it: Slag 22, Rolling 30, Quench 40, Casting 52. Cash per second is unchanged. Parts just arrive sooner.

1. Claim a bay and buy through the Slag Belt.
2. Watch the belt slats and the ingots. They should speed up when the Slag Belt is bought, and again for each later belt.
3. Confirm the shop still shows the same prices. A belt should not change how fast cash piles up, only how soon each part pays.
