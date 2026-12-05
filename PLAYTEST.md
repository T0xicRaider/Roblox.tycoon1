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

### Droppers and pad signs

Droppers sit beside the belt, with a chute aimed at it. Each purchase pad has one sign: name, what it does, and the price.

1. Claim a bay and look at the first press. The chute should point at the belt, and the pad beside it should show one sign, not two.
2. Buy it. The sign should switch to owned, and the next sign should say whether you can afford it.

### Belt speed

The line starts at speed 16. Each belt is faster than the one before it: Slag 22, Rolling 30, Quench 40, Casting 52. Cash per second is unchanged. Parts just arrive sooner.

1. Claim a bay and buy through the Slag Belt.
2. Watch the belt slats and the ingots. They should speed up when the Slag Belt is bought, and again for each later belt.
3. Confirm the shop still shows the same prices. A belt should not change how fast cash piles up, only how soon each part pays.

### Next buy

A bar under the cash cards names the next machine and fills as you save for it. A gold beam points from your character to that button. Before you claim a bay, the beam points at the nearest gold claim pad.

1. On spawn, follow the beam to a CLAIM pad.
2. After claiming, the bar should say the Slag Press is free, and the beam should point at its button.
3. Buy it. The bar and the beam should move to the next machine you do not own yet.
4. When you can afford it, the bar turns green and reads ready.

### Daily streak and offline cash

The first join of the day pays a streak bonus. A new profile gets day 1: $100. After you own a dropper, leaving for at least a minute and joining again pays a quarter of your income for the time away, up to 2 hours. Old saves keep their cash and machines.

1. With API access on, press Play. A banner should say the day-1 login bonus. Cash should start at 100, not 0.
2. Buy a dropper, then stop the playtest.
3. Wait about a minute and play again. The banner should mention cash from while you were away, and the machines should still be there after you claim a bay.
4. Play again immediately. You should not get a second login bonus the same day.

### Buttons beside the machines

Each purchase pad sits next to the thing it buys. Dropper, furnace, floor, and collector buttons are on the left, where you spawn. Belt buttons are on the right of the belt. Prices, names, and purposes are unchanged.

1. Stand at the first press. Its button should be on the outer side of that press, not down an aisle and not beside the press next to it.
2. Walk up the left side. Each furnace button should sit just off that arch, and the collector button just off the collector.
3. At the start of the next bay, the floor button should be on the left path, in line with the first press of that wing.
4. Walk around the front of the belt. Each belt button should sit just off the belt. You should be able to step onto every pad without standing on the belt or under a chute.

### Rebirth goal

The first rebirth is still about 50 minutes away. A bar under the next buy shows how far the bay is toward it, and that the first rebirth raises income to x2. Every machine moves the count, including a belt, furnace, or floor. Prices, income, and saves are unchanged. An old save does not need a new schema.

1. On a fresh bay, wait until the cash cards finish loading. The rebirth bar should read `Rebirth to x2  ·  0/47`.
2. Buy the free Slag Press. The bar should read `Rebirth to x2  ·  1/47`, and the fill should grow.
3. Open Rebirth. It should say you have 1 of 30 presses, that the bar counts every machine on the way (1/47), and that rebirth raises income to x2. The confirm button stays dark.
4. Buy the Bolt Press. The bar should read `Rebirth to x2  ·  2/47`. A later belt, furnace, or floor should move the count by one as well.
5. Cash, prices, and the machines you already owned should be the same as before this build. Load an older save and confirm the cash, rebirths, and machines are still there.
6. Shrink the Studio window short, or use a phone-sized view. Shop and Rebirth stay tappable, and the opening hint does not cover them. If the rebirth bar no longer fits, it hides and the Rebirth button shows the same count, such as `Rebirth 1/47`.

### Named purchase

Buying a machine, from its pad or from the shop, names that machine on the banner. The banner uses the same amber as cash, not the red used for a failed buy. Prices, income, and saves are unchanged.

1. Claim a bay and step on the free Slag Press. A banner should read `Slag Press added to your bay.`
2. Buy the Bolt Press from its pad, or from the shop if you can afford it. The banner should name Bolt Press. If the shop is open, the same line shows at the top of the shop.
3. Step on a machine you cannot afford yet. The banner should say you need more cash, in red, and should not say it was added.
4. Cash, prices, and an older save's machines should be unchanged.

