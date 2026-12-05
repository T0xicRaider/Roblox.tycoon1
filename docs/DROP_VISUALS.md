# Drop visuals

Each dropper button is named for a part. The drop on the belt should be that part. Today every dropper stamps the same neon cube, tinted by bay. This document specifies a replacement model for all 30 droppers, built from anchored primitives, and the server API that spawns them on the path `PlotWorld` already uses.

This pass is design only. It does not change gameplay, saves, or the belt layout.

## What the belt does today

`PlotWorld.createIngot` builds one `Part` per drop:

| Property | Value |
| --- | --- |
| Name | `Ingot` |
| Size | `1.3, 1.3, 1.3` studs |
| Shape | Block |
| Material | Neon |
| Color | `Palette.zone(slot.zone)` |
| Anchored | true (`Parts.create`) |
| CanCollide / CanTouch / CanQuery | false |
| CastShadow | false |
| Cash | attribute `CashValue` = the dropper's `cashPerDrop` |

The cube's center is the only point the simulation moves. It slides from the dropper mouth to the chute lip, falls, then rides `+Z` at belt speed. Furnace gates multiply `CashValue` when that center crosses `gate.z`. The collector pays when the center crosses `collectorFrontZ`. Nothing uses touch, physics, or the part's mesh.

Every dropper has `dropInterval = 2`. The value below is the base `cashPerDrop`, before furnaces and before the rebirth multiplier. A model must not change that number.

Bay color comes from `Palette.zone`. `Layout` starts at zone 0 and increments when it reaches a `floor`, before that floor is recorded. The eight palette entries wrap with `(zone % 8) + 1`.

| Zone | Bay the drops belong to | Current cube color |
| --- | --- | --- |
| 0 | Starter, through the Bloomery | `255, 140, 48` |
| 1 | Crucible Bay | `255, 96, 122` |
| 2 | Rolling Hall | `255, 198, 72` |
| 3 | Hammer Mill | `64, 214, 176` |
| 4 | Forge Wing | `124, 154, 255` |
| 5 | Foundry Yard | `255, 128, 186` |
| 6 | Hearth Wing | `176, 136, 255` |

## Shape language

Models are assemblies of `Part` (block, cylinder, ball) and `WedgePart`. No `UnionOperation`, no `MeshPart`, no `SpecialMesh`, no `SurfaceAppearance`, no decals, no sounds, and no asset ids of any kind. A bore is a darker cylinder in `Palette.dark` (`16, 18, 32`), slightly longer than the piece it pierces. It reads as a hole at belt scale.

Piece offsets are in studs from the pivot, which is the point `PlotWorld` already writes. `+Y` is up, `+Z` points toward the collector, `+X` points to the right of the belt. Rotations in the tables are degrees. An omitted rotation is `0, 0, 0`. `CFrame.Angles` takes radians, so convert each component with `math.rad` before placing the piece:

```lua
local rx = math.rad(degX)
local ry = math.rad(degY)
local rz = math.rad(degZ)
pivot * CFrame.new(offset) * CFrame.Angles(rx, ry, rz)
```

A cylinder's length is its local X size. Its diameter is local Y (local Z matches Y). Yaw `0, 90, 0` lays it along world Z. Roll `0, 0, 90` stands it up on Y. A `WedgePart` slope faces local `+Z` and the vertical face is local `-Z`. Yaw `0, 180, 0` turns the slope toward world `-Z`. Balls are never rotated; the size box is the ellipsoid.

The silhouette bottom sits at `Y = -0.65`, which is half of today's `1.3` cube. Landing height stays `beltTop + 0.65 + 0.15`, so parts still meet the belt and the existing fall distance stays valid.

One piece per model carries the bay color, either as Neon with color `zone` or as Metal lerped toward `zone`. The rest is a body color, so a bolt reads as steel and a crucible-bay bolt still reads as crucible-bay. Body colors are `Color3.fromRGB` literals. Materials are only `SmoothPlastic`, `Metal`, `DiamondPlate`, `CorrodedMetal`, and `Neon`.

### Envelope

These limits are part of the design. A recipe that breaks them is wrong even if it looks better up close.

| Axis | Limit | Why |
| --- | --- | --- |
| X | ±0.62 (1.24 total) | Presses alternate left and right of the belt. Both still land at `beltX + slot.lane`, and those lanes are `-0.7` and `+0.7`, so the centers stay 1.4 apart. Today's cube is 1.3 wide and leaves a 0.1 gap. 1.24 leaves about 0.16. |
| Y | bottom −0.65, top ≤ 0.75 | Bottom matches the cube so the part sits on the belt. The top stays far under the furnace beam (`floorTop + 4.3`). |
| Z | ±1.10 (2.20 total) | Long stock lies along the belt, not across the lanes. The chute is 1.2 wide in this axis, so a 2.2 part overhangs it by about half a stud on each side while it slides. That overhang is along the belt once it lands. |
| Pieces | ≤ 6 | Counted below. The cap includes every visible primitive. |

The mouth is `0.85 × 0.32 × 0.85` and the chute deck is 0.22 thick, dropped `0.62` below the travel line (`Machines`, chute `CFrame`). Today's cube already sticks out of the mouth and kisses the chute. These models do the same. They are not required to fit inside the hopper.

The trunnion pins end exactly at `X = ±0.62`. Do not scale that model up.

## Summary

