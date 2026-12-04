# Store listing

Public name only. Code keeps the working title Foundry.

## Recommended title

Stamp, Belt, Cash

## Alternate titles

1. The Collector Pays
2. Foundry Dropper Tycoon
3. Claim. Stamp. Collect.
4. Molten Belt Tycoon
5. Droppers Don't Pay
6. Cash at the Collector
7. Rebirth the Foundry

## Description

```text
Run a foundry that stamps metal onto a belt and pays you only when each part hits the collector.

- Claim one free plot. One plot per player.
- Buy droppers. They stamp parts onto your belt. The first six fit in the opening minute.
- Cash lands when a part reaches the collector. The stamp itself does not pay.
- Upgraders raise what each part is worth. Floors open the next machines.
- Rebirth clears the plot, puts you back at starting cash, and multiplies your income.
- Every rebirth costs more than the one before it.
```

## qPTR

In the first 60 seconds the player should understand three rules and do them.

They understand that the empty plot becomes theirs when they claim it, that a dropper stamps a part onto a belt, and that cash is added only after that part reaches the collector. They claim one plot, buy droppers through the sixth, watch parts appear on the belt, and see at least one part hit the collector and move the cash balance. Rebirth, upgraders, and extra floors come after that opening minute.

Title words that set that expectation: **Stamp**, **Belt**, and **Cash**, in that order. Stamp is the dropper. Belt is where the part travels. Cash is named last, so the player expects the payout after the part rides the belt.

Description words that set it: "Claim one free plot" is the first action. "Buy droppers", "stamp parts onto your belt", and "first six" plus "opening minute" are the purchase pace. "Cash lands when a part reaches the collector" and "The stamp itself does not pay" repeat the title so the game page and the first minute agree. "Upgraders", "Floors", and "Rebirth" sit after those lines, so they read as the buys that follow the opening minute.

## Day 1

A player who finishes or nearly finishes the first rebirth has a reason to open the game again, and it is the economy they already touched.

Income multiplier is `1 + rebirths * multiplierPerRebirth`. Rebirth cost is `baseCost * costGrowth ^ rebirths`. A rebirth is allowed only with enough owned droppers and enough cash. It sets cash back to starting cash, clears the owned build, and adds one rebirth.

Someone who rebirths logs off with an empty plot and a higher multiplier. The next session starts at starting cash on a cleared plot. The same early droppers are bought again, and every part that hits the collector pays more because of that multiplier. The opening belt is the same machines and a bigger paycheck. That is the felt reward for yesterday's 45–60 minute build.

The next rebirth is the price of using that multiplier. After one rebirth the cost is `baseCost * costGrowth`, which is `costGrowth` times the first rebirth. The second session climbs that steeper cash wall: rebuild droppers, then upgraders and floors, and hold cash until the new price is payable. The higher multiplier makes the pile arrive faster. The price still steps up with every rebirth.

Someone who reached the pre-rebirth build and did not pay yet comes back to a standing plot and a visible rebirth cost. They already own the droppers the rebirth requires. The return is finishing that cash pile, taking the multiplier, and then facing the higher second price. Same climb, one purchase earlier.

The return is the saved multiplier and the more expensive next rebirth.
