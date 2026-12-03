# Switchyard Express 0.2.2 visual recovery

The original Garage allocated the broad side of its layout to an empty owned-items list. The workshop now occupies about 62% of the content width. The catalog shows available and chapter-locked products from the first visit. The camera frames each actual model on a rotating track with accessible zoom and reset controls. The 16 named builds retain their different locomotive bodies. The coin token has the same visual and localized currency name in each transaction.

[Garage comparison](qa/visual-recovery/garage-before-after.webp) · [Workshop models](qa/visual-recovery/workshop-models.webp) · [Screen comparisons 1](qa/visual-recovery/screen-comparisons-1.webp) · [Screen comparisons 2](qa/visual-recovery/screen-comparisons-2.webp) · [Regional yards](qa/visual-recovery/regional-yards.webp) · [Visual style guide](VISUAL_STYLE_GUIDE.md)

## Before and after

| Surface | Previous issue | Current composition and observed interaction |
| --- | --- | --- |
| Main menu | Utility balance absent from the illustrated title | Preserved the valley illustration and story ticket. Added the shared balance within the existing masthead. |
| Campaign map and mission selection | The itinerary pins had little connection to the shift list, which read as utility buttons | Added a visible rail itinerary, chapter-color ticket shelf, lock and train glyphs, current chapter and next-shift states. |
| Garage | Empty catalog and small preview at the right | Warm workshop bay dominates the layout. All six categories show catalog emblems and ownership or unlock states. Rotation, zoom, reset, purchase handoff, favorites and equip use the live model. |
| Shop and confirmation | Full-width text rows, small preview and plain coin text | Illustrated catalog and price badges, visible item name and token amount at confirmation, and feedback when a purchase enters the Garage. |
| Dispatch and pause | Unframed game board with an indistinct pause state | Regional tabletop frame, highlighted destination and selected engine, closure bars, consolidated lever rail, paused badge and readable departure tickets. Track controls remain available while paused. |
| Settings | One long single-column utility form | Separate language and accessibility controls from the audio desk. Added visible values and the current text size selection. |
| Dialogue | Chapter cast strip and subtitle actions sat in separate rows | Keep the original image, voice and cast together through a framed scene and subtitle tray. Opening radio uses the same materials and color accents. |
| Campaign and Endless reports | Short report on an otherwise mostly empty field | Two-column composition with an enlarged receipt, visible next action, regional artwork and the relevant dialogue or record details. |
| Endless selection | Route cards were largely plain text, with empty space beneath | Put each route behind a regional postcard with its own record and launch state, including the festival when unlocked. |
| Achievements | One full-width, low-density text list | Replace it with a commendations board, award emblems, unlock totals and readable states. Achievements retain their existing non-currency rewards. |
| Journal | Chapter and transcript entries competed in one scroll column | Separate chapter-scene index from the dispatch entries. Group voice lines by shift and give an empty journal a path back to the campaign. |
| Credits | Attribution links had no visual grouping or context | Pair a Whistlewood postcard and game credits with the grouped source list. Links remain available in the actual game. |

## Evidence and regression coverage

- The [before](qa/visual-recovery/before) and [after](qa/visual-recovery/after) folders contain Godot runtime frames at 1600 × 900, 1280 × 800, 1920 × 1080 and 844 × 390. The after set includes enlarged Persian with RTL layout, four cosmetic previews, the first shift and the six regional yards.
- The workshop contract checks the showroom width, fresh stock and locked stock, control input, eased rotation and zoom, reset, price labels, cancel, one purchase debit, equip, unequip, and actual profile reload. The Persian UI suite checks visible localized product prices and RTL layout.
- Automated regression passed all 48 campaign shifts at mastery, five Endless seeds and the festival. Twelve projected input replays covered all six chapter finales. All 66 protected dispatch traces and 54 yard checks passed. The 64 cosmetic IDs, 30 commendations, version-1 profile recovery, advertised reward accounting, audio and both locales were included in the applicable checks.
- English and Persian cover 1,110 source strings. French remains a preview with 723 English fallbacks. The screenshots record the large-text Persian flow in a live Godot viewport.
- The exact Windows package started at 1280 × 800 and accepted native inputs to open the Garage, select Little Dragon and rotate the workshop preview. The images come from the executable's own framebuffer. [Windows captures](qa/visual-recovery/exported-windows)
- The exact Web package cleared the first shift, previewed Little Dragon, canceled a purchase with the balance intact, deducted 83 coins on confirmation, equipped the build and restored the persisted bytes after reload. The Web run also accepted touch at 844 × 390 and DPR 2. A second Chrome run exercised hardware rendering, changed a junction through real input, resumed an active dispatch after a tab switch, and opened the saved campaign at 1920 × 1080. [Web captures](qa/visual-recovery/exported-web)
- The exact Web candidate also opened the original 0.1.14 profile on the same origin. The Persian setting and version-1 save bytes were preserved, and Continue opened the restored shift.
- The landscape checks use Chromium touch emulation. Physical phone and Safari behavior and assistive technology on a user's device remain outside the measured environment.

## Changed assets and source

| Area | Files |
| --- | --- |
| Workshop and train presentation | `art_source/construct_garage_workshop.py`, `art/railway_3d/garage_workshop.glb`, `shell/yard3d/garage_preview.gd` |
| Currency artwork and catalog controls | `art/ui/rail_coin.svg`, `art/ui/rotate_left.svg`, `art/ui/rotate_right.svg`, `shell/rail_coins.gd`, `shell/cosmetic_emblem.gd` |
| Shared composition, menu and gameplay | `shell/dispatch_desk.gd`, `shell/railway_postcard.gd`, `shell/campaign_journey.gd`, `shell/chapter_scene.gd`, `shell/shift_screen.gd`, `shell/yard3d/dispatch_diorama.gd` |
| Audio, existing save flow and text | `audio/yard_audio.gd`, `progress/dispatch_save.gd`, `localization/en.tsv`, `localization/fa.tsv`, `localization/fr.tsv` |
| QA and candidate version | `qa/capture_visual_recovery.gd`, `qa/check_workshop_ui.gd`, `qa/check_diorama_cosmetics.gd`, `qa/check_ui.gd`, `qa/check_web.mjs`, `project.godot`, `export_presets.cfg` |
| Provenance and handoff | `ASSET_LICENSE_MANIFEST.csv`, `LICENSES.md`, `README.md`, `VISUAL_STYLE_GUIDE.md`, this report and the runtime gallery |

## Candidate launch

- [Windows executable](release/visual-recovery/windows/SwitchyardExpress.exe)
- [Web archive](release/visual-recovery/SwitchyardExpress-Web.zip) · [Expanded Web package](release/visual-recovery/web). Serve the Web directory over HTTP or HTTPS. Use landscape orientation on mobile.

The source and candidates use Godot 4.7 Compatibility. Windows metadata and project version are 0.2.2. The Windows executable is 141,109,248 bytes. The Web archive is 40,736,519 bytes and contains nine files, all verified byte for byte against the tested directory. The prior package and authored assets remain available for comparison and recovery. [SHA-256 inventory](qa/visual-recovery/candidate-sha256.txt)

## Workspace cleanup

Cleared temporary profiles, uncompressed movie frames, comparison renders, working exports, failed browser captures and the generated Python cache. The cleanup removed 678 temporary files, about 387 MB. Final evidence, the two current packages, editable assets, previous released packages and version-1 test fixtures are retained.