| Id | Button | Base value | Now | Proposed drop | Pieces |
| --- | --- | --- | --- | --- | --- |
| `slag-press` | Slag Press | 8 | 1.3 neon cube, zone 0 | Rough slag blank, hot top | 3 |
| `bolt-press` | Bolt Press | 8 | 1.3 neon cube, zone 0 | Standing bolt, hex head | 4 |
| `rivet-press` | Rivet Press | 10 | 1.3 neon cube, zone 0 | Mushroom rivet, copper dome | 3 |
| `plate-press` | Plate Press | 10 | 1.3 neon cube, zone 0 | Flat plate with a rib | 3 |
| `ingot-press` | Ingot Press | 12 | 1.3 neon cube, zone 0 | Tapered ingot | 4 |
| `billet-press` | Billet Press | 12 | 1.3 neon cube, zone 0 | Straight square bar | 3 |
| `nail-press` | Nail Press | 12 | 1.3 neon cube, zone 1 | Nail on its side, point forward | 3 |
| `washer-press` | Washer Press | 12 | 1.3 neon cube, zone 1 | Flat ring | 3 |
| `bracket-press` | Bracket Press | 16 | 1.3 neon cube, zone 1 | L-bracket with a gusset | 3 |
| `gear-press` | Gear Press | 16 | 1.3 neon cube, zone 1 | Hub and four teeth | 5 |
| `rail-press` | Rail Press | 20 | 1.3 neon cube, zone 2 | Rail section, small head | 4 |
| `beam-press` | Beam Press | 24 | 1.3 neon cube, zone 2 | Symmetric I-beam | 3 |
| `sheet-press` | Sheet Press | 24 | 1.3 neon cube, zone 2 | Thin sheet, one curled edge | 3 |
| `pipe-press` | Pipe Press | 28 | 1.3 neon cube, zone 2 | Tube with a dark bore | 3 |
| `axle-press` | Axle Press | 32 | 1.3 neon cube, zone 3 | Shaft with two collars | 3 |
| `sprocket-press` | Sprocket Press | 36 | 1.3 neon cube, zone 3 | Thin toothed disc and a bore | 6 |
| `anvil-press` | Anvil Press | 40 | 1.3 neon cube, zone 3 | Anvil body, face, and horn | 4 |
| `armor-press` | Armor Press | 48 | 1.3 neon cube, zone 3 | Thick plate and a weld spine | 3 |
| `turbine-press` | Turbine Press | 48 | 1.3 neon cube, zone 4 | Disc with four blades | 6 |
| `piston-press` | Piston Press | 56 | 1.3 neon cube, zone 4 | Skirt, crown, and rod | 3 |
| `chassis-press` | Chassis Press | 64 | 1.3 neon cube, zone 4 | Ladder frame | 5 |
| `crown-press` | Crown Press | 72 | 1.3 neon cube, zone 4 | Crown gear, teeth pointing up | 6 |
| `girder-press` | Girder Press | 80 | 1.3 neon cube, zone 5 | Deep I-section with rivets | 5 |
| `coil-press` | Coil Press | 88 | 1.3 neon cube, zone 5 | Strap-bound coil | 3 |
| `hull-press` | Hull Press | 96 | 1.3 neon cube, zone 5 | Cambered hull plate | 3 |
| `keel-press` | Keel Press | 112 | 1.3 neon cube, zone 5 | T-section keel bar | 3 |
| `die-press` | Die Press | 120 | 1.3 neon cube, zone 6 | Die block, cavity, guide pins | 4 |
| `mandrel-press` | Mandrel Press | 140 | 1.3 neon cube, zone 6 | Stepped bar and a nose | 4 |
| `trunnion-press` | Trunnion Press | 160 | 1.3 neon cube, zone 6 | Block with side pins | 3 |
| `keystone-press` | Keystone Press | 200 | 1.3 neon cube, zone 6 | Stepped keystone | 4 |

Neighboring shapes that could be confused are separated on purpose:

- Slag is a lumpy corroded chunk. The ingot has tapered ends. The billet is a clean square bar. The die is a tooled block with pins.
- The bolt stands up and has a hex head. The rivet is a short mushroom. The nail lies down and points `+Z`. The piston is a fat skirt with a rod. The axle is a long horizontal shaft with two collars. The mandrel is that shaft with one collar and a nose.
- The plate is thick with a rib. The sheet is thinner, brighter, and curled on one edge. Armor is a heavy slab. Hull plate is red oxide and cambered.
- The rail has a wide foot and a narrow head. The beam has two equal flanges. The girder is deeper, longer, and riveted. The keel is a T, not an I.
- The gear has four chunky radial teeth. The sprocket is flatter, darker, and bored. The crown gear's teeth point up. The turbine's blades are long and thin on a smooth disc.

## Recipes

Sizes and offsets are studs. Rotation is degrees. `zone` means `Palette.zone(slot.zone)` at spawn. `dark` means `16, 18, 32`.

### `slag-press` — Slag Press

Current: `1.3` cube, Neon `255, 140, 48`, value 8. A rough blank, not a machined bar.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Bloom | Block | `1.10, 0.72, 1.05` | `0, -0.29, 0` | | `90, 62, 48` | CorrodedMetal |
| Lump | Ball | `0.40, 0.30, 0.36` | `0.28, -0.05, 0.22` | | `68, 46, 36` | CorrodedMetal |
| HotTop | Block | `0.62, 0.10, 0.55` | `0, 0.12, 0` | | zone | Neon |

