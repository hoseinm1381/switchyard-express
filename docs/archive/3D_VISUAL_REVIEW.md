# Switchyard Express visual review

28 November 2026. The screenshots are native Godot frames from the running game. Scripted dispatch inputs reproduce the same moments for inspection. The scores are visual judgments against the production brief.

| Area | Prior candidate | After this pass | What still reads as unfinished |
| --- | ---: | ---: | --- |
| Trains | 4/10 | 6/10 | At full-network zoom, fleet colors and ticket labels still do much of the identification. Three locomotive bodies cover eleven service types. The close shots still show simple roofs, chunky coupling details and regular, repeating steam puffs. |
| Regions | 4/10 | 5.5/10 | Frostpeak's tunnel structures still resemble little covers over a track. Brassbell feels sparsely developed for a city. Fogbrook has atmosphere, but its forests and waterfront are thin. Stormwatch's weather reads mainly through rain streaks and operational overlays. The repeated board shape and trees remain visible across chapters. |
| Finale | 2/10 | 6.5/10 | The focused arrival finally pays off the last dispatch. Whistlewood Central has its own silhouette, but still reads as a small station dressed for an event. The scene has no visible passengers or townspeople, and the lack of platform detail shows at this distance. |

## On-screen changes

- Express and Midnight services use a streamlined engine. Freight, maintenance, rescue, snowplow and runaway services use a square saddle tank. The branch-line engine has a fuller boiler, stronger side lining, visible lamp and cab details. Coupling geometry and translucent default steam are visible, and the wheel gauge and movement interfaces remain shared. [Live Silver Express](qa/3d_review/visual-polish/silver-express.webp) · [Midnight Train](qa/3d_review/visual-polish/midnight-train.webp) · [Shop close-up](qa/3d_review/visual-polish/locomotive-close-up.webp).
- Every region's depot has its own architectural features. Examples include Fogbrook's boardwalk canopy, Frostpeak's snowy entry, Brassbell's copper canopy and clock, and Heartline's rose window. The terrain colors and relief now differ more strongly by region, and Fogbrook's fog leaves more contrast on the rails. The native board uses 2× MSAA. [Six-region gameplay sheet](qa/3d_review/visual-polish/regions.webp).
- The last arrival retains the actual locomotive and coach at the real platform. The departure board and dispatch controls clear from the shot as the camera moves in. Lanterns, bunting and confetti frame the train. The shot holds up to 3.8 seconds with immediate access to the Shift Report. Reduced motion keeps the full-yard framing and hides confetti. [Previous finale](qa/3d_review/last-arrival-3d.png) · [Updated finale](qa/3d_review/visual-polish/last-arrival.webp) · [Compact layout](qa/3d_review/visual-polish/last-arrival-compact.webp).

## Where the regions still fall short

- **Whistlewood** reads immediately as a spring village. The cottages and flower beds look scattered, and the creek crossing needs more character. [The First Whistle](qa/3d_review/visual-polish/first-whistle.webp).
- **Fogbrook** has better rail contrast through the mist. Sparse isolated pines and a narrow ribbon of water give it little sense of a forest or waterfront. [The Silver Express](qa/3d_review/visual-polish/silver-express.webp).
- **Frostpeak** gets winter across through snow and roof shape. The twin portals still sit out in the open and lack the rock mass that would sell the tunnel. [Twin Tunnels](qa/3d_review/visual-polish/twin-tunnels.webp).
- **Brassbell** has the strongest individual buildings. Their spacing makes the yard look like separate stands and workshops on an empty lot. [Night Market Mayhem](qa/3d_review/visual-polish/night-market.webp).
- **Stormwatch** conveys operational danger through the red closure markers. The water and terrain themselves have limited movement and little visible storm damage. [First Rainfall](qa/3d_review/visual-polish/first-rainfall.webp).
- **Heartline** finally shows which stations have power. The repeated ruin arches communicate age, with little evidence of the recovery effort outside the stations. [Stations in the Dark](qa/3d_review/visual-polish/stations-in-the-dark.webp).

## Play this pass

Run the [Windows executable](release/diorama-visual-review/windows/SwitchyardExpress.exe), or serve the [Web package](release/diorama-visual-review/web) over HTTP. The earlier exact release candidate and its validation remain available at the original path. [Candidate baseline QA](3D_RELEASE_QA.md).

## Verification

The final visual pass cleared all 66 deterministic dispatch comparisons, 54 yard layouts at four board sizes, 64 cosmetics, and the UI and finale suites. The last-arrival capture ran at 1280 × 800 and 844 × 390 with the original 24-service result. The Windows executable launched cleanly. The exact Web package cleared the first shift in Edge, restored the save after reload, passed emulated landscape touch and the portrait notice, and opened a saved campaign at 1920 × 1080.

The 45-second native Heartline sample averaged 60.0 FPS, with a 20.71 ms p99 and a 34.93 ms worst frame on the RTX 5050 Laptop GPU. This pass adds desktop and emulated checks. Physical mobile rendering and input remain unverified. [Timing log](qa/3d_review/visual-polish/performance.txt) · [Package hashes](qa/3d_review/visual-polish/sha256.txt).
