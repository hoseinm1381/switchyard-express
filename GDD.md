# Switchyard Express: The Last Whistle — Game Design Document

**Engine:** Godot 4.7 (`GL Compatibility`) · **Version:** `0.2.3` · **Platforms:** Windows x64, WebGL2 HTML5 (Desktop & Landscape Mobile) · **Languages:** English (`en`), Persian RTL (`fa`)

---

## 1. Core Fantasy & Loop
You are Pip, a young stationmaster operating a 3D miniature railway across six districts of Whistlewood Valley to uncover the mystery of the lost Heartline.

- **Core Verbs:** Set turnouts/turntables, hold or release signals, inspect service tickets & predicted routes, trigger emergency braking, and manage speed (`0.5× / 1× / 2× / Pause`).
- **Safety Interlocking & Congestion:** Normal signals enforce safe interlocking (preventing collisions except on explicitly faulted signals). However, unplanned interlocking conflicts and backed-up origins build **Yard Congestion**. Deliberate red-signal holds preserve downstream throat capacity without triggering congestion spillover; in Endless Mode, sustained gridlock (`congestion >= 1.0`) or missed late-tier express deadlines ends the shift fairly.

## 2. Campaign Structure (48 Shifts · 6 Districts · 12 Layout Families)
Six chapters of 8 shifts each (~3.0 hours simulated gameplay), built on **12 operational layout families** (`L01_BRANCH_FORK` through `L12_HEARTLINE_CONCOURSE` in `campaign/operations.gd`, cataloged in `MISSION_REDESIGN_MATRIX.csv`):
1. **Whistlewood (M01–M08):** Branch forks, duck crossing bypass, spring signals, festival windows.
2. **Fogbrook (M09–M16):** Low-visibility fog, flood detours, opening bridge priority, manual faulted crossing, multi-stop mail.
3. **Frostpeak (M17–M24):** Steep freight grades, bidirectional single-track tunnels & viaducts, snowplow clearances, icy switch locks, avalanche warnings.
4. **Brassbell (M25–M32):** 3-approach city throat, roundhouse turntable, night market windows, sustained timed shifts, archive deduction.
5. **Stormwatch (M33–M40):** Paired floodplain closures, medical rescue deadlines, blackout lantern operation, runaway catch siding, repair convoys.
6. **Heartline (M41–M48):** Multi-stop station restoration, coded post, daylight inspection, combined storm-before-dawn, Midnight Train, and the Heartline Finale.

## 3. Endless Mode & Reopening Festival
Five regional yards + Heartline Reopening Festival driven by a state-aware `EndlessDirector`:
- Accounts for pending arrivals, running tracks, reservations, hazards, and downstream congestion when selecting validated single- and multi-stop routes.
- Ramps across 4 traffic tiers with periodic recovery breathers, yard-specific events, stall-pressure demand (preventing indefinite freeze-out), and fair late-tier express deadlines.

## 4. Progression, Economy & Cosmetics
- **Rail Coins:** Earned via story star tiers (`50 / +20 / +30 / +15` mastery + `150` chapter finale bonuses), independent 5-delivery milestones on each Endless yard AND Festival (`7 × 23` coins each), and optional rewarded ads (20 coins/ad, confirmed once).
- **Cosmetics (`progress/catalog.gd`):** 64 items across 6 categories (Locomotives, Wagons, Signal Posts, Station Decor, Whistle Effects, Conductor Hats), including 7 chapter-finale unlocks and modular 6-socket locomotive parts.
- **Commendations (`progress/commendations.gd`):** 30 milestones tracked across story and endless streaks/deliveries.

## 5. Audio, Accessibility & Technical Standards
- **Audio:** 6 buses (`Master` with `AudioEffectHardLimiter` at `-1.0 dB`, `Music` with midrange voice-pocket EQ and per-track `-18 LUFS` normalization clamped `±6 dB`, `Voice`, `Effects`, `Ambience`, `UI`); priority-protected 10+4 SFX/UI pool; Web Audio first-gesture unlock and focus-out recovery.
- **Accessibility:** Independent volume sliders, subtitles, reduced motion (disables camera jolt/transitions), high-contrast overlay, text scaling (`0.85×–1.35×`), relaxed mode (`+28s` deadlines, `0.6×` congestion rate), rebindable keyboard shortcuts, and full Persian RTL support.

## Campaign hook audit

Each shift from 04 to 48 was reviewed for a distinct decision or scene that follows from the player's dispatch. The table records the feature that earned its place or the part that needed work. Player motivation and continuation still need a first-time playtest.

| Chapter | Shift features kept | Shifts revised |
| --- | --- | --- |
| Whistlewood | 06 Balloon windows and festival walkers. 07 A passenger train carries the sealed postbag and reveals the photograph. | 04 The first mail delivery wakes the stationmaster in the 3D yard. 05 Correct calls open three cargo hatches. 08 The night-watch delivery triggers the old signal's two flashes. |
| Fogbrook | 09 Dispatch by occupied-block markers in the mist. 10 Detour with fragile peaches. 12 Choose which service takes the bridge's first opening. 13 Clear the ivy spur before delivering its first letter. 14 Work the conflicting block until the interlock returns. 16 Follow Elio's letter through two ordered calls. | 11 The express launches a toy sailboat regatta at Silver Pier. 15 The two mail arrivals light the parcel lamps on the old timetable. |
| Frostpeak | 17 Balance the steep grade and the shelf. 18 Send trains in both directions through one tunnel. 19 Clear a drift with the snowplow. 20 Set points around temporary ice locks. 21 Deliver mail over two routes around the high-pass closure. 22 Route the late trains around an avalanche. 23 Hand trains across a shared viaduct from both banks. 24 Repair both approaches to the old signal tower. | |
| Brassbell | 26 Stage freight around the priority express. 27 Align a three-way turntable under clearance rules. 28 Dispatch through market windows alongside the walking crowds. 30 Handle a marked faulty signal by reading the crossing. 31 Combine a platform window, track work, and priority arrivals. 32 Stamp the archive ticket to reveal the missing stop. | 25 The Clock Square festival train sends the map-stealing pigeon into flight. 29 Bakery 06 opens the bun stall. Its optional Clock Lane detour adds the warm oven payoff. |
| Stormwatch | 33 Move relief off the floodplain. 35 Take water at the hydrant before the brigade reaches the workshop. 36 Read lantern indicators through the blackout. 37 Catch a runaway by timing the brake in the siding. 38 Send the two work crews ahead of relief trains. 40 Get Elio's survey case over the last safe crossing. | 34 The medicine call lights the clinic and opens its curtains. 39 The first school service rings a pickup bell and a welcome bell at its two calls. |
| Heartline | 41 Make two repairs in one inspection run. 42 Reconnect and light stations in order. 43 Route the coded packets through their stamps. 44 Run relief ahead of Wren's reunion train. 46 Repair drainage and time the bridge around the last storm. 47 Follow three commemorative stops on the Midnight Train. 48 Complete the voiced reunion and unlock the Reopening Festival. | 45 Three inspection calls stamp their platform boards. An optional repeater detour earns Slate's gold ribbon. |

Nine reports preview the next departure by name and describe the decision waiting there. The optional detours in 29 and 45 use the existing switches and award a local scene payoff. The campaign keeps its 48-shift progression and established mastery rules.