### `bolt-press` — Bolt Press

Current: `1.3` cube, Neon `255, 140, 48`, value 8. Stands on the shank. Two overlapping squares, one yawed 45°, read as a hex head. The yawed head reaches `X = ±0.44`.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Shank | Cylinder | `0.90, 0.32, 0.32` | `0, -0.20, 0` | `0, 0, 90` | `186, 194, 204` | Metal |
| Head | Block | `0.62, 0.22, 0.62` | `0, 0.36, 0` | | `168, 176, 186` | Metal |
| HeadTurn | Block | `0.62, 0.22, 0.62` | `0, 0.36, 0` | `0, 45, 0` | `168, 176, 186` | Metal |
| Ring | Cylinder | `0.08, 0.50, 0.50` | `0, 0.22, 0` | `0, 0, 90` | zone | Neon |

### `rivet-press` — Rivet Press

Current: `1.3` cube, Neon `255, 140, 48`, value 10. Short shank, domed copper head, bucked tail.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Shank | Cylinder | `0.50, 0.34, 0.34` | `0, -0.40, 0` | `0, 0, 90` | `176, 186, 196` | Metal |
| Dome | Ball | `0.70, 0.48, 0.70` | `0, 0.02, 0` | | `184, 122, 74` | Metal |
| Tail | Cylinder | `0.10, 0.48, 0.48` | `0, -0.60, 0` | `0, 0, 90` | zone | Neon |

### `plate-press` — Plate Press

Current: `1.3` cube, Neon `255, 140, 48`, value 10. A flat slab with a lengthwise rib and a sheared edge. Thicker and duller than the sheet.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Slab | Block | `1.15, 0.22, 1.45` | `0, -0.54, 0` | | `168, 176, 188` | DiamondPlate |
| Rib | Block | `0.16, 0.12, 1.20` | `0, -0.37, 0` | | `148, 156, 168` | Metal |
| Edge | Block | `1.15, 0.10, 0.08` | `0, -0.50, 0.75` | | zone | Neon |

### `ingot-press` — Ingot Press

Current: `1.3` cube, Neon `255, 140, 48`, value 12. This is the only tapered ingot. The wedges' vertical faces butt the body at `Z = ±0.525`.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Body | Block | `0.80, 0.50, 1.05` | `0, -0.40, 0` | | `142, 98, 62` | CorrodedMetal |
| Nose | Wedge | `0.80, 0.50, 0.38` | `0, -0.40, 0.715` | | `142, 98, 62` | CorrodedMetal |
| Tail | Wedge | `0.80, 0.50, 0.38` | `0, -0.40, -0.715` | `0, 180, 0` | `142, 98, 62` | CorrodedMetal |
| Cap | Block | `0.46, 0.08, 0.62` | `0, -0.11, 0` | | zone | Neon |

### `billet-press` — Billet Press

Current: `1.3` cube, Neon `255, 140, 48`, value 12. A straight bar. The `+Z` end is the hot cut; the other end is a cold saw mark.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Bar | Block | `0.52, 0.52, 1.90` | `0, -0.39, 0` | | `150, 158, 170` | Metal |
| HotEnd | Block | `0.52, 0.52, 0.08` | `0, -0.39, 0.97` | | zone | Neon |
| ColdEnd | Block | `0.52, 0.52, 0.08` | `0, -0.39, -0.97` | | `96, 102, 112` | Metal |

### `nail-press` — Nail Press

Current: `1.3` cube, Neon `255, 96, 122`, value 12. Lies on its side, head toward `-Z`, chisel point toward the collector. The head is the belt contact, so the shank shares the head's center height and sits slightly above the belt.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Shank | Cylinder | `1.22, 0.16, 0.16` | `0, -0.45, -0.03` | `0, 90, 0` | `190, 196, 204` | Metal |
| Head | Cylinder | `0.10, 0.40, 0.40` | `0, -0.45, -0.62` | `0, 90, 0` | zone | Neon |
| Point | Wedge | `0.16, 0.16, 0.36` | `0, -0.45, 0.76` | | `190, 196, 204` | Metal |

### `washer-press` — Washer Press

Current: `1.3` cube, Neon `255, 96, 122`, value 12. A disc, a dark bore, and a neon rim. The bore is a fake hole.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Disc | Cylinder | `0.16, 0.95, 0.95` | `0, -0.57, 0` | `0, 0, 90` | `186, 194, 204` | Metal |
| Bore | Cylinder | `0.20, 0.32, 0.32` | `0, -0.55, 0` | `0, 0, 90` | dark | Metal |
| Rim | Cylinder | `0.06, 0.98, 0.98` | `0, -0.50, 0` | `0, 0, 90` | zone | Neon |

### `bracket-press` — Bracket Press

Current: `1.3` cube, Neon `255, 96, 122`, value 16. An L: foot along `+Z`, back plate standing at `-Z`, gusset in the corner. The gusset's tall face sits inside the back plate. The back plate is lerped 35% toward the bay color.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Foot | Block | `0.80, 0.14, 0.70` | `0, -0.58, 0.18` | | `176, 184, 194` | DiamondPlate |
| Back | Block | `0.80, 0.70, 0.14` | `0, -0.30, -0.17` | | `176, 184, 194`, zone tint 0.35 | Metal |
| Gusset | Wedge | `0.28, 0.42, 0.42` | `0, -0.44, 0.06` | | `150, 158, 170` | Metal |

