# Switchyard Express 0.1.14 reference

Captured on 27 November 2026 before runtime conversion. The original source snapshot is retained in the development archive. Windows and Web export hashes are recorded in `sha256.txt`.

The baseline Godot 4.7 suite finished all 48 missions at three stars in 180.5 simulated minutes and passed all 18 endless stress runs. The existing UI, service, finale and six regional test suites passed. See `performance.txt` for the 180-second renderer measurement.

`dispatch-traces.json` preserves commands issued at each simulation tick, their acceptance, actual service segments and station calls, and final score, mastery, and reward for 66 scenarios. Each digest covers every simulated tick, including movement, reservations, switch and signal state, closures, repairs and completion. Replay with `qa/check_dispatch_parity.gd`.

`dispatch-v1.save` was written by the original save system while settling the reference runs. It includes all campaign results, endless records, chapter awards, an owned and equipped locomotive, and Persian text at 130%. It contains synthetic QA progress.
