# Switchyard Express 0.2.1 overhaul review

28 November 2026 · Godot 4.7 stable · GL Compatibility · Private review

| Candidate | Identity |
| --- | --- |
| Windows x86-64 | [SwitchyardExpress.exe](release/overhaul-candidate/windows/SwitchyardExpress.exe) · 141,002,376 bytes · SHA-256 `eecbf5beb082487ec6868f45de759e2fe882dd177c0a0f869600ade3a18184c0` |
| Web | [index.html](release/overhaul-candidate/web/index.html) and eight adjacent export files · 71,810,459 raw bytes · PCK SHA-256 `c4b912f0a707f1dee36ce7363438ea2a0182d970cf3205b9c3b7404341bc9bc3` |

[Full SHA-256 manifest](qa/3d_review/overhaul/candidate-sha256.txt) · [Mission matrix](MISSION_REDESIGN_MATRIX.csv) · [Design charter](OVERHAUL_BRIEF.md) · [Asset provenance](ASSET_LICENSE_MANIFEST.csv)

## What changed

- The departure board shows an upcoming closure or reopening, reports actual hold and queue states, and tracks the first blocked section of the inspected train. A stop mark on the selected route identifies the relevant section. Physical signal arms move as their operating state changes.
- The first three shifts show short operating tasks at the desk. The opening cue remains skippable. A wrong platform shows actual and expected stops and marks the failed train on the track diagram. Retry starts the timetable in planning. Reports include time held and emergency stops.
- The Opening Bridge moves service 03 from 14 to 4 seconds. Both orders earned mastery. Mail-first delivered mail and freight at 13.2 and 20.4 seconds with 9.2 seconds of aggregate holds. Freight-first delivered them at 23.4 and 17.2 seconds with 16.3 seconds of holds. The first-clear payment and previously earned stars survive replay. The old time is retained under timetable revision 1 when revision 2 is first cleared.
- Each of the 48 established mission IDs names an important service and call. The call places parcels, tools, supplies, visitors, produce, lanterns or festival pennants at the appropriate depot and adds a local receipt to the report. The existing character story, voice bank and Heartline ending remain in the campaign.
- All 11 service types have distinguishable locomotive models. All 16 named garage locomotive builds have distinct body geometry visible in the garage and on mail services when equipped. The equipped livery appears on all engines. The locomotives share the measured rail and coupling interfaces. [Garage models rendered in Godot](qa/3d_review/overhaul/garage-builds.webp).
- Each endless variant has an operating briefing and a recovery countdown. The five maps and festival retain their traffic limits, seeds, distinct events and bounded rewards. Ambience and interface volume have independent controls. Old profiles inherit their earlier Effects level for both. Music, voices and the existing optional ad adapter continue through the original lifecycle.
- Signal Watch fades in below the regional music as a bridge, flood, snow or power closure approaches. Musical result cues and priority sound effects retain their established roles. The Basic Launch Web export enables the gameplay lifecycle and suppresses production ad offers. Local SDK preview can still exercise rewarded ads.

## Acceptance record

All rows refer to Switchyard Express 0.2.1 in the package manifest above. Source runs use the same game scripts and assets as the candidate. They are labeled to distinguish them from exact-package tests.