### `gear-press` — Gear Press

Current: `1.3` cube, Neon `255, 96, 122`, value 16. Four chunky teeth buried slightly in a bay-colored hub (tooth center at radius `0.44`, hub radius `0.36`). No bore, so it stays distinct from the sprocket.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Hub | Cylinder | `0.28, 0.72, 0.72` | `0, -0.51, 0` | `0, 0, 90` | zone | Metal |
| Tooth | Block | `0.22, 0.28, 0.22` | `0.44, -0.51, 0` | | `168, 176, 186` | Metal |
| Tooth | Block | `0.22, 0.28, 0.22` | `-0.44, -0.51, 0` | | `168, 176, 186` | Metal |
| Tooth | Block | `0.22, 0.28, 0.22` | `0, -0.51, 0.44` | | `168, 176, 186` | Metal |
| Tooth | Block | `0.22, 0.28, 0.22` | `0, -0.51, -0.44` | | `168, 176, 186` | Metal |

### `rail-press` — Rail Press

Current: `1.3` cube, Neon `255, 198, 72`, value 20. Foot wider than the head. The neon cap is the cut face on the head's `+Z` end.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Foot | Block | `0.72, 0.12, 2.05` | `0, -0.59, 0` | | `96, 102, 112` | Metal |
| Web | Block | `0.16, 0.36, 2.05` | `0, -0.35, 0` | | `110, 116, 126` | Metal |
| Head | Block | `0.36, 0.18, 2.05` | `0, -0.08, 0` | | `128, 134, 144` | Metal |
| Cut | Block | `0.36, 0.18, 0.06` | `0, -0.08, 1.04` | | zone | Neon |

### `beam-press` — Beam Press

Current: `1.3` cube, Neon `255, 198, 72`, value 24. Equal flanges, shorter than the girder, no rivets. The top flange is lerped 45% toward the bay color.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Flange | Block | `0.82, 0.12, 1.85` | `0, -0.59, 0` | | `132, 140, 152` | Metal |
| Web | Block | `0.16, 0.46, 1.85` | `0, -0.30, 0` | | `132, 140, 152` | Metal |
| Flange | Block | `0.82, 0.12, 1.85` | `0, -0.01, 0` | | `132, 140, 152`, zone tint 0.45 | Metal |

### `sheet-press` — Sheet Press

Current: `1.3` cube, Neon `255, 198, 72`, value 24. Thinner and brighter than the plate. The curl is a cylinder along the `+X` edge. The neon lip is the opposite edge.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Panel | Block | `1.20, 0.08, 1.90` | `0, -0.61, 0` | | `198, 206, 216` | SmoothPlastic |
| Curl | Cylinder | `1.70, 0.18, 0.18` | `0.50, -0.56, 0` | `0, 90, 0` | `180, 188, 198` | Metal |
| Lip | Block | `0.08, 0.08, 1.70` | `-0.58, -0.61, 0` | | zone | Neon |

### `pipe-press` — Pipe Press

Current: `1.3` cube, Neon `255, 198, 72`, value 28. The dark bore sticks out both ends. The neon ring sits on the `+Z` cut.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Wall | Cylinder | `1.85, 0.52, 0.52` | `0, -0.39, 0` | `0, 90, 0` | `120, 148, 168` | Metal |
| Bore | Cylinder | `2.00, 0.26, 0.26` | `0, -0.39, 0` | `0, 90, 0` | dark | Metal |
| Rim | Cylinder | `0.08, 0.52, 0.52` | `0, -0.39, 0.90` | `0, 90, 0` | zone | Neon |

### `axle-press` — Axle Press

Current: `1.3` cube, Neon `64, 214, 176`, value 32. Two equal collars, no nose. Collars are lerped 40% toward the bay color and share the shaft's bottom.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Shaft | Cylinder | `1.70, 0.26, 0.26` | `0, -0.52, 0` | `0, 90, 0` | `186, 192, 200` | Metal |
| Collar | Cylinder | `0.22, 0.42, 0.42` | `0, -0.44, -0.62` | `0, 90, 0` | `186, 192, 200`, zone tint 0.40 | Metal |
| Collar | Cylinder | `0.22, 0.42, 0.42` | `0, -0.44, 0.62` | `0, 90, 0` | `186, 192, 200`, zone tint 0.40 | Metal |

### `sprocket-press` — Sprocket Press

Current: `1.3` cube, Neon `64, 214, 176`, value 36. Flatter and darker than the gear, with a visible bore. Teeth sit at radius `0.46` so they bite into the hub (hub radius `0.39`). This recipe is at the six-piece cap.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Hub | Cylinder | `0.18, 0.78, 0.78` | `0, -0.56, 0` | `0, 0, 90` | zone | Metal |
| Bore | Cylinder | `0.22, 0.28, 0.28` | `0, -0.54, 0` | `0, 0, 90` | dark | Metal |
| Tooth | Block | `0.16, 0.18, 0.16` | `0.46, -0.56, 0` | | `70, 74, 82` | Metal |
| Tooth | Block | `0.16, 0.18, 0.16` | `-0.46, -0.56, 0` | | `70, 74, 82` | Metal |
| Tooth | Block | `0.16, 0.18, 0.16` | `0, -0.56, 0.46` | | `70, 74, 82` | Metal |
| Tooth | Block | `0.16, 0.18, 0.16` | `0, -0.56, -0.46` | | `70, 74, 82` | Metal |

