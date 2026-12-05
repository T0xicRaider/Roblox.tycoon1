# Foundry economy pacing

This is the purchase math for `src/shared/Config/Economy.luau`. A fresh profile has zero rebirths and buys every upgrade in array order the moment it is affordable. Parts are assumed to reach the collector, so cash follows the contract estimate rather than belt travel time.

## Income

At zero rebirths the income multiplier is `1 + 0 * multiplierPerRebirth = 1`.

```
income per second = (sum of owned droppers' cashPerDrop / dropInterval) * (product of owned upgraders' valueMultiplier) * 1
```

Every dropper in this config has `dropInterval = 2`, so each dropper adds `cashPerDrop / 2` cash per second before furnaces. Upgraders multiply that whole sum. Belts, floors, and the collector do not change the estimate. Belt speed only changes how fast a part travels. The unowned belt runs at 16. Each belt purchase is faster than that and faster than the belt before it: 22, then 30, then 40, then 52. The seconds column below does not include travel time, so those speed changes do not move the cash curve. After each purchase the player has 0 cash left, because the wait is exactly `cost / income` and nothing is skipped. The seconds until the next purchase are therefore:

```
seconds to next = nextCost / incomePerSecondAfterThisPurchase
```

`nextCost` is the next upgrade's cost, or `rebirth.baseCost` after the final press.

## First six presses

Pads 1–6 are the first six droppers. `startingCash` is 0 and the Slag Press is free, so the clock is their income, not a starting pile.

| Step | Cost | Income after | Wait |
| --- | ---: | ---: | ---: |
| Buy Slag Press | 0 | 8/2 = 4/s | 25/4 = 6.25s |
| Buy Bolt Press | 25 | 4+4 = 8/s | 50/8 = 6.25s |
| Buy Rivet Press | 50 | 8+5 = 13/s | 100/13 = 7.69s |
| Buy Plate Press | 100 | 13+5 = 18/s | 150/18 = 8.33s |
| Buy Ingot Press | 150 | 18+6 = 24/s | 200/24 = 8.33s |
| Buy Billet Press | 200 | 24+6 = 30/s | collector wait, below |

Time to own all six:

```
25/4 + 50/8 + 100/13 + 150/18 + 200/24
= 25/2 + 100/13 + 50/3
= 2875/78
= 36.86 seconds
```

That is under the 60 second cap. The Billet Press row in the main table shows 66.67 seconds because the next purchase is the Slag Belt at $2,000. There is no Ingot Collector upgrade. Parts pay at the collector that is built with the bay.

## After the six pads

Furnace product along the chain:

```
2 * 2 * 1.5 * 2 * 1.5 * 2 * 2 = 72
```

Raw dropper sum at the end:

```
4+4+5+5+6+6 + 6+6+8+8 + 10+12+12+14 + 16+18+20+24 + 24+28+32+36 + 40+44+48+56 + 60+70+80+100
= 30 + 28 + 48 + 78 + 120 + 188 + 310
= 802 per second
```

Final income, still at multiplier 1:

```
802 * 72 = 57,744 per second
```

Each row after the opening pads uses the income from the previous row. Every one of those waits, including the rebirth save on the last row, is between 45 and 90 seconds.

