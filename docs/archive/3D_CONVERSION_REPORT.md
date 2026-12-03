# Switchyard Express 3D conversion

**Release candidate review · 28 November 2026**

The Godot source and candidate packages start in the 3D presentation. The original 2D renderer is available with `-- --legacy-2d`. The existing 0.1.14 review packages are in `release/windows` and `release/web`. The 3D candidates are in `release/diorama-rc`. [Original source and export hashes](qa/baseline_2d/README.md).

## Implemented and exercised

- The orthographic diorama reads the original dispatch graph. It renders blocks at the original logical anchors, leaves geometric conflict intersections at grade, and bends eligible blocks gently without altering dispatch distance or time. Trains follow visual arc length at the model's authoritative fraction. Wagons sample the actual sequence of traveled blocks.
- The 3D gameplay viewport includes projected station names, route arrows, switch alignments, signal state, train identities, and hazard notices. Point and signal hits use stable command IDs. Switches, the turntable, bridge leaves, wheels, side rods, and chimney puffs update from model state.
- The art kit includes 30 Blender GLBs, four wagon bodies, six depots and service-specific attachments. Whistlewood has cottages, blossom trees, gardens and ducks. Fogbrook has creek landings, overgrown halts and light mist. Frostpeak has snow-capped pines and rocky ridges. Brassbell has market stalls, a clock tower, workshops and boiler sheds. Stormwatch has aid pallets, drainage pumps and active floodwater. Heartline has ivy-covered arches and festival lanterns. [Rebuild and asset conventions](art_source/RAILWAY_KIT.md).
- The campaign opens on an illustrated valley with six chapter selectors, mission access, stars and reward names. ImageGen produced the panorama. [Prompt and provenance](art_source/campaign_valley.prompt.md).
- The shop and garage use an orbitable 3D display. Livery, signal, station, whistle and conductor models are shared with gameplay. A station conductor wears the equipped hat in the running yard.
- The story, 212 English recordings, nine online-sourced Abstraction cues, economy, existing ad adapter, and v1 save data use the original content and code. The 12-clip transcript sample ran with the locally installed voice workstation. [Music license](https://tallbeard.itch.io/music-loop-bundle).
- Existing model events drive the duck crossing, temporary floodwater, lit depot windows and finale confetti. Heartline's tender and Midnight Train light the stops they actually visit. Reduced motion hides confetti while keeping the mission state legible.
- Departure tickets separate the service, destination, running state and deadline into two rows. Inspecting a multi-stop ticket keeps both its full route and the radio controls available in compact Persian at 130% text. The results screen separates deliveries, punctuality, points and Rail Coins.

## Evidence

| Check | Observed result |
| --- | --- |
| Dispatcher baseline | 48 campaign clears at three stars and 18 endless stress runs |
| Recorded commands with 3D view attached | 66 scenarios matched per-tick state digests, segment and station arrival events, scores and rewards |
| The Great Turntable through gameplay controls | 52 projected mouse inputs, 27 matching stops, 7,600 ticks, three stars and the same saved reward |
| Yard geometry and picking | 54 yard configurations at four board sizes. Canonical blocks and crossings, destinations, switch and signal framing, and projected mouse and touch hit centers passed. Native checks also verified the batched prop transforms clear the rendered rails |
| Regression suites | Services, UI, finale and all six regional suites passed with the 3D view selected. The legacy UI suite also passed |
| Cosmetics and native saves | All 64 items passed catalog purchase or award, equip, preview construction, in-game material, unequip and reload checks. The pre-conversion v1 fixture also recovered from a corrupt primary |
| Localization | 1,015 source messages. Persian has 1,015 translations. French has 367 translations and 648 English fallbacks |
| Native render and input | Reviewed all 54 active yard views at 1280 × 800, plus representative 844 × 390 captures. The requested 1920 × 1080 window returned a 1920 × 1055 drawable area in the current desktop configuration |
| Exact package smoke | The Windows executable launched cleanly. Chrome, Edge and Firefox cleared the first Web shift. Chrome and Edge restored the save after reload and passed landscape touch, portrait messaging and 1920 × 1080 browser layout |
| Same-origin Web upgrade | Both the 0.1.14 export and the exact candidate restored the same genuine v1 fixture from IndexedDB on a single origin. The Persian menu and completed-campaign profile survived the upgrade |
| Package and model preservation | 508 original hashes matched for model code, story data, progression and ad code, audio and published review-path files |

See [rendered previews](qa/3d_review/README.md), the [asset license manifest](ASSET_LICENSE_MANIFEST.csv), [dispatch parity](3D_PARITY_REPORT.md) and [package QA](3D_RELEASE_QA.md).

## Native performance

The comparison uses the same Compatibility/OpenGL renderer, NVIDIA RTX 5050 Laptop GPU, 1280 × 800 window, 60 FPS cap, 180-second tier-4 Heartline workload and seed 905. Both runs delivered 23 trains with four active at peak.

| Render run | Average FPS | p95 | p99 | Peak reported draw calls | Tracked memory |
| --- | ---: | ---: | ---: | ---: | --- |
| Original 2D | 60.0 | 22.29 ms | 25.59 ms | 467 | 44.5–45.2 MiB |
| Earlier 3D checkpoint | 60.0 | 17.51 ms | 18.47 ms | 466 | 49.6–64.2 MiB |
| Expanded 3D stock kit before palette batching | 38.9 | 18.20 ms | 471.94 ms | 506 | 49.9–65.3 MiB |
| Expanded 3D stock kit after palette batching | 40.5 | 17.98 ms | 472.30 ms | 304 | 49.7–65.0 MiB |
| Regional scenery and ticket update | 60.0 | 17.63 ms | 18.88 ms | 310 | 50.4–65.8 MiB |
| Candidate, isolated five-minute run | 59.8 | 18.99 ms | 20.51 ms | 310 | 50.5–66.1 MiB |

The expanded-kit runs produced long frame stalls. The batched run reduced peak visible yard draws from 398 to 196 and still took 234.6 wall-clock seconds during the 180-second game timer. Raw instrument output is in `qa/3d_review/performance-current.txt` and `qa/3d_review/performance-batched.txt`.

Two back-to-back 45-second checks used the same workload and skipped the extra viewport counters. The batched 3D board measured 35.6 FPS, 18.69 ms p95 and 474.13 ms p99. The original 2D board measured 35.0 FPS, 21.74 ms p95 and 473.00 ms p99. Both reproduced the long stalls on this host. A fresh regional run completed 10,799 rendered frames in 180.0 seconds, with a 32.99 ms worst frame. Godot sampled 198 peak visible yard draws and 32,544 yard primitives. [Native timing log](qa/3d_review/performance-regional.txt).

The ten-minute Heartline endurance workload completed 83 deliveries. Godot-tracked memory settled around 66 MiB and peaked at 66.3 MiB. The background run overlapped browser QA. Frame callbacks covered the first 470.8 seconds and included a 4.11-second gap, so the frame statistics describe only the observed portion of that run. [Endurance log](qa/3d_review/performance-endurance.txt).

The final isolated run used a 60 FPS cap with V-Sync disabled. It completed 39 deliveries and recorded 17,987 frames over 300.8 wall-clock seconds, with frame callbacks continuing to the end. The worst interval was 760.24 ms. Peak yard draws were 198, above the brief's initial 60–100 target. Browser and lower-power hardware frame-rate targets remain unverified. [Isolated timing log](qa/3d_review/performance-isolated.txt).

## Run locally

Open `project.godot` in Godot 4.7 and run the main scene. For a separate review profile, append `-- --isolated-profile` to a CLI launch. Add `--legacy-2d` after the separator to compare the original board.

Build Windows and Web previews with `qa/build.ps1` and matching Godot 4.7 templates. For example, in PowerShell from this project root:

```powershell
.\qa\build.ps1 -Godot 'C:\path\to\Godot_v4.7-stable_win64_console.exe' -TemplateDirectory 'C:\path\to\export-templates' -OutputDirectory '.scratch/diorama-test-export'
```

To play the existing Web candidate, run `py -3 -m http.server 8060 --bind 127.0.0.1 --directory release/diorama-rc/web` and open `http://127.0.0.1:8060/`. Set `SWITCHYARD_WEB_DIR` to the candidate's `web` directory and run `node qa/check_web.mjs --diorama --check-only` for the Chrome smoke test. Use `--gpu` if the browser's hardware renderer is stable on the test host.

## External acceptance

Physical Android and iOS input, mobile frame rate and Safari remain unverified. The native automatic replays and browser smoke tests exercise playable shifts. First-time player pacing needs an external playtest. Production portal ad delivery and publisher acceptance require the live portal. See [the candidate QA report](3D_RELEASE_QA.md) for tested versions and package checks.