### `anvil-press` — Anvil Press

Current: `1.3` cube, Neon `64, 214, 176`, value 40. Base, narrow waist, working face, horn toward `+Z`. The horn wedge's vertical face meets the face block near `Z = 0.46`. The face is lerped 30% toward the bay color.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Base | Block | `0.85, 0.22, 0.72` | `0, -0.54, -0.08` | | `54, 56, 64` | Metal |
| Waist | Block | `0.32, 0.18, 0.36` | `0, -0.34, -0.08` | | `70, 72, 80` | Metal |
| Face | Block | `0.46, 0.16, 0.78` | `0, -0.17, 0.08` | | `90, 94, 102`, zone tint 0.30 | Metal |
| Horn | Wedge | `0.22, 0.16, 0.48` | `0, -0.17, 0.70` | | `70, 72, 80` | Metal |

### `armor-press` — Armor Press

Current: `1.3` cube, Neon `64, 214, 176`, value 48. A thick slab, a neon weld spine, and a chamfer on the `+Z` lip. The chamfer wedge is yawed 180° so its vertical face is the outer lip.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Slab | Block | `1.15, 0.42, 1.45` | `0, -0.44, 0` | | `72, 78, 70` | DiamondPlate |
| Spine | Block | `0.22, 0.16, 1.20` | `0, -0.15, 0` | | zone | Neon |
| Lip | Wedge | `1.15, 0.20, 0.28` | `0, -0.33, 0.82` | `0, 180, 0` | `58, 64, 56` | Metal |

### `turbine-press` — Turbine Press

Current: `1.3` cube, Neon `124, 154, 255`, value 48. A smooth disc and four thin blades, plus a neon cap. Blade roots start inside the disc (disc radius `0.31`, blade inner edge at `0.22`). At the six-piece cap. Distinct from the gear because the blades are long and the disc has no stubby teeth.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Disc | Cylinder | `0.18, 0.62, 0.62` | `0, -0.56, 0` | `0, 0, 90` | `150, 170, 188` | Metal |
| Blade | Block | `0.10, 0.14, 0.36` | `0, -0.42, 0.40` | | `186, 198, 210` | SmoothPlastic |
| Blade | Block | `0.10, 0.14, 0.36` | `0, -0.42, -0.40` | | `186, 198, 210` | SmoothPlastic |
| Blade | Block | `0.36, 0.14, 0.10` | `0.40, -0.42, 0` | | `186, 198, 210` | SmoothPlastic |
| Blade | Block | `0.36, 0.14, 0.10` | `-0.40, -0.42, 0` | | `186, 198, 210` | SmoothPlastic |
| Cap | Cylinder | `0.16, 0.22, 0.22` | `0, -0.39, 0` | `0, 0, 90` | zone | Neon |

### `piston-press` — Piston Press

Current: `1.3` cube, Neon `124, 154, 255`, value 56. Fat skirt, a slightly wider crown, a thin rod. The crown is the hot machined face.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Skirt | Cylinder | `0.62, 0.58, 0.58` | `0, -0.34, 0` | `0, 0, 90` | `188, 192, 196` | Metal |
| Crown | Cylinder | `0.14, 0.64, 0.64` | `0, 0.04, 0` | `0, 0, 90` | zone | Neon |
| Rod | Cylinder | `0.50, 0.18, 0.18` | `0, 0.36, 0` | `0, 0, 90` | `160, 164, 170` | Metal |

### `chassis-press` — Chassis Press

Current: `1.3` cube, Neon `124, 154, 255`, value 64. Two rails and two crossmembers, with a bay-tinted pan between them. It reads as a frame, where the beam reads as one solid section.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Rail | Block | `0.14, 0.20, 2.05` | `-0.36, -0.55, 0` | | `40, 44, 52` | Metal |
| Rail | Block | `0.14, 0.20, 2.05` | `0.36, -0.55, 0` | | `40, 44, 52` | Metal |
| Cross | Block | `0.86, 0.12, 0.14` | `0, -0.51, 0.62` | | `52, 56, 64` | Metal |
| Cross | Block | `0.86, 0.12, 0.14` | `0, -0.51, -0.62` | | `52, 56, 64` | Metal |
| Pan | Block | `0.58, 0.06, 1.05` | `0, -0.42, 0` | | `40, 44, 52`, zone tint 0.30 | SmoothPlastic |

### `crown-press` — Crown Press

Current: `1.3` cube, Neon `124, 154, 255`, value 72. Brass disc, four teeth standing up off the face, neon hub. Teeth stay inside the disc radius (`0.44`) because a crown gear's teeth are axial. At the six-piece cap.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Disc | Cylinder | `0.16, 0.88, 0.88` | `0, -0.57, 0` | `0, 0, 90` | `196, 154, 72` | Metal |
| Tooth | Block | `0.18, 0.32, 0.18` | `0.32, -0.33, 0` | | `176, 136, 58` | Metal |
| Tooth | Block | `0.18, 0.32, 0.18` | `-0.32, -0.33, 0` | | `176, 136, 58` | Metal |
| Tooth | Block | `0.18, 0.32, 0.18` | `0, -0.33, 0.32` | | `176, 136, 58` | Metal |
| Tooth | Block | `0.18, 0.32, 0.18` | `0, -0.33, -0.32` | | `176, 136, 58` | Metal |
| Hub | Cylinder | `0.22, 0.26, 0.26` | `0, -0.46, 0` | `0, 0, 90` | zone | Neon |

