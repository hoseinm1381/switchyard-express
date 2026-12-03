# Switchyard Express visual style guide

The illustrated title screen sets the visual direction for the whole game. Whistlewood is a hand-painted valley inhabited by miniature engines with expressive silhouettes, railway signs, worked copper and warm window light. The interface extends that world through ticket stock, depot plaques, watch faces and workshop fittings.

## Color and type

| Role | Color | Use |
| --- | --- | --- |
| Deep evergreen | `#172b2a` | Route labels and ink on brass |
| Night enamel | `#2e242a` | Menu fittings and station panels |
| Slate blue | `#181e2a` | Settings and dispatch console surfaces |
| Ticket parchment | `#f0dec0` | Dispatch tickets and commendations |
| Cream | `#ffeed0` | Primary copy on dark surfaces |
| Warm fog | `#d6c6bd` | Supporting copy and secondary states |
| Brass | `#edb56f` | Primary actions, the selected route, rewards and rules |
| Workshop bronze | `#322820` | Currency badges and warm model surround |
| Poppy | `#f39c8b` | Blocked line, wrong route and failures |
| Leaf green | `#92b86f` | Owned, equipped and successful states |

Pair the warm parchment with dark ink and keep railway greens on terrain, live signal states and route indicators. Review contrast on the composited screens as well as against the flat colors.

Use Fraunces for the title, deck headings, coin counts and results figures. Use Nunito for labels, tickets and controls. Use Noto Sans Arabic as the Persian fallback and keep the localized text, numerals and layout direction. Give the Persian build enough vertical room for larger line metrics. Test navigation, balance, categories and purchase details at the largest setting.

## Composition and components

| Area | Direction |
| --- | --- |
| Main menu | Let the illustration establish the world. Group navigation with the active story ticket and keep utility actions near the top. |
| Campaign and mission selection | Print the six chapter stops on the existing illustrated valley. Put the chapter's dispatch tickets and progress under the map. Give the selected region and next eligible shift distinct states. |
| Garage and shop | Reserve roughly three-fifths of the horizontal content for the interactive workshop. Keep the model, viewport controls, illustrated catalog, ownership state and item actions visible together. List purchasable and chapter reward items on a fresh profile. The garage routes sales to the shop. |
| Gameplay and pause | Mount the model railway on a region-colored tabletop with drawn survey lines and keep it the largest surface. Place departure tickets beside it and dispatch controls immediately below. Pair color with a route chevron, hold bar, lock, closure mark or plain-language state. Preserve the track controls while paused. |
| Story and journal | Keep the original illustrations and voice. Center the shared conversation window over the yard or chapter illustration. Set the current line in a parchment speech bubble with a tail pointing at the lit cast portrait. Keep advance and skip controls together with line progress. Reopen finished conversations from the journal. |
| Results and progression | Give the result, rating, record or reward the first read. Group metrics like a station receipt and focus the next legal action. Use the same status language on the achievements board and end-of-shift reports. |
| Settings and credits | Structure dense material in readable groups. Use trim and illustrations to locate active groups and keep focus distinct from pointer hover. |

The Rail Coin is an embossed locomotive token on brass. Use the shared coin component for balances and rewards, and the same mark for prices. Keep the amount in locale digits. The accessibility name and tooltip spell out the currency. The confirmation includes the item, amount and an explicit cancellation path. The achievements catalog uses commendations and has no independent coin payout.

## Workshop art and motion

The workshop has a fixed timber and masonry shell with an interactive display track. Emphasize the engine's boiler, lamp, cab, wheel arrangement and class-specific parts before attending to the background. Furniture belongs at the perimeter. Preserve the existing 16 distinct named build meshes. Match material changes to visible paint, trim or mounted parts in context.

Use damped rotation and zoom, a reset button, and low-amplitude wheel and vapor movement. Keep preview ticks quiet and use the existing purchase, equip and reward cues. Honor Reduced Motion and the interface volume control. Keep display animation independent of dispatch simulation.

## Runtime review

Review full-size frames from the game at 1600 × 900, 1280 × 800, 1920 × 1080 and 844 × 390 landscape. Inspect keyboard focus, compact controls, enlarged Persian, the fresh Garage, at least three locomotive builds and a cosmetic attachment. Use the screenshots to check focal size, visible actions, legibility, meaningful use of space, regional atmosphere and whether the model and track remain readable in motion.

Keep runtime images in the [visual comparison gallery](qa/visual-recovery). Keep asset provenance and the Godot runtime file paths in the [project asset manifest](ASSET_LICENSE_MANIFEST.csv).
