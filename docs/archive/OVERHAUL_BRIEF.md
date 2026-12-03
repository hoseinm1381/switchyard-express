# Switchyard Express overhaul

The player is a clever stationmaster bringing a miniature railway community to life. The railway should let the player see a competing movement, choose a sequence, work the lever, and recognize who benefited from the delivery.

## Baseline priorities

| Priority | Observed baseline | Change and success condition |
|---|---|---|
| Read the next decision | The departure rail lists all remaining trains and gives a generic running status to trains held by most rules. Opening Bridge marks its countdown on the layout. Neither gives a selected service a continuous explanation of where it will wait. | Show upcoming operating windows and live route constraints alongside the tickets. A player can name which span is closing and which service can run while it is up. |
| Make the choices pay off | The reference driver clears Opening Bridge at mastery with 12.1 seconds of aggregate hold time. The same UI gives little help comparing an intentionally staged service with letting the interlocking resolve the queue. | Verify two distinct full clears with a trace of the changed ordering and outcome. Keep the safety interlocks. |
| Teach without delaying the first action | The First Whistle opens with a radio sequence, while the safety instruction on the board is generic. The Duck Parade introduces an actual hold and release two shifts later. | Put a concise current task at the board before dispatch, keep optional radio, and give the new player an observable hold/release cue. Record time and comprehension separately. |
| Make arrival mean something | Existing events already light Heartline stations and restore the fire-damaged workshop. Other arrivals often share a generic progress update, even when the timetable calls name local places and jobs. | Keep the bespoke story events and give ordinary service completion a readable location and station response. |
| Explain recovery and results | The wrong-platform report gives both station names, but restarting constructs the introductory radio sequence again. A hold budget is mostly explained as a threshold rather than an operational result. | Make retry immediate, identify the failed service and location, and show the difference between clearing the timetable and earning mastery. |

## Direction and pilot

Retain the controlled 3D miniature railway and the established six regional identities. Use operational enamel, brass and paper-ticket details in the work areas. Amber marks a wait or upcoming operating window. Text and shapes carry the same meaning in high contrast. Preserve the existing track geometry and timetable clock. Use the current points, signal holds, shared blocks, timed closures, and turntable, with no added shared gameplay mechanic in the pilot.

The locked palette uses ink and deep green for the desk, brass for interactive outlines, cream for paper and labels, and warm windows against the six regional palettes. Distinguish each named locomotive by the roofline, boiler casing, cab or working fittings before choosing color. Use the shared wheel and coupler coordinates. Keep route and state icons geometric and attach them to the relevant rail or control. Use Fraunces for titles and Nunito for dispatch text, with the installed Arabic font for Persian. Keep animation short and place useful information in static marks as well. [Garage reference renders](qa/3d_review/overhaul/garage-builds.webp).

Exercise missions 01–03 through the normal shift controls, mission 12 through two operating plans, and mission 27 through the turntable interlock. Check the tunnel in 18 and the combined hazards in 46. Use one independent review before locking the direction.

The independent pilot review retained the miniature railway and safety interlocks. Its bridge timing, blank forecast and duplicated route-copy findings were corrected before rollout. The new bridge timing advances the chosen service in both directions of the comparison. The opening ran through 01–03, and the turntable retained the protected reference outcome. [Acceptance record](OVERHAUL_REPORT.md).

## Acceptance

- All 48 stable mission IDs have a timed solution, a local purpose, a distinct operating decision and an understandable optional challenge. Story progression, the Heartline ending and existing reward receipts survive replay and reload.
- The first three shifts teach route, hold, release and recognize an arrival. Record interaction, actual human comprehension and campaign active time independently.
- Check every yard's signals and pick targets, controls at compact landscape sizes, Persian and expanded text, keyboard focus, current key bindings and reduced motion. Measure acknowledgment and frame time in a live workload.
- Verify six endless variants, 64 cosmetic mappings and 30 achievement definitions, old-save compatibility, optional ads and bounded rewards. Retain existing voices and check the exported mix.
- Launch and check exact Windows and Web candidates, record hashes, keep concise current evidence, and state device, human, listening and portal gaps explicitly.