### `girder-press` — Girder Press

Current: `1.3` cube, Neon `255, 128, 186`, value 80. Deeper and longer than the beam (`Z` half-length `1.075`), weathered, with two neon rivets on the web.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Flange | Block | `0.68, 0.14, 2.15` | `0, -0.58, 0` | | `88, 92, 98` | CorrodedMetal |
| Web | Block | `0.18, 0.62, 2.15` | `0, -0.20, 0` | | `88, 92, 98` | CorrodedMetal |
| Flange | Block | `0.68, 0.14, 2.15` | `0, 0.18, 0` | | `104, 108, 114` | CorrodedMetal |
| Rivet | Ball | `0.14, 0.14, 0.14` | `0.12, -0.20, 0.55` | | zone | Neon |
| Rivet | Ball | `0.14, 0.14, 0.14` | `0.12, -0.20, -0.55` | | zone | Neon |

### `coil-press` — Coil Press

Current: `1.3` cube, Neon `255, 128, 186`, value 88. A short roll of strip on its side, dark bore, strap across the top in the bay color.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Roll | Cylinder | `0.62, 0.88, 0.88` | `0, -0.21, 0` | `0, 90, 0` | `166, 112, 64` | CorrodedMetal |
| Bore | Cylinder | `0.74, 0.28, 0.28` | `0, -0.21, 0` | `0, 90, 0` | dark | Metal |
| Strap | Block | `0.96, 0.10, 0.16` | `0, 0.23, 0` | | zone | Metal |

### `hull-press` — Hull Press

Current: `1.3` cube, Neon `255, 128, 186`, value 96. Red-oxide plate with a rising camber wedge toward `+Z` and a neon weld seam. The wedge's vertical face meets the plate near `Z = 0.50`.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Plate | Block | `1.18, 0.14, 1.40` | `0, -0.58, -0.15` | | `140, 56, 48` | Metal |
| Camber | Wedge | `1.18, 0.32, 0.55` | `0, -0.35, 0.78` | | `120, 48, 42` | Metal |
| Seam | Block | `0.10, 0.10, 1.20` | `0, -0.46, -0.15` | | zone | Neon |

### `keel-press` — Keel Press

Current: `1.3` cube, Neon `255, 128, 186`, value 112. A long T: wide shoe, narrow stem, one frame post. The post is lerped 50% toward the bay color. Not an I-beam and not a plain billet.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Shoe | Block | `0.55, 0.20, 2.10` | `0, -0.55, 0` | | `62, 70, 78` | Metal |
| Stem | Block | `0.26, 0.50, 2.10` | `0, -0.20, 0` | | `78, 86, 96` | Metal |
| Frame | Block | `0.26, 0.28, 0.16` | `0, 0.19, 0` | | `78, 86, 96`, zone tint 0.50 | Metal |

### `die-press` — Die Press

Current: `1.3` cube, Neon `176, 136, 255`, value 120. A brass block. The dark rectangle on top is the impression (a real cavity would need a union). Two neon guide pins stand on the top face.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Body | Block | `0.88, 0.70, 0.88` | `0, -0.30, 0` | | `204, 176, 96` | Metal |
| Cavity | Block | `0.36, 0.10, 0.36` | `0, 0.10, 0` | | dark | Metal |
| Pin | Cylinder | `0.32, 0.12, 0.12` | `0.26, 0.21, 0.26` | `0, 0, 90` | zone | Neon |
| Pin | Cylinder | `0.32, 0.12, 0.12` | `-0.26, 0.21, -0.26` | `0, 0, 90` | zone | Neon |

### `mandrel-press` — Mandrel Press

Current: `1.3` cube, Neon `176, 136, 255`, value 140. One stop collar, a stepped nose, a neon ball tip. The tip reaches `Z = 1.06`. Unlike the axle, the collar is only on the `-Z` end.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Bar | Cylinder | `1.45, 0.30, 0.30` | `0, -0.50, -0.20` | `0, 90, 0` | `210, 214, 220` | Metal |
| Collar | Cylinder | `0.16, 0.46, 0.46` | `0, -0.42, -0.82` | `0, 90, 0` | `180, 186, 194` | Metal |
| Nose | Cylinder | `0.40, 0.18, 0.18` | `0, -0.56, 0.72` | `0, 90, 0` | `210, 214, 220` | Metal |
| Tip | Ball | `0.16, 0.16, 0.16` | `0, -0.56, 0.98` | | zone | Neon |

### `trunnion-press` — Trunnion Press

Current: `1.3` cube, Neon `176, 136, 255`, value 160. A short body with pins sticking out on `±X`. Pin ends are exactly `±0.62`. Pin color is the bay color, material Metal. This is the across-belt silhouette; it must not gain length.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Body | Block | `0.62, 0.50, 0.55` | `0, -0.40, 0` | | `96, 108, 118` | Metal |
| Pin | Cylinder | `0.40, 0.26, 0.26` | `0.42, -0.28, 0` | | zone | Metal |
| Pin | Cylinder | `0.40, 0.26, 0.26` | `-0.42, -0.28, 0` | | zone | Metal |

### `keystone-press` — Keystone Press

Current: `1.3` cube, Neon `176, 136, 255`, value 200. Three steps, wider toward the top, and a neon boss on the `+Z` face. It is the last drop before rebirth, so the silhouette is the ceremony: a keystone, not another bar.

