# 3D railway kit

Run `blender --background --factory-startup --python-exit-code 1 --python art_source/construct_railway_3d.py` from the project root. The script builds the movable train assemblies in Blender, reads the existing `valley_depots.blend` collections without saving over them, and exports the small binary glTF library to `art/railway_3d`. Godot imports that library during `--import`.

| Interface | Convention |
| --- | --- |
| World dimensions | One Godot unit is one authored diorama meter. Each original logical coordinate unit maps to 0.025 m in the visual world. Simulation data stays in the original coordinates. |
| Axes | Blender Z-up and train nose along negative Y. Godot Y-up and train nose along positive Z after glTF import. |
| Rail gauge | Centerlines 0.42 m apart. Top of both rail heads at visual Y 0.14 m. |
| Vehicle pivot | Centerline at rail height. Axle origins sit 0.145 m above the rail, with tire centers over the rail heads. |
| Vehicle interfaces | Named wheel nodes, connecting rods, exhaust, and coupler sockets. A shared `Livery` surface receives the catalog tint. |
| Depot pivot | Original platform bottom at Y 0 after re-centering the authored collection. Shop and yard wrappers set their own display scale. |
| Coupler pitch | Derived from the visual equivalent of the model 35-unit wagon gap. |
| Runtime materials | Fixed paint is baked into vertex colors on one surface per wheel and on the shared sections of the buildings. The live livery, brass and illuminated windows retain separate material slots. Repeated track and vegetation meshes use MultiMesh. The Web yard disables the native directional shadow pass. |

`rail_paths.gd` constructs the block centerlines. Curve and crossing positions remain read-only presentation data. `rail_consist.gd` places vehicles from model fractions and traveled edge history.

The shared axle and coupler interfaces serve three different locomotive bodies. The branch engine carries lighter services, the streamlined engine handles express and Midnight services, and the industrial saddle tank handles work and rescue consists. Depot features are rebuilt from the six original editable collections plus the platform and roof details in the generator.

Run `py -3 -B qa/check_railway_kit.py` to check GLB packaging, material counts, geometry totals, the wheel palette surface, wheel contact and gauge, and required sockets.

## Regional scenery and events

Run `blender --background --factory-startup --python-exit-code 1 --python art_source/construct_regional_props.py` to rebuild the six regional kits and the swimming duck. Each file has one palette surface and a measured ground pivot. The yard uses one MultiMesh per prop model and measures placement against the rendered curves. Frostpeak ridges and Brassbell boiler sheds prefer plots behind the rail yard. Heartline lantern gates appear in the reunion and festival. The duck flock has its own batch, driven by the crossing closure.

The runtime story presentation reads the same arrival and closing cues as the original dispatch boards. Window surfaces respond to the Heartline tender and the Midnight Train. The final confetti is anchored to the station of the last service. It is hidden under reduced motion.
