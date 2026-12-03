# Switchyard Express · The Last Whistle

Switchyard Express is a single-player railway dispatch game. Set the points, hold a signal, and guide the valley’s trains to the correct platforms. The story follows six districts and the mystery of the lost Heartline.

![Switchyard Express cover](docs/cover-landscape.jpg)

## Play

- Windows x64. Download and run [SwitchyardExpress.exe](https://github.com/hoseinm1381/switchyard-express/releases/download/v0.2.3/SwitchyardExpress.exe). The executable contains the game data.
- Web. Get the [Web ZIP](https://github.com/hoseinm1381/switchyard-express/releases/download/v0.2.3/SwitchyardExpress-0.2.3-web.zip), extract it, serve the extracted folder over HTTP or HTTPS, and open its index page. Mobile play uses landscape orientation.
- Source. Import **project.godot** in the standard Godot 4.7 editor. Both the source and candidate packages use the 3D view by default. Pass `-- --legacy-2d` to a native launch to use the original board.

~~~powershell
Expand-Archive .\SwitchyardExpress-0.2.3-web.zip .scratch/web-preview -Force
py -3 -m http.server 8080 --bind 127.0.0.1 --directory .scratch/web-preview
~~~

Open http://127.0.0.1:8080 in a WebGL 2 browser. Dispatching and progression work offline once the standalone export is loaded. Web saves are local to the site origin. A new port or domain has its own save.

The current release is [0.2.3](https://github.com/hoseinm1381/switchyard-express/releases/tag/v0.2.3). See the [release audit and outstanding acceptance checks](docs/RELEASE_READINESS.md), [package hashes](https://github.com/hoseinm1381/switchyard-express/releases/download/v0.2.3/SHA256SUMS.txt), and [Duck Parade layout and locomotive parts mapping](qa/visual_rebuild/LAYOUT_AND_PARTS.md).

The browser regression test uses the original 0.1.14 save. [Original save fixture and hashes](qa/baseline_2d/README.md).

## Contribute

Fork this repository on GitHub, clone your fork, and open **project.godot** in the standard Godot 4.7 editor. Gameplay and UI scripts, campaign data, translations, runtime assets, editable art, and verification tools are in the repository. Open an issue for a bug or feature, or submit a pull request against `main` and describe how you tested it.

Run the relevant checks in [Build and verify](#build-and-verify) before opening a pull request. Keep locally generated exports in **release**. Playable downloads are published through [GitHub Releases](https://github.com/hoseinm1381/switchyard-express/releases). See the [asset and dependency notices](LICENSES.md) for individual terms.

## Controls

Click or tap a junction to change its exit. Tap the signal beside the track to hold or release a train. Select a train or departure ticket to inspect its predicted route and station sequence.

On desktop, scroll over the yard to zoom. Select **Fit network** to restore the full view.

| Action | Keyboard |
| --- | --- |
| Start, pause, or resume | Space |
| Pause or resume | Escape |
| Set slow, normal, or fast speed | 1, 2, or 3 |
| Change junctions in board-letter order | D, F, G, J, K, L |
| Toggle signal slots in board-letter order | Q, W, R, T |
| Emergency brake | E |
| Show a route hint | H |

The Settings screen offers independent music, character voice, effects, and master levels. It also offers subtitles, reduced motion, a high-contrast rail overlay, larger text, and relaxed express and rescue deadlines.

Open **Settings → Keyboard shortcuts** to change a dispatch key. Choose **Show keys on the board** to see each mapped point and signal next to its control. Bindings and the label preference are saved locally.

At a turntable, select the round bridge using the usual point controls. A turn takes six-tenths of a game second. An approaching service waits at the rim, and the bridge stays locked while the wagon passes. In Night Market Mayhem, use the closure notices to time arrivals at Lantern Market and Spice Arcade.

## Chapter scenes

The first clear of each chapter closes with a voiced scene. The shift result and rewards are saved before the scene starts. Use **Skip scene** or Escape to return to the report, then continue to the next shift. Completed clues stay in the **Journal** on the campaign map. The shift report also has a replay button. Reduced motion shows the completed illustration as soon as the scene opens.

The bakery, stationmaster, and Bellflower celebrations play on the finished board after the result saves. Select **Shift Report** to continue immediately. In **The Missing Postbag**, select the passenger engine or its ticket to inspect its cargo.

## Endless dispatch

The five yards open as you clear story shifts. Each yard has its own departure pace, cargo mix, and track conditions. Traffic rises across four levels, with occasional gaps to clear the yard. When snow closes Frostpeak’s crossing, dispatch the snowplow through the affected block to reopen it early.

Deliveries earn points for punctuality, efficient routes, and safety streaks. Express tickets can show a countdown for extra timetable points. An emergency stop breaks the current streak and preserves the shift’s longest streak. Select **Back** after delivering a train to settle the shift and record your bests.

Finish the last story shift to open the Heartline Reopening Festival. Festival and late-night services run through the decorated yard. It has separate personal bests and awards its own seven Rail Coin milestones.

## Build and verify

Use a standard Godot 4.7 editor binary, matching Windows and Web export templates, and Python 3 for the localization check. The build checks the language catalogs before writing the exports to the supplied output directory.

~~~powershell
.\qa\build.ps1 -Godot 'C:\path\to\Godot_v4.7-stable_win64_console.exe'
~~~

The build writes the Windows EXE, the verified Web ZIP, and their SHA-256 manifest to **release**. Use **-OutputDirectory** to select a different output directory.

Pass **-TemplateDirectory** when the matching template files live in a local tool cache instead of Godot’s usual export-template folder. The script stages those templates under **.scratch** for the build and clears the staged copies afterwards.

~~~powershell
& $godot --headless --path . --import
& $godot --headless --path . --script qa/check_campaign.gd -- --stress
& $godot --headless --path . --script qa/check_services.gd
& $godot --headless --path . --script qa/check_ui.gd -- --isolated-profile
& $godot --headless --path . --script qa/check_finale.gd -- --isolated-profile
& $godot --headless --path . --script qa/check_whistlewood.gd -- --isolated-profile
& $godot --headless --path . --script qa/check_fogbrook.gd -- --isolated-profile
& $godot --headless --path . --script qa/check_frostpeak.gd -- --isolated-profile
& $godot --headless --path . --script qa/check_brassbell.gd -- --isolated-profile
& $godot --headless --path . --script qa/check_stormwatch.gd -- --isolated-profile
& $godot --headless --path . --script qa/check_heartline.gd -- --isolated-profile
node qa/check_web.mjs
~~~

Run `node qa/check_web.mjs --diorama --muted --check-only` against the current Web ZIP. The check extracts it into a disposable folder using Python. Use `--upgrade --muted --check-only` to test the 0.1.14 save. Set `SWITCHYARD_WEB_DIR` to test another unpacked Web export or `SWITCHYARD_LEGACY_WEB_DIR` to also run an unpacked 0.1.14 export before switching builds on the same origin.

Run the rendered, three-minute late-tier endless benchmark on Windows with `& $godot --path . --script qa/profile_endless.gd --windowed --resolution 1280x800 --max-fps 60 --disable-vsync -- --isolated-profile`. It reports rendered frame intervals, live train traffic and Godot-tracked memory.

The Web check expects Node 24 and a desktop Chrome installation. Set **SWITCHYARD_CHROME** to use another compatible executable. It starts a loopback-only server, uses an isolated browser profile, and removes the profile after closing Chrome. It saves release screenshots under **release/media**.

Use **--gpu --keyboard-preview --check-only** to rebind a point, reload the Web export, and verify the new key on the board.

Use **--desktop-window** to exercise Chrome’s ordinary desktop renderer with an isolated profile. Use **--gpu** to exercise the headless browser’s default hardware selection. Use **--record** with **SWITCHYARD_FFMPEG** set to the FFmpeg executable to capture a silent gameplay preview. Use **--portal-preview --capture** to verify the optional CrazyGames SDK in local mode.

Use **--gpu --locale-preview** to pick Persian through the exported Settings screen, verify the choice after reloading, exercise a turnout by touch, and check the portrait notice.

To also open the last dispatch with Persian and large text, run **qa/check_ui.gd** with **-- --isolated-profile --persian-fixture**, then run **node qa/check_web.mjs --gpu --locale-preview --persian-campaign**. Remove **.scratch/persian-profile.save** afterwards.

For exported chapter scenes, finale, and festival checks, run **qa/check_finale.gd** with **-- --isolated-profile --browser-fixture** and then **node qa/check_web.mjs --gpu --finale-preview**. The browser harness restores the temporary completion file only into its disposable profile. Remove **.scratch/finale-profile.save** after the check.

For the Brassbell missions, run **qa/check_ui.gd** with **-- --isolated-profile --brassbell-fixture** and **qa/check_brassbell.gd** with **-- --isolated-profile --browser-fixture**. Then run **node qa/check_web.mjs --gpu --brassbell-preview --check-only**. Remove **.scratch/turntable-profile.save**, **.scratch/market-profile.save**, and **.scratch/archive-profile.save** after the check.

For the Fogbrook bridge, run **qa/check_fogbrook.gd** with **-- --isolated-profile --browser-fixture**, then **node qa/check_web.mjs --gpu --fogbrook-preview --check-only**. Remove **.scratch/bridge-profile.save** after the check.

For the Frostpeak tunnel, run **qa/check_frostpeak.gd** with **-- --isolated-profile --browser-fixture**, then **node qa/check_web.mjs --gpu --frostpeak-preview --check-only**. Remove **.scratch/frostpeak-profile.save** after the check.

For the brigade and workshop, run **qa/check_stormwatch.gd** with **-- --isolated-profile --browser-fixture**, then **node qa/check_web.mjs --gpu --stormwatch-preview --check-only**. Remove **.scratch/brigade-profile.save** after the check.

For the restoring-stations scene, run **qa/check_heartline.gd** with **-- --isolated-profile --browser-fixture**, then **node qa/check_web.mjs --gpu --heartline-preview --check-only**. Remove **.scratch/heartline-profile.save** after the check.

## Content and localization

- **campaign/operations.txt** holds each initial yard layout, route, objective, turnout, and condition. **campaign/timetables.txt** holds authored local service phases. Service fields describe departure time, rolling stock, approach, ordered stops, and optional deadline.
- **campaign/story.txt** holds four baseline English lines per mission. **campaign/story_beats.txt** holds the extra chapter openings, chapter endings, tutorial explanations and major reveals. A clip ID combines the mission number and line number. Store another voice language under **audio/voice/LOCALE** using equivalent filenames. English audio plays when a requested voice clip is unavailable.
- **localization/en.tsv** holds English interface, cosmetic, and achievement messages, keyed by stable IDs. Authored campaign, endless, and dialogue files hold their English defaults. The Persian catalog covers the complete inventory. French and the expanded-accent test locale are available in debug builds. The release language menu offers English and Persian. Both can use the original English voices.
- To add a text locale, run **py -X utf8 qa/check_localization.py --template** for the message inventory. Create **localization/CODE.tsv** with the message ID, one tab, and its translation on each line. Add **CODE** and its selectable label to **localization/languages.tsv**. Give a finished locale a third field of **complete** to require every message before export. A preview can omit rows for English fallback. Preserve fields such as **%s** and **{deliveries}**. The `.plural` row is the second plural form, with `.plural.2`, `.plural.3`, and later rows for additional forms in Godot’s locale order. Run **py -X utf8 qa/check_localization.py** to check coverage, keys, and format fields.
- Add an independent voice pack by placing the recordings in **audio/voice/CODE** using the same cue IDs as English. Once a pack is present, its language appears under **Voice language**. Unavailable clips still fall back to English. The expanded accent test exercises longer strings and Persian exercises right-to-left layout.
- **art_source** holds editable Aseprite and Blender assets and repeatable sound production scripts. **art** and **audio** hold the imported runtime assets.
- **art_source/rolling_stock.aseprite** is the layered fleet source. Its 22 animation tags group eleven engine and eleven wagon designs. **art_source/draw_rolling_stock.lua** rebuilds the source using Aseprite's batch scripting API. Export it in rows of four frames with trimming disabled to produce **art/rolling_stock.png**.
- **art_source/night_market.aseprite** has two stall designs and two four-pose walk cycles. Rebuild it with **art_source/draw_market.lua** and export an untrimmed sheet in one row of ten frames to produce **art/night_market.png**.
- **art_source/draw_whistlewood.lua** rebuilds the layered duck, stationmaster, and postbag sprites. Export **duck_parade.aseprite** in four columns and **whistlewood_moments.aseprite** in a single untrimmed row to refresh the corresponding PNGs in **art**.
- **art_source/draw_fogbrook.lua** rebuilds the Fogbrook captain, clock, and orchard crate. Export **fogbrook_moments.aseprite** in a single untrimmed row to produce **art/fogbrook_moments.png**.
- **art_source/draw_frostpeak.lua** rebuilds the tunnel portal, transmitter tower, and avalanche mast. Export **frostpeak_moments.aseprite** in a single untrimmed row to produce **art/frostpeak_moments.png**.
- **art_source/draw_brassbell.lua** rebuilds the city clock tower, shopfronts, warning placard, and archive folio. Export **brassbell_moments.aseprite** in a single untrimmed row to produce **art/brassbell_moments.png**. The game draws working hands on the clock face.
- **art_source/draw_stormwatch.lua** rebuilds the river gauge, clinic cart, hydrant, workshop, lantern, family poses, and survey case. Export **stormwatch_moments.aseprite** in a single untrimmed row to produce **art/stormwatch_moments.png**.
- **art_source/draw_heartline.lua** rebuilds the Heartline marker, two lantern states, postal pieces, Wren and Elio, and Slate’s notice. Export **heartline_moments.aseprite** in a single untrimmed row to produce **art/heartline_moments.png**.
- **art_source/chapter_clues.blend** contains the five chapter illustrations. Rebuild it and the game images with `blender -b --factory-startup --python art_source/construct_chapter_clues.py` from the project root. The Godot views add the translated clue notes and the brief signal effects.
- **art/reunion_platform.jpg** is the optimized ImageGen backdrop for the finale. The art prompt specified an original side-on valley station at dusk, amber windows, festival bunting, and quiet trackside ground for the animated trains. The scene uses the established English recordings and ending soundtrack.

To regenerate dialogue, run **art_source/render_qwen_dialogue.py** in your local Qwen3-TTS Python environment. The script generates with the local VoiceDesign and Base models. Run it a second time with **--install** after the full bank passes waveform checks. The six original reference WAVs and clip receipts live under **art_source/voice_cast**.

The optional **--accelerator** argument accepts a folder containing **faster_qwen3_tts**. This build used the Transformers 4.57-compatible vendored package from [ComfyUI-Qwen3-TTS-Fast, revision 20d150b](https://github.com/YildirimMC/ComfyUI-Qwen3-TTS-Fast/tree/20d150b4506ce36b93249a074efb92dad71fe1fe/vendor) for CUDA graph inference with the same workstation weights and actor references.

To reacquire the soundtrack, run **art_source/import_soundtrack.py --ffmpeg <path>**. The track sources and role assignments are in **audio/music/catalog.tsv**. The browser and Windows builds play the packaged Ogg files offline.

To reacquire the interface sounds, recorded railway effects, ambience, and Lucide glyphs, run **art_source/import_release_assets.py --ffmpeg <path>**. The importer verifies upstream digests before installing assets. The recorded audio has file-level credits in **licenses/railway-audio.txt**. Run Godot with **--script art_source/render_store_brand.gd** to regenerate the icon and covers.

## Build status

See the [0.2.3 release audit](docs/RELEASE_READINESS.md) for the current builds and acceptance results. Licensing and asset credits are in **LICENSES.md**. Public portal submission requires access to the publisher preview and approval.

Use the standalone Windows EXE or the Web ZIP in **release** for review. Keep the original [license notices](LICENSES.md) with Windows redistributions. The Web ZIP includes its notices and asset manifest. Serve the extracted Web export from one origin. Store covers and screenshots are in **release/media**.