| Platform and input | Scenario and expected outcome | Result | Evidence |
| --- | --- | --- | --- |
| Windows source, projected mouse and buttons | Fresh opening, deliberate wrong stop, immediate retry, route, hold, release and reload | PASS | `qa/check_overhaul_opening.gd` continuously cleared 01–03 after the deliberate error in 130.1 seconds wall time. The first successful run used 1× speed and delivered in 13.1 seconds after launch. Shifts 02 and 03 used the in-game 2× control. |
| Godot source, model and signal handler | Two complete bridge plans with different benefits and preserved legacy rewards | PASS | `qa/check_fogbrook.gd`. Both three-star clears, earlier arrival for the chosen service, distinct timing records after reload. |
| Godot source, automated clock | All 48 authored shifts with schedules, dwell, occupancy, deadlines, required calls and optional targets | PASS | `qa/check_campaign.gd`. 48 clears and 48 mastery results. The reference route has 180.5 simulated minutes. |
| Godot source, mouse and keyboard handlers with a stepped clock | Two representative missions per chapter, including every finale | PASS | `qa/check_overhaul_controls.gd`. 12 mastery clears. This covers real handlers with an accelerated reference clock. |
| Godot source, automated saves and rendering integration | New progression, chapter and ending scenes, replay, station props and old-profile recovery | PASS | `qa/check_dispatch_parity.gd`, `qa/check_finale.gd`, `qa/check_fogbrook.gd` and `qa/check_services.gd`. The 66 original scenario traces remain verified. Revision 2 has separate timed checks. |
| Godot source, projected controls and yard geometry | All 54 yards expose their controls at four sizes and agree with the railway graph | PASS | `qa/check_diorama_yards.gd` and `qa/check_diorama_pilot.gd`. The turntable trace took 52 projected actions and preserved 27 station calls. |
| Godot source, automated simulation | All six endless configurations produce workable seeded runs and bounded awards | PASS | `qa/check_campaign.gd`, `qa/check_dispatch_parity.gd` and `qa/check_finale.gd`. Includes ten- and thirty-minute traces. |
| Windows source, garage and save integration | All 64 cosmetics preview and equip on their intended surfaces and survive reload | PASS | `qa/check_diorama_cosmetics.gd`. Checked all 16 named models in the garage and on the same live service surface. The old fixture preserves awards and inventory. |
| Godot source, automation and compact layout | Keyboard remapping, Persian RTL and subtitle separation, expanded text, audio options and ad fallback | PASS | `qa/check_ui.gd`, `qa/check_services.gd`, `qa/check_audio_mix.gd` and `qa/check_localization.py`. 1,091 English/Persian messages, 212 existing English dialogue clips and 723 English fallbacks in the labeled French preview. |
| Exact Windows x86-64 package, isolated profile | Native launch and clean runtime output | PASS | NVIDIA RTX 5050 Laptop GPU, Compatibility OpenGL 3.3. Boot and 120 frames with a staged v1 save took 5.22 seconds wall time. Windows resource metadata reports 0.2.1.0. |
| Windows source, RTX 5050 Laptop GPU, 1280 × 800 | Tier-4 endless workload at approximately 60 FPS and input visible within 100 ms | PASS | The final 60-second live Heartline sample averaged 144.0 FPS, with p50 6.94 ms, p95 7.09 ms, p99 7.26 ms and a 35.71 ms maximum gap. Nine deliveries. Tracked memory grew from 52.2 to 67.5 MiB. Brassbell measured 37 accepted projected commands from the input handler to the next rendered frame, p95 7.4 ms and maximum 7.9 ms. |
| Exact Web package, Chrome 158.0.8127.37 on Windows, keyboard and emulated touch | Load a byte-identical clean extraction at a nested path, activate audio after input, clear a shift and preserve progress | PASS | `qa/check_web.mjs` over loopback HTTP, with gzip. The exact package cleared the first shift and restored IndexedDB after reload. The test verified the first playable control at 42.0 seconds, including scripted input and screenshot checks. Transfer before that verification totaled 40,722,818 bytes. |
| Exact Web package, Chrome 158.0.8127.37 on Windows, keyboard and emulated touch | Live resize to 844 × 390 at DPR 2, touch input, browser tab background and resume, portrait notice and 1920 × 1080 | PASS | Nested-path layout and lifecycle run. The running dispatch clock resumed on return from an actual browser tab switch. A separate diagnostic using the experimental forced-freeze command did not resume frame callbacks. [Landscape capture](qa/3d_review/overhaul/web-landscape.webp). |
| Exact Web package, Chrome 158.0.8127.37 on Windows, local CrazyGames SDK | Local provider initializes and the game renders through resize and portrait notice | PASS | `qa/check_web.mjs --portal-preview --capture --nested --gzip --gpu --check-only`. The SDK reported local preview mode. |
| Physical Android and iOS browsers | Sustained 30 FPS, input, safe areas, resume and orientation | UNTESTED | Requires hands-on testing or a device lab. |
| First-time people | Understand the opening without coaching, transfer the skills and measure active campaign time | UNTESTED | Agent walkthrough timing is recorded above. Recruit first-time players for comprehension and a complete timed run for substantive duration. |
| Human access and audio reviewers | Accessible use and intelligible, pleasant exported mix on desktop and mobile | UNTESTED | Mixer automation and compact RTL exercised the mechanisms. A short native cue exercise measured −21.4 LUFS integrated and −5.6 dBTP, with 8.6 seconds of captured audio. Audition the exported builds and run a hands-on assistive-technology pass. |
| CrazyGames account and physical Safari | Portal iframe, production lifecycle and any enabled ads, storage, physical mobile stability | UNTESTED | Requires authorized portal access and supported iOS and Android devices. |

The largest adjacent reference-time increases are 28→29 by 168.7 seconds, 04→05 by 71.4 seconds, and 01→02 by 66.3 seconds. Shift 29 introduces the long city duty and outage with a separate clock mastery target. Shift 46 adds a late combination of repairs, bridge lifts and flood windows. Mission 26 independently passed both freight-first and express-first full clears.

Retry starts the shift at zero with fresh trains, points, hazards and objectives. The save keeps all settled progress, coins, equipped items and reward receipts. The longest protected reference is 414.9 simulated seconds in Mission 29. Its three timetable transitions and the chapter finales were reviewed as potential checkpoint boundaries. The reference routes and current agent walkthrough supply no observations of repeated long blocks. Assess those retry costs on first-time attempts at the long shifts.

The protected pre-overhaul traces record 167.2 minutes with at least one train on track and 13.2 minutes without one. That is a simulation occupancy measure. The current total of 180.5 simulated minutes includes scheduled gaps. Active operation, useful planning, story and retries need distinct measurements in a complete human campaign run before the substantive three-hour gate can close.