### Claim pads and the side stats

You spawn on the walk up to a bay, with that bay's gold claim pad straight ahead on the ground. The cash, income, and rebirth cards sit on the left, not in the middle of the view. Lighting is unchanged.

1. Press Play. You should be standing on an orange approach, looking at a gold CLAIM pad a short walk ahead. The pad is on the bay floor, not floating and not under the ground. The bay walls are visible beside it.
2. Step on the claim pad. The sign should switch to owned, and you should land inside that bay.
3. On a wide Studio window, the cash cards, the next-buy bar, and the rebirth bar are on the left edge. The middle of the screen shows the bay. Shop and Rebirth stay at the bottom of that left column, not under the cards.
4. Shrink the window to a phone width. Shop and Rebirth stay tappable, and the opening hint does not cover them.

### Bays appear on Play

Lighting.Technology is not written while the game is running. ShadowMap still comes from the place file. A lighting failure cannot skip building the bays.

1. Press Play and open the Output window. There should be no red errors. A warning about lighting, if one appears, still leaves the bays in the world.
2. You should see the bays and a gold claim pad ahead of you on the ground.

### Presses on both sides

Droppers alternate left and right along the belt. There is no Ingot Collector button. Parts still pay when they reach the collector at the end of the line. Walking is a little faster.

1. After you claim a bay, the Slag Press should be on the left of the belt and the Bolt Press on the right, a step further along. Each chute should point at the belt, and each button should sit on the outer side of its press.
2. The shop and the next-buy bar should not offer an Ingot Collector.
3. If you load an old save that already bought the Ingot Collector, cash should be $1,500 higher and that machine should not be in the bay. The other owned machines should still be there.
4. The blue-purple pads on the outer path are still there. They are the floor buys that open the next wing. Do not expect them to be gone.

### Drop shapes

Each press stamps the part it is named for. The part is built from blocks, wedges, cylinders, and balls. Cash, furnace multipliers, belt speed, and the collector payout are unchanged. A part still pays when its center reaches the collector. Saves stay on `Foundry_v1`.

1. Claim a bay and buy the free Slag Press. The drop is a rough dark lump with a bright top, not a plain glowing cube.
2. Buy the Bolt Press. Its drop stands up: a shaft and a hex head. It should ride the other lane from the slag blank without the two touching.
3. Buy the Rivet Press. Its drop is a short copper dome on a shank, smaller than the bolt.
4. As later presses are bought, the part on the belt should match that press:

| Press | What hits the belt |
| --- | --- |
| Slag Press | Rough corroded blank, hot top |
| Bolt Press | Standing bolt, hex head |
| Rivet Press | Short mushroom rivet, copper dome |
| Plate Press | Thick ribbed plate, sheared edge |
| Ingot Press | Tapered ingot |
| Billet Press | Straight square bar, one hot end |
| Nail Press | Nail on its side, point toward the collector |
| Washer Press | Flat ring with a dark center |
| Bracket Press | L-bracket |
| Gear Press | Hub and four chunky teeth |
| Rail Press | Rail section, wide foot and narrow head |
| Beam Press | Short I-beam with equal flanges |
| Sheet Press | Thin sheet with one curled edge |
| Pipe Press | Tube with a dark hole and a hot rim |
| Axle Press | Shaft with a collar at each end |
| Sprocket Press | Thin toothed disc with a hole |
| Anvil Press | Anvil with a horn |
| Armor Press | Thick plate with a bright spine |
| Turbine Press | Disc with four thin blades |
| Piston Press | Fat skirt, crown, and a rod |
| Chassis Press | Ladder frame |
| Crown Press | Brass gear whose teeth point up |
| Girder Press | Deep weathered I-beam with two rivets |
| Coil Press | Short coil with a strap |
| Hull Press | Red plate that rises at one end |
| Keel Press | Long T-shaped bar |
| Die Press | Brass block with two pins |
| Mandrel Press | Stepped bar with one collar and a round tip |
| Trunnion Press | Block with pins out the sides |
| Keystone Press | Three-step keystone with a bright boss |

5. Let a part pass a furnace you own. It should pay more at the collector, and the shape should stay the same.
6. Leave the bay. The parts should leave the belt. Reclaim it and the presses you still own should stamp the same shapes.
