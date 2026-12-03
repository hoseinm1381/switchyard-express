# Switchyard Express dispatch parity

28 November 2026 · Godot 4.7 stable

The reference was recorded from 0.1.14 before the diorama work. It contains one mastery clear for each of the 48 campaign missions and three deterministic seeds on each of the five endless yards and the festival. Endless runs use 18,000 or 54,000 simulation ticks depending on the seed. [Reference traces and save](qa/baseline_2d/README.md).

The parity check attaches the 3D board, replays the recorded commands at their original ticks and verifies that each switch and signal at its projected input position resolves to the original command ID. It compares command acceptance, traveled blocks and station calls, a digest of every simulation tick, completion and mastery, scores, and saved rewards. The tick digest includes reservations, closures, delays, route position, repairs and emergency stops.

The final 3D-attached run reported **66 scenarios and zero issues**. The independent campaign stress suite exited successfully after completing the campaign and 18 endless and festival runs, including 30-minute simulated workloads.

The Great Turntable additionally sends the recorded mouse input to the shift's 3D GUI handler. It verifies touch deduplication and camera reset before the replay, then checks turntable motion, wagon history, 27 station calls, three stars and the saved reward across 7,600 ticks. The yard sweep checks endpoint alignment, preserved crossings, framed stations and switch and signal hit centers in four sizes. The native sweep also measures the loaded scenery transforms against the actual rail curves.

Run from the project root after a Godot import, with `$godot` pointing to the 4.7 console executable.

```powershell
& $godot --headless --path . --script res://qa/check_dispatch_parity.gd
& $godot --headless --path . --script res://qa/check_diorama_pilot.gd -- --isolated-profile
& $godot --headless --path . --script res://qa/check_diorama_yards.gd -- --isolated-profile
```

See [candidate regression and device coverage](3D_RELEASE_QA.md) and [native render evidence](qa/3d_review/README.md).
