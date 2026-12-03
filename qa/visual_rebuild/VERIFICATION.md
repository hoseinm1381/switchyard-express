# Switchyard Express visual rebuild verification

Candidates use the existing version 0.2.2 and the standard Godot 4.7 stable Compatibility renderer. The project remains at its original location. The four supplied images were inspected as concept references. The comparison images come from running Godot with the dispatch interface and 3D viewport.

- [Current release and launch instructions](../../README.md#play)
- [Schedule, solutions and parts mapping](LAYOUT_AND_PARTS.md)
- [Asset and license manifest](../../ASSET_LICENSE_MANIFEST.csv)

## Runtime comparison

The board uses the default fit and a game time of 00:06. The garage uses a fresh test profile and the first catalog engine preview. The layout set measures whole-game frames. It is separate from mobile hardware testing.

| Size | Duck Parade before | Duck Parade after | Garage before | Garage after |
| --- | --- | --- | --- | --- |
| 1280 × 800 | [Before](before/1280x800-duck-parade.webp) | [After](after/1280x800-duck-parade.webp) | [Before](before/1280x800-garage.webp) | [After](after/1280x800-garage.webp) |
| 1920 × 1080 | [Before](before/1920x1080-duck-parade.webp) | [After](after/1920x1080-duck-parade.webp) | [Before](before/1920x1080-garage.webp) | [After](after/1920x1080-garage.webp) |
| 844 × 390 | [Before](before/844x390-duck-parade.webp) | [After](after/844x390-duck-parade.webp) | [Before](before/844x390-garage.webp) | [After](after/844x390-garage.webp) |

The reviewed direction retains the miniature wood base, flowering pond, station silhouettes, brass train fittings and compact dispatch desk. The board uses separate routes and conventional turnouts. It presents one locomotive and one wagon per currently supported consist. Regional yards share the rendered board finish, track materials, controls and stock family alongside their existing terrain, stations, props and story events.

## Acceptance

| Gate | Status | Evidence |
| --- | --- | --- |
| Duck Parade route, clearance, held signals, deadlines and destination selection | PASS | Both complete 10-service runs exercised the 3D control targets with mouse and simulated touch inputs. Direct cleared in 97.60 s and staging in 102.23 s. Both earned 3 stars and mastery. Native Compatibility rendering produced the comparison set. A deliberate early release ended the shift at the crossing at 8.97 s. [Live waddle](../mission_ui/duck-crossing.webp). |
| Board availability and minimum landscape layout | PASS | 54 actual 3D yards built, with projected stations and point/signal pick targets checked at four sizes each. |
| Campaign and seeded endless regression | PASS | 48 campaign clears and 48 mastery results. 18 seeded endless runs across five maps and the festival variant. The board-attached parity suite covered 66 scenarios, with Duck Parade verified against its new topology and the other scenarios compared to protected traces. |
| Story, regional events and festival progression | PASS | Opening shifts, Fogbrook, Frostpeak, Brassbell, Stormwatch, Heartline, chapter replays, and final festival were exercised by their native project regression suites. |
| 64 catalog items, legacy saves and fitted parts | PASS | Existing save fixture and backup recovery. Purchase cancel, single debit, equipment persistence and module persistence. All six visible socket pairs were checked on the shared stock across the catalog. Compatibility checks covered 65 GLBs and 34 stock rigs. |
| Interface, currency, controls and localization | PASS | Coin chips and existing UI suite, 12 accelerated representative control walkthroughs, garage rotation/reset, mouse and simulated touch, compact Persian large text, and 1,143 source strings. Persian has full coverage. The existing French preview has fallback strings. |
| Illustrated controls and outcome cinematics | PASS | Native tests exercised all three victory ratings and all six incident cues, including an actual collision in Duck Parade. Automatic and manual report transitions, unchanged failure rewards, music ducking, Effects mute, and reduced motion were checked. [Menu](../mission_ui/storybook-menu.webp), [dispatch](../mission_ui/storybook-dispatch.webp), [mastery](../mission_ui/win_3.webp), [duck incident](../mission_ui/duck_collision.webp). |
| User-controlled render resolution | PASS | Settings offers 100%, 85%, 75%, and 50%. The default and older saves use 100%. A 2560 × 1600 window used a 1876 × 1056 board target and switched to 1407 × 792 at 75%. The camera and picking stayed aligned. The garage restored from 1110 × 842 to 1480 × 1122 at 100%. |
| Audio routing and optional service behavior | PASS | Existing audio bus, voice ducking, UI feedback, mock advertising lifecycle and save/service regression checks passed. |
| Windows distribution | PASS | The exact Windows executable booted silently with the Compatibility renderer. The standard Godot runner then mounted its embedded package from an isolated directory and completed both Duck Parade solutions through the exported board's input handlers. Native graphical captures and interactive route tests also used the live project. |
| Web distribution | PASS | Chrome played The First Whistle on the exact export, restored its IndexedDB save and accepted touch and input after tab backgrounding. 844 × 390 CSS pixels at DPR 2 rendered to 1688 × 780 backing pixels. The 1920 × 1080 campaign render and portrait notice were also checked. A fresh Chrome 158 software-WebGL session on localhost reached the first playable shift and audio-context gesture check in 6.80 s with 73.1 MB received. [Desktop shift report](web/diorama-web-shift-report.webp) and [compact touch dispatch](web/diorama-web-touch.webp). |
| Desktop performance sample | PASS | i5-13450HX and NVIDIA RTX 5050 Laptop GPU, native 1280 × 800, tier-4 endless seed 905. Over 30 seconds, the live yard averaged 143.7 FPS, p95 frame interval was 7.18 ms, maximum was 70.40 ms, and Godot-tracked memory peaked at 69.2 MiB. Five deliveries with three peak trains. This measures a single laptop and is not an OS working-set measurement. |
| Physical mobile and browser/device matrix | UNTESTED | Verify the practical 30 FPS floor at 100%, heat and memory pressure, touch feel, and physical Safari/Android browser behavior on supported hardware. Desktop Chrome touch emulation passed. |
| Owner play and accessibility/listening acceptance | UNTESTED | An unaided first session, visual taste, assistive-technology behavior and listening on physical speakers or headphones require an owner/tester. Follow-up game tests ran with audio output muted. |
| Live optional portal service | UNTESTED | Live ad delivery is dependent on the host service. Local mock handling and offline fallback were checked. |
| Publishing | NOT APPLICABLE | The deliverables are private review candidates. |

## Owner inspection route

Open the Windows candidate or serve the unpacked Web directory over HTTP. In **Campaign → Whistlewood**, clear the first two shifts if needed and open **The Great Duck Parade**. Try the direct wait and staging routes from the same starting point. Open **Train Garage → Starter engine parts** and change the roof and headlamp. Open **Settings → Resolution Scale** to compare 100% and 75%. The HUD stays sharp and the camera still fits the network when the scale changes.