| Piece | Shape | Size | Offset | Rotation | Color | Material |
| --- | --- | --- | --- | --- | --- | --- |
| Foot | Block | `0.42, 0.24, 0.50` | `0, -0.53, 0` | | `224, 196, 140` | Metal |
| Mid | Block | `0.64, 0.24, 0.62` | `0, -0.29, 0` | | `210, 180, 122` | Metal |
| Crown | Block | `0.90, 0.24, 0.74` | `0, -0.05, 0` | | `196, 164, 104` | Metal |
| Boss | Block | `0.28, 0.16, 0.08` | `0, -0.12, 0.40` | | zone | Neon |

## Performance

The belt is kinematic. `advanceDrop` adds `speed * dt` to the pivot's Z and sets a CFrame. Selling is that Z crossing `collectorFrontZ`. Turning on collision would fight the CFrame write, pile parts up short of the collector, and stop the payout. Every piece stays:

- `Anchored = true`
- `CanCollide = false`, `CanTouch = false`, `CanQuery = false`
- `CastShadow = false`
- no `WeldConstraint` and no attachment

`Model:PivotTo` moves anchored pieces together. One call per drop per frame replaces today's one `CFrame` write. The pivot is the recipe origin, not the primary part's center, so an off-center nail still sells when its pivot crosses the collector.

There is no per-drop particle and no `Attachment`. Heat is a Neon piece. The dropper mouth already flashes for `0.18` seconds in `createIngot`; that stays the spawn cue. A spark emitter on every drop would be the expensive object, and these recipes do not add one.

`MAX_DROPS` stays 300 per plot. Travel time is `beltReferenceLength / authoredSpeed` because belt speed is scaled by `beltLength / beltReferenceLength`. That is about `8.5` seconds at the base speed of 16 and about `2.6` seconds at Casting Belt's 52. With a 2 second interval, one dropper has about four drops alive on the slow belt and about one on the fast belt. The purchase chain does not let all 30 droppers run on the slow belt. A full hearth line on the fast belt is on the order of 40 drops per plot. Six plots at six pieces is on the order of 1,500 replicated parts, all anchored and out of the physics broadphase. The 300 cap remains the safety valve.

### Pool

`Instance.new` on every stamp, 30 droppers, six plots, is the cost to avoid. Each plot keeps a Lua table of idle models keyed by upgrade id.

- `acquire` takes an idle model or builds one, then parents it to `plot.dropsFolder`.
- `release` on pay, discard, or `clearDrops` sets `Parent = nil` and returns it to the table. Nil-parented models do not replicate and do not render. A pool folder in `Workspace` would, so the idle parent is nil.
- Idle cap is 2 per upgrade id per plot. Past that, `Destroy`.
- The pool survives a claim change. `clearDrops` releases active drops into it. Destroy the pool only when the plot model is destroyed.
- Do not prebuild all 30 recipes. The first stamp of a tier builds one model; the cap keeps two after that.

Worst idle retention is `6 plots × 30 ids × 2 models × 6 pieces`, and only after a server has actually spawned every tier on every plot. Active parts dominate before that.

## How it hooks the spawn and sell path

Layout, mouth, lip, lane, belt speed, furnace gates, and the collector test stay where they are. Presses alternate left and right (`Layout`: odd droppers on the left, even on the right, chutes aimed inward). Both sides still set `lane` to `-0.7` or `+0.7`, so neighboring drops on the belt are 1.4 studs apart in X, the same gap the envelope was written for. A left chute and a right chute both run mostly along X, and the chute is still 1.2 studs wide in Z, so the Z overhang note is unchanged. Recipes stay local to the pivot. If a later pass brings the two lanes closer than 1.4 studs, the X envelope has to shrink with them.

The only later edits in `PlotWorld` are the places that already talk about the single cube:

| Site | Change |
| --- | --- |
| `createIngot` | `acquire` a model instead of `Parts.create` of the cube. Set `CashValue` on `PrimaryPart`. `landY` uses `recipe.pivotDrop` (0.65 for every recipe here, including the fallback). |
| `stepOntoBelt` | `pivotTo` the model. Keep writing `drop.x`, `drop.y`, `drop.z` from the pivot. |
| `advanceDrop` | Same pivot write. Gate math and the collector test keep using the pivot. `Drop.part` remains the `PrimaryPart`, so `Parent` checks and `SetAttribute("CashValue", value)` stay. |
| `clearDrops` and the pay/discard branch | `release` instead of `Destroy`. |

`Drop.part.Parent == nil` still means the drop is gone. A pooled model is parented nil only after it has been removed from `plot.drops`.

Yaw stays 0 for the whole slide, fall, and ride. The long axis is world Z the entire way. Do not rotate the model to follow the chute in the first implementation. Phase 4 playtest is where a rail hanging off the 1.2 chute either looks fine or earns a follow-up.

### `DropModels` API

Two modules, one name, two require paths. The shared module has no `game` use, so `lune` can load it the way it loads `Layout`. The server module is the only one that calls `Instance.new`.

`src/shared/Config/DropModels.luau`:

