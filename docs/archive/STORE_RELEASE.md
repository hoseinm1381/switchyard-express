# Switchyard Express · The Last Whistle

## Store candidate 0.2.0

The title retains the original Whistlewood illustration. Begin Story and Continue use a perforated railway ticket that names the shift it opens. Menu destinations have distinct Lucide icons. The dispatch clock, departure tickets and shift report share the railway sign design. An outlined departure ticket follows the selected train, and the story board shows a delivery progress meter at desktop sizes. Compact layouts and 130% text move the mission briefing to its own button so the tickets stay visible. Whistlewood Central has an extended platform and a waiting crowd in the final arrival.

Menu and region music crossfade. Music and ambience dip under the English dialogue. The effects and ambience use sourced recordings, interface effects and jingles. See the included notices for the music, effects, icons and fonts. The current English voice bank and nine Abstraction tracks are included. [Asset notices](LICENSES.md).

| Deliverable | File |
| --- | --- |
| Windows x64 portable package | [Windows ZIP](release/store-candidate/SwitchyardExpress-0.2.0-windows-x64.zip) |
| Web HTML5 package | [Web ZIP](release/store-candidate/SwitchyardExpress-0.2.0-web.zip) |
| File integrity | [SHA-256 manifest](release/store-candidate/sha256.txt) |
| Landscape cover, 1920 × 1080 | [Landscape cover](release/store-candidate/media/cover-landscape.jpg) |
| Portrait cover, 1000 × 1500 | [Portrait cover](release/store-candidate/media/cover-portrait.jpg) |
| Application badge, 256 × 256 | [Badge PNG](art/railway_mark.png) |
| Native 1920 × 1080 screenshots | [Screenshot directory](release/store-candidate/media/screenshots) |

Suggested screenshot order shows the dispatch loop and regional variety with minimal spoilers. Use First Whistle, Silver Express, Twin Tunnels, Night Market Mayhem, First Rainfall and the train garage. Keep the last arrival for reviews that can show the ending. The landscape and portrait covers use the illustrated art. Screenshots show the running Godot build.

To run on Windows, extract the ZIP and open `SwitchyardExpress.exe`. To host on the Web, extract the ZIP so `index.html` and its companion files sit at the hosting root. Serve over HTTP or HTTPS with a WebGL 2 browser. Touch play uses landscape. Progress and settings are saved locally. The browser keeps a separate save per site origin.

## Listing copy

**Short description**

Set the points, hold the signals, and guide miniature trains through 48 hand-built shifts. Follow a mysterious whistle to the lost Heartline.

**Description**

The morning mail has to reach the Post Office. The passenger train behind it is bound for Bellflower. From a single junction in Whistlewood, you’ll work your way up to freight timetables, snowed-in tunnels, a market that closes its platforms mid-shift, and a railway that nobody remembers shutting down.

- Dispatch a 48-shift story through six miniature railway districts.
- Set points, hold signals, operate a turntable, and inspect each service’s route before it reaches the junction.
- Unlock five endless yards and the Heartline Reopening Festival. Chase punctuality, efficient routes and safety streaks.
- Earn Rail Coins through play and outfit your railway with 64 cosmetic items.
- Play with mouse, remappable keyboard shortcuts, or landscape touch in the Web version. Settings include subtitles, larger text, reduced motion, high-contrast track overlays and relaxed deadlines.

**Languages**

English text and voices. Persian text and subtitles. French is a partial text preview with English fallback.

**Tags**

Puzzle, strategy, management, trains, miniature, single-player, story-rich.

**Asset disclosure, where requested**

The game uses locally synthesized English character voices and includes AI-generated illustrations in the title, campaign and story presentation. The non-voice audio is sourced from licensed creators and public-domain recordings. Store submissions can refer to the included asset notices for credit and source details.

## Verification

- A fresh native profile opened the voiced First Whistle briefing, completed the dispatch with three stars, and showed Continue for Breakfast Express. The capture harness used the running Godot title, dispatch, report and save screens. Compact title buttons fit at 844 × 390, including Persian at 130%, French, expanded test text and English at 130%.
- All 66 dispatch traces matched the pre-conversion reference. The 3D sweep covered 54 yards at four sizes. UI, service, Heartline, finale and all 64 cosmetic checks passed. The service check loaded all 212 English voice clips and nine music cues.
- The audio check passed music overlap, 5 dB ducking under the real tutorial voice, pause recovery, separate voice mute and master mute. The 8.6-second mixer take measured −21.3 LUFS integrated and −5.7 dB true peak. The measurement covers the specific take with menu music, a voice line and replacement effects.
- The Windows x64 export ran for 120 frames and exited normally. Edge 149 and Chrome 158 cleared the first shift in the exact Web export, restored IndexedDB progress after reload, accepted emulated landscape touch, displayed the portrait notice and reopened the campaign at 1920 × 1080.
- On the same Web origin, Edge loaded the genuine 0.1.14 version-1 save in the old build. The 0.2.0 export retained its bytes, restored Persian at 130%, and opened the saved final shift from Continue. [Restored final dispatch](release/store-candidate/media/web/diorama-legacy-fixture-continued.webp).
- The two distribution ZIPs passed CRC and payload hash verification. Both packages include the author credits and license notices.

Run `qa/capture_store.gd` with the graphical Godot editor binary to regenerate the native screenshots. Run `qa/check_audio_mix.gd -- --record-audio-mix` to verify the mixer and record a local measurement take. `qa/build.ps1` with `-OutputDirectory release/store-candidate` builds the releases. `py -3 -B qa/package_store.py` creates the distribution ZIPs and records their hashes.

### Remaining release checks

The Windows package is portable and unsigned. This handoff covers the existing Windows x64 and HTML5 targets. Physical phone input and performance, Safari, an external first-time player session, and storefront submission are pending.