| # | Upgrade | Kind | Cost | Change | Income/s after | Seconds to next |
| ---: | --- | --- | ---: | --- | ---: | ---: |
| 1 | Slag Press | dropper | 0 | +4/s (8/2s) | 4 | 6.25 |
| 2 | Bolt Press | dropper | 25 | +4/s (8/2s) | 8 | 6.25 |
| 3 | Rivet Press | dropper | 50 | +5/s (10/2s) | 13 | 7.69 |
| 4 | Plate Press | dropper | 100 | +5/s (10/2s) | 18 | 8.33 |
| 5 | Ingot Press | dropper | 150 | +6/s (12/2s) | 24 | 8.33 |
| 6 | Billet Press | dropper | 200 | +6/s (12/2s) | 30 | 66.67 |
| 7 | Slag Belt | belt | 2,000 | speed 22 | 30 | 83.33 |
| 8 | Bloomery Furnace | upgrader | 2,500 | ×2 | 60 | 66.67 |
| 9 | Crucible Bay | floor | 4,000 | — | 60 | 66.67 |
| 10 | Nail Press | dropper | 4,000 | +6/s (12/2s) | 72 | 69.44 |
| 11 | Washer Press | dropper | 5,000 | +6/s (12/2s) | 84 | 71.43 |
| 12 | Bracket Press | dropper | 6,000 | +8/s (16/2s) | 100 | 75.00 |
| 13 | Gear Press | dropper | 7,500 | +8/s (16/2s) | 116 | 68.97 |
| 14 | Annealing Furnace | upgrader | 8,000 | ×2 | 232 | 64.66 |
| 15 | Rolling Belt | belt | 15,000 | speed 30 | 232 | 86.21 |
| 16 | Rolling Hall | floor | 20,000 | — | 232 | 64.66 |
| 17 | Rail Press | dropper | 15,000 | +10/s (20/2s) | 272 | 73.53 |
| 18 | Beam Press | dropper | 20,000 | +12/s (24/2s) | 320 | 78.12 |
| 19 | Sheet Press | dropper | 25,000 | +12/s (24/2s) | 368 | 67.93 |
| 20 | Pipe Press | dropper | 25,000 | +14/s (28/2s) | 424 | 70.75 |
| 21 | Crucible Furnace | upgrader | 30,000 | ×1.5 | 636 | 78.62 |
| 22 | Hammer Mill | floor | 50,000 | — | 636 | 78.62 |
| 23 | Axle Press | dropper | 50,000 | +16/s (32/2s) | 732 | 68.31 |
| 24 | Sprocket Press | dropper | 50,000 | +18/s (36/2s) | 840 | 71.43 |
| 25 | Anvil Press | dropper | 60,000 | +20/s (40/2s) | 960 | 78.12 |
| 26 | Armor Press | dropper | 75,000 | +24/s (48/2s) | 1,104 | 67.93 |
| 27 | Quench Belt | belt | 75,000 | speed 40 | 1,104 | 72.46 |
| 28 | Blast Furnace | upgrader | 80,000 | ×2 | 2,208 | 56.61 |
| 29 | Forge Wing | floor | 125,000 | — | 2,208 | 67.93 |
| 30 | Turbine Press | dropper | 150,000 | +24/s (48/2s) | 2,496 | 80.13 |
| 31 | Piston Press | dropper | 200,000 | +28/s (56/2s) | 2,832 | 70.62 |
| 32 | Chassis Press | dropper | 200,000 | +32/s (64/2s) | 3,216 | 77.74 |
| 33 | Crown Press | dropper | 250,000 | +36/s (72/2s) | 3,648 | 68.53 |
| 34 | Temper Furnace | upgrader | 250,000 | ×1.5 | 5,472 | 54.82 |
| 35 | Foundry Yard | floor | 300,000 | — | 5,472 | 73.10 |
| 36 | Girder Press | dropper | 400,000 | +40/s (80/2s) | 6,192 | 64.60 |
| 37 | Coil Press | dropper | 400,000 | +44/s (88/2s) | 6,984 | 71.59 |
| 38 | Hull Press | dropper | 500,000 | +48/s (96/2s) | 7,848 | 76.45 |
| 39 | Keel Press | dropper | 600,000 | +56/s (112/2s) | 8,856 | 67.75 |
| 40 | Casting Belt | belt | 600,000 | speed 52 | 8,856 | 84.69 |
| 41 | Reverberatory Furnace | upgrader | 750,000 | ×2 | 17,712 | 70.57 |
| 42 | Hearth Wing | floor | 1,250,000 | — | 17,712 | 84.69 |
| 43 | Arc Furnace | upgrader | 1,500,000 | ×2 | 35,424 | 70.57 |
| 44 | Die Press | dropper | 2,500,000 | +60/s (120/2s) | 39,744 | 75.48 |
| 45 | Mandrel Press | dropper | 3,000,000 | +70/s (140/2s) | 44,784 | 66.99 |
| 46 | Trunnion Press | dropper | 3,000,000 | +80/s (160/2s) | 50,544 | 79.14 |
| 47 | Keystone Press | dropper | 4,000,000 | +100/s (200/2s) | 57,744 | 69.27 |

The seconds column is `nextCost / incomePerSecond` rounded to 2 decimals. Those displayed values sum to 3057.67. The unrounded sum is 3057.671 seconds. That is 50 seconds less than the old total, which included the removed Ingot Collector purchase.

## First rebirth

Rebirth cost at 0 rebirths is `baseCost * costGrowth ^ 0 = 4,000,000`.

```
4,000,000 / 57,744 = 250,000/3,609 = 69.27 seconds
```

That wait is the Keystone Press row above. Adding it to every earlier wait:

```
3057.671 seconds = 50.96 minutes
```

**Time to first rebirth: 50.96 minutes.**

`minimumOwnedDroppers` is 30, and the list has 30 droppers. The Keystone Press is last, and every id requires the previous id, so the furnaces, belts, and floors are on the path. Six starter presses are not enough to rebirth.

## Rebirth 2

`costGrowth` is 5, which is greater than 1. The second rebirth is paid with 1 rebirth already owned:

```
4,000,000 * 5 ^ 1 = 20,000,000
```

**Rebirth 2 cost: 20,000,000.**

After the first rebirth, cash resets to 0, the plot is cleared, and the income multiplier is `1 + 1 * 1 = 2`. The same purchases cost the same cash but arrive twice as fast, and the rebirth save uses the doubled final income:

```
rebuild = 1494.200 seconds = 24.90 minutes
rebirth 2 save = 20,000,000 / (57,744 * 2) = 173.18 seconds = 2.89 minutes
second session = 1667.378 seconds = 27.79 minutes
```

Income doubled and the cash gate quintupled, so the second rebirth is a full session of about 28 minutes, not another pass at the 69 second first gate.

## Return bonuses

These are not in the table above. A profile that already has cash, rebirths, and owned machines loads unchanged.

The first join of a UTC day pays a streak bonus. Day 1 through 7 pay 100, 250, 500, 1,000, 2,000, 3,500, and 5,000, multiplied by `1 + rebirths`. A missed day starts the streak over at day 1. A brand-new profile receives the day-1 bonus of 100 on top of `startingCash`.

Coming back after at least 60 seconds also pays offline cash: a quarter of the owned income per second, for at most 2 hours. That uses the saved machines, not time spent standing in the server.