[Opening](qa/3d_review/overhaul/opening.webp) · [Duck crossing](qa/3d_review/overhaul/duck-crossing.webp) · [Bridge strategy](qa/3d_review/overhaul/bridge-freight-first.webp) · [Twin Tunnels](qa/3d_review/overhaul/tunnel.webp) · [Turntable](qa/3d_review/overhaul/turntable.webp) · [Late storm](qa/3d_review/overhaul/late-storm.webp) · [Garage](qa/3d_review/overhaul/garage.webp)

## Launch and ten-minute owner review

Open [SwitchyardExpress.exe](release/overhaul-candidate/windows/SwitchyardExpress.exe) on Windows. For Web, keep all nine files together. From the project directory, run `python -m http.server 8064 --bind 127.0.0.1 --directory release/overhaul-candidate/web`, then open `http://127.0.0.1:8064/` in a desktop browser. The Web build stores progress on its origin. Keep the same host, port and route for a continuity check.

1. **Minutes 0–2.** Choose Begin Story. Select ticket 01, check its route and dispatch it. After the post arrives, throw the points to Bellflower. Try the wrong platform first to see the marked failure and focused Retry button.
2. **Minutes 2–5.** Open Breakfast Express and The Great Duck Parade. Read the bakery deadline. Leave the flat-bar signal on hold until the ducks cross, then release it. Watch the destination change on the qualifying delivery.
3. **Minutes 5–7.** On a profile with Fogbrook unlocked, replay the opening of The Opening Bridge. Hold mail at the west signal to prioritize freight. Restart and let mail through first to compare the order of the first arrivals.
4. **Minutes 7–9.** With later regions unlocked, inspect the turntable in Mission 27 and the competing hazard timers in Mission 46. Select a service, adjust its track and use Fit network. Use a saved profile with those missions already unlocked.
5. **Minutes 9–10.** Open the Cosmetic Shop and compare Strawberry Express, Little Dragon, Rainbow Rocket and Golden Whistle. Rotate the models. The preset colors and 3D bodies are visible in the preview before purchase.

For a late-mission review without changing your regular Windows save, launch a child process with a separate AppData directory and seed it with the included [completed review profile](qa/baseline_2d/dispatch-v1.save). Run this separately from the fresh opening.

```powershell
$review = Join-Path (Get-Location).Path ('.scratch/owner-' + [guid]::NewGuid())
$profile = New-Item -ItemType Directory -Path (Join-Path $review 'SwitchyardExpress') -Force
Copy-Item qa/baseline_2d/dispatch-v1.save (Join-Path $profile.FullName 'dispatch.save')
$launch = [Diagnostics.ProcessStartInfo]::new((Resolve-Path 'release/overhaul-candidate/windows/SwitchyardExpress.exe').Path)
$launch.UseShellExecute = $false
$launch.Environment['APPDATA'] = $review
[Diagnostics.Process]::Start($launch) | Out-Null
```

## Packaging and cleanup

Editable and runtime project sources total 37,516,866 bytes, excluding exports, QA evidence and generated caches. The [recovery bundle](qa/3d_review/pre-overhaul-0.2.0.bundle) contains the pre-edit source commit `d28fefa85932b14a7fcc741da29d471d8113c56a`. The supplied repository had no commits, so the recovery commit was made in an isolated Git directory. The in-place installation, source files, original save fixture and older release archives remain available.

The final review identified a misplaced turntable route marker, an incomplete endless failure report, missing tension music, browser lifecycle coverage and unintended mission-matrix imports. The candidate corrects those items and includes a revised timed replay, a runtime audio check and exact Web lifecycle evidence. The handoff CSV stays readable in the workspace and is excluded from both exports.

The final cleanup removed build-template staging, browser profiles, temporary extraction and save files, redundant native captures, meter input and the generated translation artifacts. The evidence folder uses about 0.93 MB. The project scratch folder contains only its ignore marker, and drive E had 4,372,389,888 bytes free at handoff. All ten current package hashes and all local report links were rechecked.

The intended portal tier is Basic Launch, with the SDK adapter retained and production monetization disabled. The compressed loopback measurement is below the documented 50 MB initial-transfer limit and above the 20 MB mobile-homepage threshold. The developer portal will measure the files it serves. Public upload, submission and approval did not occur. [CrazyGames technical requirements](https://docs.crazygames.com/requirements/technical/) · [Launch process](https://docs.crazygames.com/requirements/intro/).

Suggested short description for the portal. **Set the points, hold the signals and guide miniature trains through 48 railway shifts. Follow a mysterious whistle to the lost Heartline.**

Single-player strategy and puzzle. Mouse and remappable keyboard on desktop. Tap the signals, junctions and departure tickets in landscape on touch. English voices and text, Persian interface and subtitles, and a labeled French text preview. Use the existing cover art and the current opening, bridge, tunnel and garage captures. Asset disclosure and licenses are in the [previous store handoff](STORE_RELEASE.md) and the current [license notices](LICENSES.md).