```lua
export type Shape = "Block" | "Cylinder" | "Ball" | "Wedge"

export type Piece = {
	name: string,
	shape: Shape,
	size: { number }, -- X, Y, Z
	offset: { number }, -- X, Y, Z
	rotation: { number }?, -- degrees, omitted means 0, 0, 0; builder uses math.rad
	color: { number } | "zone" | "dark",
	material: "SmoothPlastic" | "Metal" | "DiamondPlate" | "CorrodedMetal" | "Neon",
	zoneTint: number?, -- lerp the body color toward the bay color, 0..1
}

export type Recipe = {
	id: string,
	pivotDrop: number, -- 0.65
	pieces: { Piece },
}

-- Specific recipe, or the fallback cube if id is unknown.
function DropModels.get(id: string): Recipe

-- The current drop: one Block, size 1.3, color "zone", material Neon, pivotDrop 0.65.
function DropModels.fallback(): Recipe

-- World AABB of the recipe around the pivot, using the rotation rules above.
-- Cylinders use length along local X and radius max(Y, Z) / 2.
function DropModels.extent(recipe: Recipe): (number, number, number, number, number, number)
```

`src/server/DropModels.luau`, required as `script.Parent.DropModels` from server modules:

```lua
export type Pool = {
	idle: { [string]: { Model } },
}

function DropModels.pool(): Pool
function DropModels.acquire(pool: Pool, recipe: Recipe, zoneColor: Color3): Model
function DropModels.release(pool: Pool, model: Model)
function DropModels.destroyPool(pool: Pool)
function DropModels.pivotTo(model: Model, position: Vector3)
```

`acquire` builds each piece with the shared `Parts.create` rules (anchored, locked, smooth surfaces), then applies the flags in the performance section. It sets `model.Name` to the recipe id, assigns `PrimaryPart` to the first piece, and sets `WorldPivot` so the pivot is the recipe origin rather than that piece's center. `CashValue` stays off this module. `PlotWorld` writes it, as it does now. The attribute is not added to `Contract`.

`get` returns `fallback()` for an id with no recipe. A missing model never stops the belt.

### Checks the implementation adds

`tests/run.luau` can require the shared module and assert, without Studio:

- Every `kind == "dropper"` id in `Economy.luau` has a recipe, and every recipe id is one of those droppers.
- `pivotDrop == 0.65`, piece count is between 1 and 6, and materials are in the allow list.
- `extent` stays inside `X ±0.62`, `Y` from `-0.65` to `0.75`, `Z ±1.10`. The bottom is within `0.02` of `-0.65`.
- No piece stores a number that looks like an asset id. Colors are RGB triples or the sentinels `zone` and `dark`.
- The fallback cube's extent is the current `1.3` cube.

Those checks belong to the implementation PR, not this one.

## Rollout

Each phase is a separate change. This document is phase 0. Gameplay files stay untouched until phase 1, and phase 1 should wait until the belt-layout edit has landed so `createIngot` is not being rewritten twice.

1. **Plumbing.** Add both modules with every id mapped to `fallback()`. Swap `PlotWorld` onto `acquire` / `pivotTo` / `release`. The belt looks the same. Add the lune envelope test. Playtest one plot: drops still slide, fall, pass a furnace, and pay at the collector, and leaving the plot clears them.
2. **First three.** `slag-press`, `bolt-press`, `rivet-press`. A new profile sees these within the first half-minute. Watch the chute mouth, the gap between the `±0.7` lanes, and the collector payout. The hex head and the rivet dome are the readability test, because they are the smallest silhouettes.
3. **Rest of the early line.** `plate-press`, `ingot-press`, `billet-press`, then the crucible four: nail, washer, bracket, gear. Confirm the ingot's tapers read against the billet's square ends, and the washer's fake bore reads from the claim pad.
4. **Long stock.** Rail, beam, sheet, pipe, then the hammer mill: axle, sprocket, anvil, armor. This is where chute overhang and lane gap matter most. If a rail looks like it misses the chute, the follow-up is a yaw toward the chute during `slide` and `fall` only, cleared when `motion` becomes `belt`. Do not add that yaw unless phase 4 shows the overhang.
5. **Late line.** Turbine through keystone, in bay order: forge wing, foundry yard, hearth wing. The keystone is the last drop before rebirth and should be obvious beside a die and a mandrel.
6. **Optional spin.** Only after the silhouettes are in. Candidates are pipe, axle, nail, and mandrel, spun about their own cylinder axis while `motion == "belt"`. The spin center is that axis, not the model pivot. A pivot spin would orbit the part off the belt and can push `drop.y` through the discard line (`beltTop - 2`) or the X discard (`beltHalfWidth + 1.5`). Default remains no spin. Gear, sprocket, crown, and turbine do not spin in this design; a spinning six-piece model is the wrong place to spend the frame.

Phases 3 through 5 can ship as one change if review is easier that way. They should not ship inside phase 1. Phase 1 is the behavior-preserving hook. Later phases only add recipe rows.

## Saves and Robux

Visuals are not profile data. `Foundry_v1` keeps version `1` and the fields it already writes: `cash`, `rebirths`, `owned`, `loginDay`, `streak`, `lastSeen`, plus the session `lock`. Owned ids already decide which droppers run, and the recipe is chosen from that id at spawn. Rebirth clears `owned` and the plot clears drops the way it does now. No new key, no version bump, no migration.

Nothing in this design is paid. No game pass, no developer product, no `MarketplaceService`, no `InsertService`, no Toolbox model, no texture id. Body colors and Neon bay tints are code. Every player, on every plot, sees the same drop for a given upgrade id.
