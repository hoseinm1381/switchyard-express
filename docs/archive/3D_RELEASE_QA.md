# Switchyard Express 3D release candidate QA

28 November 2026 · Godot 4.7 stable · Compatibility renderer

## Candidate files

| Target | Artifact | Size |
| --- | --- | ---: |
| Windows x86-64 | [SwitchyardExpress.exe](release/diorama-rc/windows/SwitchyardExpress.exe) | 138,221,304 bytes |
| Single-thread Web | [Web package](release/diorama-rc/web) | 68,916,156 bytes |

The candidates use the existing 0.1.14 application metadata and a separate output directory. Keep the seven Web files together and serve them over HTTP. [SHA-256 manifest](qa/3d_review/candidate-sha256.txt) · [Build and launch instructions](3D_CONVERSION_REPORT.md#run-locally).

## Source regression and parity

- All 66 baseline traces matched with the 3D view attached. The traces cover 48 campaign mastery runs and 18 endless scenarios. Each replay compares accepted commands, per-tick simulation digests, travel segments, station calls, scores and rewards. [Protected reference files and fixtures](qa/baseline_2d/README.md).
- The Great Turntable reached three stars through 52 projected mouse inputs and reproduced all 27 station calls over 7,600 ticks. The geometry suite checked all 54 yards at four board sizes and verified native prop clearance, track joins, crossings and hit centers.
- Services, UI, finale, all six region suites and all 64 cosmetics passed. The native renderer also passed compact Persian at 130%, actual station restore lights and the final arrival. [Rendered evidence](qa/3d_review/README.md).
- The original version-1 save loaded with its progression, settings and cosmetics. Replacing the primary with corrupt data recovered it from its backup. Localization checks validated 1,015 Persian messages and 367 French messages. French retained the 648 designated English fallbacks.

## Package and device checks

| Platform | Verified |
| --- | --- |
| Windows x86-64 | Exact executable launched in an isolated profile and exited normally. The 120-frame log contained no runtime script errors. |
| Chrome 158.0.8127.37 | The exact Web package cleared the first shift with SwiftShader, restored IndexedDB progress after reload, passed landscape touch and portrait emulation, and opened the saved campaign at 1920 × 1080. The automation reads the game clock before switching routes so slower frames do not invalidate the dispatch. |
| Edge 149.0.4022.98 | Exact Web bytes loaded. Desktop keyboard and mouse cleared the first shift and restored IndexedDB progress after reload. 844 × 390 emulated touch opened a shift. The portrait notice displayed at 390 × 844, and the saved campaign opened again at 1920 × 1080. |
| Firefox 149.0.2 | Headless WebDriver BiDi loaded the exact Web bytes, accepted keyboard and mouse input, cleared the first shift and wrote the IndexedDB save. |
| Same-origin upgrade in Edge | The original 0.1.14 export opened the archive's v1 fixture, which contains completed campaign progress and Persian at 130% text. Serving the candidate on the same URL restored the same home screen and progression from IndexedDB. |

Physical Android and iOS browser input, mobile rendering speed and Safari remain unverified. Chrome and Edge landscape tests emulate touch on the Windows host. The existing rewarded-ad adapter passed the service checks. Production ad delivery and publisher acceptance require the portal environment. First-time player pacing has reference and scripted coverage, with no external playtest.

The isolated native Heartline session averaged 59.8 FPS over 300.8 seconds on the RTX 5050 Laptop GPU. The p99 frame interval was 20.51 ms and the worst gap was 760.24 ms. The ten-minute workload completed 83 deliveries with Godot-tracked memory peaking at 66.3 MiB. [Performance results and coverage limits](3D_CONVERSION_REPORT.md#native-performance).

## Workspace cleanup

The release folder contains one 3D candidate per target alongside the preserved 0.1.14 packages. The review retains seven yard contact sheets, selected full-size before and after renders, story frames and performance logs. The intermediate export and 82 temporary captures and logs were removed. The original recovery ZIP, editable Blender and Aseprite sources, runtime art, license records and v1 save fixture remain in the project. The 508 protected source and release paths still match their recorded digests.
