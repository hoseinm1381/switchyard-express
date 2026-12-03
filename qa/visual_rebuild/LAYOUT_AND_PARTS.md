# Duck Parade layout and cosmetic mapping

## Mission 03

Approach A leads to turnout D. The upper path runs through signal J and the duck crossing before joining at G. The lower bypass runs through E and the staging signal F before the same merge. G feeds H. H selects Duckpond U or continues to I, where the player selects Bakery M or Mill Road L.

The direct signal starts on Hold. The bypass signal starts on Proceed. The staging section reserves E and F for one locomotive-and-wagon consist. E–F is 118 dispatch units long. A full consist occupies about 77 units, including the wagon gap and both body ends. The crossings close from 0–13, 30–39, and 66–75 dispatch seconds. Train entry is blocked when closed. An occupied crossing clears before its gates and ducks use the track. The stream bridge carries the approach west of D. The walking path crosses J–G at grade. Pond animation has no dispatch effect.

The layout replaces the old rail diamond and second origin with separated routes that meet at a single merge. Longitudinal Bézier tangents keep the rail centerlines continuous at the turnout and merge. Bakery is now a booked destination. All ten services start from A, and the first three have arrival deadlines at 30, 35, and 46 seconds. The mission ID, opening, closing, community delivery, and one-time progression rewards are retained. Timing records made on the original graph remain available in the save under the earlier layout revision.

### Reference solutions

- **Direct.** Keep the first turnout straight. Let the first train wait at J. Release J after the countdown reaches zero. Leave it on Proceed thereafter. The crossing itself holds new entries during later closure windows.
- **Staging.** Set D to the bypass. Set F to Hold and release it after the first train has waited briefly. Keep the first turnout on the bypass during the reference run. The staging panel reports occupancy and trains wait upstream when the section is reserved.
- **Both routes.** Use H and I for tickets in the order Duckpond, Duckpond, Bakery, Duckpond, Duckpond, Mill Road, Bakery, Duckpond, Duckpond, Mill Road. Keep an eye on the next running ticket and the turnout lock before changing a route.

| Strategy | First arrival | Shift completion | Total holds | Outcome |
| --- | ---: | ---: | ---: | --- |
| Direct | 20.70 s | 97.60 s | 14.83 s | 10 deliveries, 3 stars, mastery |
| Staging with an intentional hold | 18.07 s | 102.23 s | 7.30 s | 10 deliveries, 3 stars, mastery |

The staging route got the first train to Duckpond sooner and lowered total holds. The direct route finished the full timetable sooner.

## Train parts

The locomotive, passenger coach, and festival carriage share a 0.42 rail gauge, 0.145 wheel radius, and the existing rear and front coupler positions. Wheels and rods move with the consist. Wagon placement follows the track it traversed. Headlamps, exhaust, wheel centres, and couplers use named nodes. Snowplows, rescue, midnight and other specialist stock keep their service-specific fittings or base silhouettes.

| Socket | First choice | Second choice |
| --- | --- | --- |
| Chimney | Straight stack | Flared stack |
| Headlamp | Round housing | Lantern |
| Roof | Curved steel | Painted crown |
| Front | Pilot step | Cowcatcher |
| Whistle | Single whistle | Bell |
| Trim | Brass lining | Garland |

| Preset | Second choices fitted | Existing engine IDs |
| --- | --- | --- |
| Starter | Front | Default, 0_9 |
| Touring | Chimney, headlamp | 0_1, 0_3, 0_5, 0_7 |
| Festival | Headlamp, roof, front, trim | 0_0, 0_4, 0_10, 0_12, 0_14 |
| Royal | Chimney, roof, front, whistle | 0_2, 0_6, 0_8, 0_11, 0_13, 0_15 |

Catalog names, colors, prices, owned states, and existing equipped IDs continue to use the same save data. The Garage's **Starter engine parts** opens the default engine editor. **Engine parts** on a catalog card previews its fittings. The player can fit parts to an owned engine or the starter. Each choice is within the shared envelope. Out-of-range part data and fitting on unowned stock are rejected. Fitted selections are optional save entries keyed by engine ID. They have no price and no effect on train speed, braking, clearance, or dispatch rules. The starter override applies to standard steam services. Bakery and festival use their authored default presets when no catalog locomotive is equipped.

## Asset sources

The concept sheets guided silhouettes, warm materials, compositions, and the palette. The live game uses Blender geometry, Godot scenery and rendering code, and original raster dispatch icons. The editable source generators are [village buildings](../../art_source/construct_duck_village.py), [rolling stock](../../art_source/construct_parade_stock.py), and [dispatch icons](../../art_source/draw_dispatch_icons.py). See the [asset and license manifest](../../ASSET_LICENSE_MANIFEST.csv) for runtime paths and provenance.
