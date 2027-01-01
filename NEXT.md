# Next pass

## 0.50 built and hosted (Dec 27, 19:24)

`https://gofile.io/d/bW3x6qrs` - 98,881,084 bytes, md5 7bb579e8ed71affb9e8ddd0c632256b0
(gofile's own report matches both). Version 0.50 / code 45, cert 5c065d15.

In it: the account-screen 20 s deadline, the frame line with pairs instead of
islands, the signing self-check, and the updater plugin with its two permissions,
inert until the release host is decided. 99 MB against 0.48's 153 MB.

Packaged by tools/package_apk.sh: Godot writes the assets, then gradle packages in
a fresh JVM with the Kotlin tasks UP-TO-DATE. That is the fix for the memory wall
above, and it is repeatable.

Unproven, and only a phone settles it: whether the plugin registers
(`Engine.get_singleton("Updater")` returns non-null). Everything else was checked
from the APK's own bytes.


## The gradle package step does not fit this box (Dec 27, 19:03)

0.50 is ready in source (pairs row, cert line, updater plugin, version 0.50 /
code 45) but the APK cannot be packaged here right now. `packageStandardRelease`
needs the Gradle JVM at about 1.2 GB RSS while the Godot editor still holds its
own memory for the export, and the kernel OOM-kills the JVM.

Tried, with the failure each time:

| JVM settings | result |
| --- | --- |
| 448m heap, 256m metaspace | Java heap space inside IncrementalSplitterRunnable |
| 768m heap, 192m metaspace | OOM-killed, anon-rss 1.2 GB |
| 320m heap, 224m metaspace | Java heap space at collectStandardReleaseDependencies |
| 704m heap, 160m metaspace | Metaspace |
| 640m heap, 288m metaspace, 96m direct | OOM-killed, anon-rss 1.18 GB |

It did build twice earlier in the day at 448m heap (196.9 MB APK), so this is
borderline rather than impossible: it depends on how much else the box is
holding. Options, cheapest first:

1. **Package one ABI, splice the other.** Let gradle package a single-ABI APK
   (half the bytes it has to hold), then add the other ABI's .so files with
   tools/shrink_apk.py, which already rewrites the zip, flips extractNativeLibs
   and re-signs. No new tooling.
2. Retry when the box is quieter, at 448m heap, the setting that worked before.
3. Build on a machine with more RAM.
4. Splice the plugin dex into an editor-exported APK instead of building with
   gradle at all. A day of work, needs a binary manifest editor for the new
   permission elements, and is the fallback only if the above all fail.


## Physics: what the 27 ms step actually is (Dec 27, 18:45)

**The "hundred times the box" was our own measurement bug.** His phone reported
4.5 ms per physics step against numbers I had taken from script-side timers,
which are not the same quantity. Measured like for like, the box's whole engine
physics step is 0.385 ms with the traffic pool full. 4.5 / 0.385 = **12x**, which
is a phone against a server core. Physics is explained; it is not pathological.

Per-step breakdown on the box (`--synctest`, 14 traffic bodies, 32 pairs,
medians of 30 frames, each condition isolated):

| condition | per step | what it removes |
| --- | --- | --- |
| moving (as shipped) | 0.385 ms | nothing |
| sync_to_physics off | 0.379 ms | the in-step kinematic cast: **6 us, nothing** |
| traffic script off, bodies left in place | 0.246 ms | moving 14 bodies: **0.133 ms, 35%** |
| VehicleBody frozen | 0.176 ms | the car in the solver: **0.070 ms, 18%** |
| traffic shapes disabled | 0.187 ms | the shapes: nothing, inside the noise |

So the cost is the broadphase re-insertion each moved body forces, about 9.5 us
per moved body per step, not the kinematic cast and not contact generation. If
his 4.5 ms has the same shape: traffic movement ~1.6 ms, car ~0.8 ms, static
world and character ~2.1 ms.

### Options, priced and NOT taken

- **A. Area3D per traffic car.** The area still moves, so the BVH re-insertion
  stays. Removes contact generation, which measures at nothing. Expect a small
  fraction of the 35%, not the 35%.
- **B. One merged collider layer rebuilt as cars move.** A concave rebuild every
  time traffic moves is likely worse than 14 boxes. Only wins if cars stop
  moving, and they do not.
- **C. No physics object for traffic; hit test in script.** 14 box-overlap
  checks against the player per step, a few us. Removes the whole 0.133 ms, the
  full 35%. Costs us the physical push: a car would register a hit but no longer
  shove the player. That is a gameplay change for him to approve, so it stays on
  the shelf priced, not built.
- **D. sync_to_physics off, keep the bodies.** 2%. Not worth touching.

Stop hunting physics until his next number says physics is still the top cost.
The largest single item his phone reported was our own `_process` at 37 ms.


## Facades and frames (Dec 22, 15:15)

**Shipped as 0.36** (gofile MOoOUppi, 147,676,578 bytes, md5 c963cf4f...). Verified:

- The shopfront door. It was in the glass slot, so it read as one more pane and
  no frame ever showed a door. It is a solid panel now. Frame: /tmp/facade/
  zoom_door_final.png - glazing either side, two jambs, the leaf between them,
  canopy above, shot from the pavement 10 m out.
- Window sills under every window, and a cornice along the roofline. Before/after
  on the street frame, /tmp/facade/sills_pair.png and zoom_corn2.png.
- Ground floor closed (33db764) and shop glass as a dark box (39caa4d) from the
  previous run.

**Retracted: the LOD ring.** A mid-distance ring measured from the block CENTRE
put the kit outside the ring for the whole block - a block is 104 m across, so its
centre is 52 m from its own wall - and 0.35 shipped with the coarse stand-in
everywhere. Reverted in 0.36. The "prims 458,009 -> 315,749" figure came from that
bug and is withdrawn; re-measured with the ring reverted, prims 458,009 -> 458,009,
draws 137.9 -> 139.4, far-city load step 413 -> 440 ms (medians of three). No frame
or load win that night.

**Two instrument bugs found and fixed, both mine:**
- The facadeshot camera framed every shot from the world origin: `look_at` ran on a
  node whose position had not been applied yet. Use `look_at_from_position`.
- `substr(7)` on `--tgx=` / `--tgz=` (six-character prefixes) dropped the minus
  sign, so every target with a negative coordinate landed on the wrong side.
  Earlier facade pairs were therefore shot from a different viewpoint than
  described; each pair is still a valid A/B because both sides were wrong the same
  way.

**Instrument now:** `--facadeshot --px= --pz= --camx= --camz= --tgx= --tgz= --camy=
--tgty=` and `--slotpaint`, which paints each kit slot a flat colour (brick red,
trim green, glass blue, roof yellow) and the coarse stand-in magenta, with fog and
glow off. That colour test is what named the wall in one frame; use it first on any
"which mesh is this" question.

Still open at street level: interiors behind the shop glass, the residential
ground floor beyond a door, and the door leaf on the all-wall residential doors
(unverified - only the com shopfront bay has been seen).

## Facades (Dec 22, 03:27)

Pushed: 33db764 (ground floor closed), 39caa4d (shop glass as a box, dark, under a
canopy), then a door leaf in the door bay and doors on every wall for residential.

**Not yet seen:** the door leaf and the all-walls residential doors. The only
camera I have puts a bus and a tree in front of the door bay, and hiding the
vehicles did not work (the bus is not a MultiMeshInstance3D under 90 m). Next run:
find what the bus actually is, hide it, and look at the door bay before claiming
it.

**Verified this run:** the shop glass. It was a single quad that never drew - a
pure red test colour came back pixel-identical - and it is now a thin box, which
is why the ground floor reads as glazed shopfronts instead of a beige wall.

Still open at street level: window sills, a top cornice, interiors behind the
glass, and the residential ground floor beyond a door.


## Facades (Dec 22, 03:18)

**Verified and pushed (33db764):** the shopfront bay keeps its wall. Before that,
every building was open at street level: you could see the next street, the trees
and the horizon straight through the ground floor, held up by columns. Before and
after frames are in /tmp/facade/before.png and after.png, same fixed camera.

Still to do at street level, in order:
1. The shop windows are wall-coloured, not glass. `_shopfront` draws glass at
   0.03 m out from the wall face, which the wall piece buries; the offsets need to
   clear it (the trims too). Not yet verified.
2. No doors. `_shopfront` has a door bay with jambs but no leaf, and the kit's
   residential door piece only lands on the +z wall.
3. Then plinth/cornice and window sills.

**Instrument:** `--facadeshot` puts the camera at a fixed point (-480, 1.65, -292)
looking at (-480, 2.0, -338), hides the HUD and the diag, and saves
/tmp/facade/shot.png. Compare two builds on that same frame, never on a moving
camera - the camera used to follow the building's bounds, so the view changed
whenever the geometry did and I compared two different pictures twice.

**Trap:** the render process hangs after saving and is killed by `timeout`. With
`timeout 40` the image is often NOT written and the previous file is copied, which
looks like "identical". Always give it 60 s and check the file's mtime/size.


## Frames and loading: what is measured, and how (Dec 22, 02:56)

Read this before touching frames or load again.

**This box lies about timing.** The same build measured 44 ms and 435 ms for the
same step in different runs. Every load or frame number is a median of at least
three runs, or it does not get reported.

Solid numbers, spawn view, eight-frame averages:

- 505 draw calls, 1,133,518 primitives, all systems on.
- map layer 10 calls, HUD 36 calls, sun shadows 80 calls. The UI is not the cost.
- shadows are already off in the low preset (`shadow_enabled = high`), so that 80
  is already saved on the phone.
- 432 visible meshes for ~430 calls: the city is merged one call per mesh.
- at the Hounds corner: 520 calls, 617,382 prims.

Cold start here (deltas, not cumulative): engine init 860, city build ~900-1000,
places ~110, properties ~165, cars and people ~80, map ~20, screens ~255.

City build steps: blocks ~260, coarse_far ~360, commit ~65, parked_cars 46,
west_edge 44, markings 36, city_edge 24, materials 22, streetlights 22.

The far-detail copy was changed to `SurfaceTool.append_from` (b13ca61): simpler,
frame byte-identical, and **no faster** - the cost is generating the far
buildings, not copying them. Do not claim it as a win.

Real levers left: cache the block and far-detail generation to the device once,
then load it. Primitives (~1.1M at spawn) are the frame lever, not draw calls.

Probes: `--perfcheck pos=x,y,z yaw=r [nohud] [nolights] [noshadow]`,
`--layersplit`, `--mapcost`, `--hudtree`, `--drawsplit` (rings), `--edgeshot`,
`--shoretest`, `--carshore`. Flags without a `--` separator land in
get_cmdline_args, so probes must read both arg lists.


## City edge: the sea (Dec 22, 02:28)

He rejected the concrete parapet: the city ends at water on all four sides.

- The last road runs along a paved promenade (10 m deep), with bollards on it.
- The promenade ends at a stone sea wall, and a metal railing with posts runs the
  whole way round on top of it. The railing carries the collision, so a car stops
  at the shore because of something it can see, not an invisible plane.
- Past the wall the sea runs out 2.6 km to the horizon. The water material was
  metallic 0.55 / roughness 0.12 and threw a long specular band that read as a
  grey pier to the horizon; it is now roughness 0.46 / metallic 0.12, so it reads
  as water.
- The ground slab was shrunk to end at the waterline (it used to run 450 m past
  the last road and end in the sky), so there is a real 1.4 m drop to the water.
- Trap found and fixed: the promenade runs are long-in-X on the north and south
  and long-in-Z on the east and west; the flag was inverted and built a 1.3 km
  pier out into the sea, which showed in the first frame as a grey strip running
  to the horizon.

Shot flag `--edgeshot` (HUD hidden), frames in /tmp/shots8/.

Still open: no sign or anything telling the player they have reached the edge of
the city, and no way out (a highway or a bridge) if he ever wants one.

# Next pass

## City edge (Dec 22, 02:20)

The city used to stop dead: the ground slab ran on 450 m past the last road and
ended in the sky, and only the west side had a wall. `_city_edge()` now gives all
four sides the edge a city has:

- a parapet along the last road on every side (concrete face, pale cap, metal
  rail on posts), with the collision on the parapet, so the limit is a thing you
  can see and hit rather than an invisible wall
- a gravel verge between the last road and the parapet
- scrub ground beyond the parapet out to 900 m, and a treeline planted just past
  it on all four sides, so the city is surrounded by something
- low ridges 1.1-1.4 km out for a horizon (fog softens them; in low quality they
  are mostly fog, which is fine)
- the west ring follows the west column of blocks (-736) instead of cutting
  through them

Shot flag `--edgeshot`, frames in /tmp/shots8/.

Still open: the ring is a hard stop. Nothing yet tells the player they are
leaving the city (no sign, no "turn back"), and there is no way out to a highway.

# Next pass

## Marchetti: closed (Dec 22, 02:00)

The two items that stood open were the shot rig, not the building:

- The first frame of every capture run was one render behind, so it saved the
  boot view; and several cameras stood *inside* the shell (the block runs
  x 299..332, the door is at x 310). `--marchettishot` now derives every camera
  from `places.places["marchetti"]["ext_door"]` and throws away a warm-up frame.
- Real defect fixed: the door glass was built twice at the same coordinates and
  the two panels fought in the depth buffer, combing the top edge of the glass.
  Duplicate removed, glass toned to a pale lit panel (was a glowing slab).
- Side elevation is built on both z faces as designed, but both faces are party
  walls against the neighbouring buildings in the same block, so they never show
  from the street. Left in place; nothing to fix.

## The Hounds: first pass built (Dec 22, 02:03)

New gang place, id `hounds`, reserved lot (i 3, j 2), red/black, exterior done:

- garage mouth: rolled-up shutter drum over the doorway, guides down both sides,
  red lamp over it with a red omni light
- the sign: dark board with a dog's head (ears, muzzle, two eyes) in cream, red
  rule under it, and the Arabic name on the generic board above
- winners' names board on the pier beside the door: six cream lines with red
  numbers, because the wall is the prize
- the lift bay out in the alley: two posts, crossbar, arms, a canopy, and a car
  up in the air with its wheels hanging (the one thing nowhere else has)
- two low modified cars at the kerb, tyres stacked, a barrel with a fire in it
  and an orange light, one of them on the pavement watching the street
- interior reuses the garage room set (lift, shelves, bench, tyres) for now

Open on it:

1. Front wall still reads mauve-pink, not red and black: the place colour tints
   the facade texture and even a very dark red comes out mauve. Needs either a
   darker facade set for this place or painted panels over the piers.
2. The lot faces a street, so it is a corner garage and not the narrow alley
   behind the commercial street the design asks for. Needs a lot behind the row
   whose only frontage is an alley, or a wall built across the street mouth.
3. The café is built at the door end of the same room (counter with a red band,
   cupboard behind it, three chairs and a table, TV on the wall, jukebox, the
   names board again inside). There is still no upper floor: the room is one
   storey, so the café sits beside the workshop, not above it.
4. Door is the generic 1.5 m leaf inside the shutter frame. A real garage-wide
   opening needs the facade hole widened for this place.

## Merge pass notes (Dec 7, night)

- `places.merge_static_boxes()` bakes every static flat-coloured box into one
  vertex-coloured mesh per 50 m cell (emissive boxes get their own mesh per
  cell). Source meshes are set to null; their StaticBody3D collision children
  stay on the nodes, so collision is untouched.
- TRAP: anything that resizes a mesh at runtime breaks when its mesh is nulled
  by the merge. `_update_marker()` writes `(marker.mesh as BoxMesh).size` every
  time a room is entered or left, which threw "Invalid assignment of property
  'size' on a null instance" five times a run until the marker was excluded.
  Any new code that mutates a mesh (size, surface, material) after build must
  either be added to the skip list in `merge_static_boxes()` or be excluded by
  name, or it will crash only when a player does the thing that triggers it.
- Frame time from the headless/xvfb harness is a software renderer. Use it for
  same-scene before/after deltas only. It is not evidence about the user's
  phone. Draw calls, triangles, material instances and texture memory are the
  defensible numbers.

## Draw call accounting, spawn camera (Dec 7, late)

Measured with `--perfcheck pos=0,0.1,0 yaw=0` (fixed camera, low preset):

- merge off: 1399 calls / 356,848 tris; merge on: 885 calls / 356,848 tris
- visible meshes in frustum 354; their surfaces sum to 515
- HUD hidden (`nohud` flag): 885 -> 818 calls, so all CanvasLayers together are 67
- shadows are already off in the low preset (`_apply_quality`), so `noshadow`
  changes nothing at spawn: the 885 is not shadow-driven
- still unexplained: 885 calls against 515 visible surfaces + 67 HUD. Next
  suspect is per-object passes (alpha materials, LOD/visibility) - worth
  checking with `Performance.RENDER_TOTAL_OBJECTS_IN_FRAME` (655 at spawn)
  before optimising anything else.

Harness frame time at spawn is bimodal (262 ms and ~1240 ms for the same
build). Do not quote milliseconds from this box. Draw calls, triangles,
material instances and texture memory only.

Branch state: clean, no half-applied change. Next up is MultiMesh for the four
repeated car designs (vaquero 28, hyper-turbo 22, bmw 16, tesla 6 copies) and
crowd_man, then re-measure spawn draw calls.

### Inventory of the 638 (everything hidden except city surface)

Visible in frustum at spawn, after models, boxes and HUD are hidden:
- built-in meshes: BoxMesh 114 (these were hidden in that test), CylinderMesh 31,
  CapsuleMesh 60, SphereMesh 19, TorusMesh 3, ArrayMesh 4
- Label3D: 58 in the city, 52 inside the frustum (each label is its own draw)
- MultiMeshInstance3D: 80 nodes already exist in the city
- no SubViewport anywhere; the minimap is 2D (map.gd)
These account for roughly 250 calls, not 638, so the counter still has an
unexplained remainder. Next diagnostic: read RenderingServer's per-viewport
draw count (or Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME against a single
forced draw with a manual flush) instead of inferring from hidden nodes, and
list the ArrayMesh nodes by name with their triangle counts - the 4 ArrayMesh
instances are the only city-surface candidates that are not a primitive.

### Where the draw-call work stands (end of this run)

- spawn: 1399 unmerged -> 885 (primitives merged) -> 781 (ground ArrayMesh merged)
- triangles identical at 356,848 in every case
- merged: 1508 primitives into 23 cell meshes, 20 ground surfaces into 10
- lights: no effect on calls (781 with and without); they only cost frame time
- OPEN: 781 calls vs ~453 accounted (254 visible meshes + 52 labels + 80
  MultiMeshInstance3D + 67 HUD). Next: read RenderingServer's per-viewport
  draw count and compare with Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME
  before touching anything else.
- Next after that: label distance cull (nearest 1-2), collapse MultiMesh nodes
  sharing mesh+material, then the office pass, then the APK.

### Lights (next run, NOT applied)

Inventory at spawn: 54 OmniLight3D in the city, 29 inside the frustum, none
within 60 m of the camera, no shadows, no spot lights. Hiding every light
changed frame time and not draw calls, so lights are a fragment-shader cost,
which is exactly the kind of cost a PowerVR pays for.
I wrote a distance cull (hide omni lights beyond 70 m, keep the emissive heads
so the street still reads lit) and then reverted it unverified: at spawn there
are no lights within 60 m, so the cull would leave the whole spawn view with no
real light and I have not looked at a frame of it. Apply it next run together
with a spawn frame to compare, because a dark city is worse than a slow one.
Harness frame time is bimodal at this magnitude: the same effective state
measured 293 ms and 470 ms in different runs, so it cannot prove this either way.

## Render path limits (measured, Dec 8 2026)

- An albedo texture on a `_tbox` box surface does not survive this render path
  (`gl_compatibility` + `--lowq`): the surface comes back as the flat
  `albedo_color` tint with no grain. Proved by putting a wood texture on the
  Marchetti floor and sampling pixels across it: every sample equalled the tint.
- Consequence: floors, wainscot and any other "textured" box are laid as
  geometry with a tone per board or panel. Do not spend another pass trying to
  texture a box.
- Surfaces built as quads keep their texture: building facades and the roads
  read fine. The loss is specific to box meshes.
- Emissive materials with a texture blow out to white; alpha textures and vertex
  alpha render as nothing; a plain blended colour works.

## Scrap Kings yard (branch scrap-kings, commit c035a5a and after)

Built on a branch off 96ae6a1. Not exported, not merged, tag untouched.

- **The lot is provisional.** The yard sits in the generator's reserved-lots
  table at `i=4, j=1` (`who: "scrap"`), which resolves to **D_COM**. The
  generator has no industrial district at all: `district_of` returns D_COM for
  every lot in that row. Do not invent one on this branch. If the fifth
  district happens, the reserved-lots row moves and the yard goes with it,
  because the lot is data and the build reads the row.
- `places.gd` `_build_yard` replaces the shop shell for a `yard: true` def: no
  room, no lobby, no door. Sand ground, chain-link fence, gate with the
  SCRAP KINGS plate on posts, edge stacks of crushed bodies, the working pile,
  crane, press with hopper, weighbridge and kiosk, drums, tyres, fire drum,
  skip, sheet steel, portacabin office with lit windows.
- **No interior yet.** The research doc has a parts store with drums and an
  office with one man counting. The office is exterior only.
- Render hook: `--scrapshot`. It must set `_control_frame` before waiting for
  the boot to close, exactly like `--marchettishot`, or it captures the splash.
- Not measured: the yard's draw-call and triangle cost. Measure it on the
  branch before it ever ships.

## Source backup and restore (Dec 8, 04:50)

- The repo has **no git remote**. The only copies live on this workspace
  filesystem. `/downloads/backups/` holds tar.gz archives of the working tree.
- `git bundle create` **OOMs by default** on this repo: `pack-objects died of
  signal 9` packing a 1.9G .git. It works with delta compression off:
  `git -c pack.window=0 -c pack.threads=1 -c pack.windowMemory=16m bundle create
  OUT.bundle ship-candidate-51d4wttK` (74 s, 1.97G, complete history). The
  smaller alternative is `git archive --format=tar.gz -o OUT.tar.gz
  ship-candidate-51d4wttK` (374 MB, tree only, no history).
- Verified bundle: `/downloads/backups/citygame-dec2-51d4wttK.bundle`,
  1,969,494,938 bytes, sha256 3e263ea1...a386ec7a. `git bundle verify` says
  okay and records a complete history; cloned from it, HEAD is 96ae6a1, tree
  `dda80cf7...`, tag present, import clean, boots, renders the start frame.
- Verified archive: `/downloads/backups/citygame-51d4wttK-20261208-0451.tar.gz`,
  374,332,659 bytes, sha256 584b6350...f57454, 258 tracked files. It carries
  `project.godot`, `export_presets.cfg` and the signing keystore
  (`build/keys/citydrive.keystore`).
- **Restore proof:** extracted into a clean directory, `git add -Af` +
  `git write-tree` gives tree `dda80cf733fa0a6496f881b2b6fe141e41a905fd`,
  identical to `ship-candidate-51d4wttK^{tree}`. Note `git add -A` without
  `-f` under-reports: `.gitignore` lists `assets/`, and the assets are
  force-added to git.
- **A restored copy does not boot until it is imported once.** Run
  `godot --headless --path . --import` first; `class_name` globals live in
  `.godot/global_script_class_cache.cfg`, which is gitignored, so a fresh copy
  throws "Identifier ... not declared" parse errors until the cache exists.
  After the import, the restored copy boots clean and renders the start frame.
- Not in the archive: the Godot binary (`~/godot/Godot_v4.7.2-stable_linux.x86_64`),
  the Android SDK and the export templates. Source is recoverable; the
  toolchain is not.

## The shipped source was incomplete (found Dec 8, 05:00)

- **Root cause:** `.gitignore` lists `assets/`, and only 169 of the 1,164 files
  under `assets/` had ever been force-added. `camper.glb` - the player - plus
  `crowd_man.glb` and 990 other files existed only in the working tree and the
  editor's import cache. `git archive` and `git bundle` both faithfully
  reproduced a source that could not rebuild the game: a clean clone loaded
  the blocky fallback character instead of the Camper.
- **Fix:** branch `ship-src-51d4wttK` off `96ae6a1`, commit `ba3f5b1` tracks
  every missing file under `assets/` (995 files, 88.75 MB). Merged into
  `scrap-kings` as `19ae456`. The tag still points at `96ae6a1` and is still
  incomplete on its own: the shipped source is `ship-src-51d4wttK`.
- **Verified artifacts** in `/downloads/backups/`:
  - `citygame-dec2-all-20261208-0457.bundle` - 2,040,286,561 bytes, sha256
    `1b642bb2...ce01070b`, all refs, complete history.
  - `citygame-ship-src-20261208-0457.tar.gz` - 448,640,187 bytes, sha256
    `ac6c9eae...35a8aee5`, the shipped source tree.
- **Restore proof:** cloned from the bundle, `ship-src-51d4wttK` tree
  `c6eef2cf...` matches the branch exactly, import 0 errors, boots, and the
  start frame shows the Camper in the plaid shirt - the same man as the real
  repo. Before the asset commit the same restore produced a placeholder.
- **Rule:** any new file under `assets/` needs `git add -f`. A backup is only
  proven by cloning it, importing it and looking at a frame.

### Follow-up: .gitignore (Dec 8, 05:01)

`assets/` is no longer ignored. `.gitignore` now holds `.godot/` alone, and
every file under `assets/` (1,164 of them) is tracked, so a clean clone
carries the whole art set. Committed on `ship-src-51d4wttK` as `75c31eb`,
merged into `scrap-kings` as `41521d5`.

Restored again from the new bundle: clone tree `2eaa7293...` matches
`ship-src-51d4wttK`, 1,164 asset files present, import 0 errors, boot clean.
No re-render: the frame from the previous restore already proved the Camper.

The asset-less artifacts from 04:51 and 04:55 are retired - they were proven
incomplete and a copy of them is a trap.

### Scrap Kings draw-call cost (measured Dec 8, 05:07)

Identical placed camera on an identical code path: `--perfcheck pos=-64,0,-358
yaw=-1.5708 --lowq --phone`, the street view across the yard. The tag was
measured in a detached worktree at 96ae6a1.

| build | draw calls | objects | primitives |
|---|---|---|---|
| 96ae6a1 (no yard) | 455 | 819 | 581,008 |
| scrap-kings (yard) | 558 | 922 | 673,684 |

The yard costs **+103 draw calls and +92,676 primitives** at that view
(+15.9% triangles). Cause is structural: `_build_yard` emits roughly a
thousand individual boxes and each one is its own draw call. Merging the yard's
static boxes per material, the way the city surface is merged, would remove
most of that. Worth doing before this ever ships; not worth doing at 5am.

## Lag and loading pass (Dec 21, night)

Measured on the desktop box, labelled as such. Not phone numbers.

Boot phases (`--boottime`, headless): engine init 1042 ms, first frame 1106,
world 1394, city 1408 (city+places 1908), properties 206, cars and people 102,
map 35, screens 424, rooms 64. Total 2954 ms, 8567 nodes. The phone boot was
56 s on the same code, 19x this box; the gap is flash unpacking of the 148 MB
package, first-use shader compile and texture upload, none of which exist here.

Frame at spawn (`--perfcheck pos=0,0.1,0 yaw=0`, 640x360 window): 419 draw
calls, 1060 objects, 819,363 primitives, msaa_3d=1, scaling_3d_scale=1.0,
texture memory 103.8 MB, vram 162.3 MB.

Draw attribution (`--drawattrib`, base 342 calls / 690,078 prims; the walk was
cut off by a 100 s timeout at 1 fps, so 415k of 690k is attributed):
multimesh 61 instances 128,940 prims in 14 draws, places 115,948 in 30, street
paint M_paint_ 65,378, ground shadows 50,048 in 4, sun shadow pass 34,508 in 25,
traffic signals 8,912. No single defect left; the rest is city triangle volume.

Textures: 212 files, 511 MB raw, 54 of them >= 1024 px (412 MB raw). Sixteen
2048x2048 megakit sheets are 268 MB of that. They ARE VRAM compressed on
Android (import_etc2_astc=true, vram_texture true, compress/mode=2), so the
phone carries ~104 MB, not 511 MB. Next candidate: 2048 -> 1024 on those
sixteen, only if a rendered A/B at driving distance in a zoomed crop shows no
difference. Do not ship the cut without that comparison.

Open: time the `city.visible = false` toggle at the door line in places.gd
`_process`; if it is the entry hitch, move it to a camera cull mask.

### Two leads closed by measurement (Dec 22, 01:00)

1. Megakit 2048 textures are not the memory hog. Downscaled all sixteen
   2048x2048 sheets to 1024 and re-imported: rendered A/B at the street camera
   (`--texshot`, 1600x720) is indistinguishable (mean pixel diff 0.09, p99 1.0,
   only moving cars differ), and runtime texture memory went 103,805,380 ->
   101,708,228, i.e. 2.1 MB of 103 MB. Reverted, source restored. The 103 MB is
   spread across all 212 textures, not concentrated in the big sheets.
2. The city hide at the door line is not the entry hitch. `--hitchprobe` times
   `city.visible = false/true` on the real 205-child city subtree: 0.08-0.36 ms
   per toggle. Whatever he feels walking into a place, it is not that call.

### Facade / LOD check (Dec 22, 01:07)

`--loddist` stands the camera on one axis from a block centre at 74 m (kit
version) and 84 m (coarse version) and saves both frames. Same building, same
door and window layout, same proportions in the two frames: the near-ring
handover no longer changes the shape of a building. That defect is closed.

What the close-up frames do show: at 5-15 m from a wall the facade still reads
flat. The wall carries a texture and the windows have a thin lighter frame, but
windows and doors are dark rectangles sitting in the wall plane with no reveal,
no sill and no shadow under anything. `_apply_quality` does not strip any of
this (it only touches msaa, render scale, shadows, fog and camera far), so it is
the geometry, not the quality preset. Next: give windows a real reveal and a
sill and give doors a recess, on the kit pieces the near ring uses.

### Facade depth, what the frames actually show (Dec 22, 01:10)

Tried and rejected, both reverted:
- sill + lintel + jamb bars around every kit window piece: rendered at the same
  camera the frame was pixel-identical to before (mean diff 0.0) while adding
  ~3,000 triangles per block. The kit window piece already carries its own frame
  and sill, so the extra bars land inside it.
- height-baked contact darkening in `_emit` vertex colours (0.74 at the pavement
  to 1.0 at 6 m): the wall region of the frame came back identical to 0.1 RGB.
  Either the wall being looked at is not a kit piece, or the tint it uses is not
  the one multiplied. Not proven, so not shipped.

What is established: `_apply_quality` on Android runs `low`, which sets the sun's
`shadow_enabled = false`. So on his phone nothing in the city casts a shadow at
all, which is why every wall reads as a flat plane. Walls themselves are
`_mass` boxes carrying a per-district facade PNG (`facade_res1`, `facade_glass`,
`facade_tower`) with the window pattern painted on, plus `_mass_details` cornice,
pilasters, a 4.2 m base course and a ledge every second floor. The near-ring kit
version replaces that with real window and door pieces.

Next, in order of likely payoff:
1. Find which of the two is on screen at 5 m (kit piece or `_mass` texture) by
   hiding one and re-rendering the same camera. Do not guess again.
2. Whichever it is, the depth has to come from something that survives with
   shadows off: a painted-in AO gradient in the facade texture under each window
   row, or real reveal geometry placed against the actual wall plane.

### Where the flat look actually comes from (Dec 22, 01:11)

Three more experiments, all measured at the same camera:
- hiding the near-ring kit node drops primitives by 41,658 but changes only 1% of
  pixels: the kit pieces at this camera are mostly not the wall you see.
- painting soft shadows under every bright frame line into facade_res1,
  facade_concrete and facade_old2 changed nothing on screen.
- which leaves the real answer: the wall at eye level is the 4.2 m base course
  `_mass` lays under every building, and `_mass` hardcodes the same
  "facade_res1_base" texture for every district. It is plain stone, with the kit
  openings cut into it. Above 4.2 m the painted facade texture starts, which is
  why nothing at street level has any detail at all.

So the street-level fix is the base course, not the window pieces: per-district
base treatment (shopfront glass and doorways in commercial, darker plinth and
stone band in old town, tiled shopfronts in residential), with the shading baked
into it because the Android preset runs with the sun's shadow off.

### Map: the river it painted does not exist (Dec 22, 01:14)

`paint_map` still filled a 150 m blue band down the whole bake plus a wedge on
each coast, from when the city had a river. The river was removed from the world
on Dec 15 and the west strip became a real column of blocks, so the map was
showing water where the player can drive, and hiding the blocks that are there.
Removed the three fills. Baked the map with the new `--mapsave` probe: 0.00% of
the texture is now water-toned, and the west column reads as blocks like every
other column.

### Map legend: sized to its labels (Dec 22, 01:18)

The legend panel took the whole right column, so on a 1600-wide screen it was a
600 px empty box beside nine short labels. It now measures the longest label
(with the two property rows) and draws only that wide. Verified with `--mapshot`
at 1600x720. The mission card below it still spans the full column; if that reads
as dead space too, size it to the wrapped text height and its longest line.

### Commercial base course: built, then reverted unproven (Dec 22, 01:20)

Implemented the shopfront band in `_mass` for `facade_com*` buildings: dark kerb
plinth, glass 0.5 to 3.4 m, frame band above, pilasters per 5 m bay, recessed
door per bay. Rendered it at the two cameras that show a commercial block
(74 m, kit showing; 84 m, coarse showing): 1.3% of pixels changed at 84 m and
nothing at 74 m. That means neither camera is looking at a `_mass` wall: at 74 m
the kit version covers it and at 84 m the coarse version does. Reverted rather
than ship a visual change I cannot show.

Where street-level work has to go, therefore: the kit pieces (near ring) and the
coarse builder in kit.gd (mid ring), not `_mass`. `_mass` only shows on blocks
that never get a kit or coarse build.

Next run needs one camera flag that stands on the pavement of a commercial block,
1.6 m eye height, 6 m off the wall, looking along the street, saving before/after
frames. That is the frame to judge shopfronts on.

### --streetshot: the eye-level frame for street-level work (Dec 22, 01:20)

`--streetshot` stands at the kerb of the first commercial block group, 60 m out
from its centre (BLOCK 104 + road 16, so the pavement edge), at 1.6 m eye height,
and saves two frames: `along` (looking down the street) and `facing` (six metres
off the wall). Use it as the before/after frame for anything at street level.

Caveat from the first run: the block picked by group name (`com_-1_1`) renders
buildings with residential balconies, so pick the block by district from the lot
grid (`city.district_of(i, j) == "com"` and `city.lot_center`) instead of by
group name, before judging shopfront work.

Correction to the first `--streetshot` run: traffic and pedestrians live around
the player, so with the player left at spawn the street read empty. The probe now
puts the player on the kerb too (draws 430 -> 589, prims 567k -> 771k). With the
player there the street still shows one pedestrian and no cars in that view, but
that is a much smaller claim than "empty street" and needs a proper look at where
traffic is spawned before calling it a defect.

### Why a shopfront built in `_mass` never appears (Dec 22, 01:36, proven)

Instrumented `_commit` with MASSDBG: the band IS built — `com_-1_1|shopfront@0`
comes out with 54 vertices — but every `_mass` mesh whose key carries a group
prefix goes into the `Far_<grp>` node, and that node is hidden the moment the
coarse or kit version of the block is showing. So a shopfront added in `_mass`
is invisible at any distance where the player actually is. Two other things
learned the hard way:

- `if h > gh + 6.0` (h > 10.2) skipped every commercial block: commercial
  buildings are exactly three storeys, 10.2 m. Any street-level work in `_mass`
  has to use `h > gh + 1.5` or the branch never runs.
- Which version is on screen at 40-80 m is the coarse kit version
  (`_build_coarse`), not `_mass` and not the kit. That is where shopfronts
  belong, together with `_shopfront` in the near kit.

`_mass` work reverted again. The `--streetshot` probe (com lot by district, kerb
camera, waits for the kit) is the frame to judge this on.

### Still not found: which node owns the street-level wall (Dec 22, 01:37)

State of the evidence, so the next pass does not repeat any of it:
- `COARSE groups=12` at load, so coarse versions do exist and their Far nodes are
  hidden.
- shopfront quads added in `_build_coarse` (front face, ground floor) changed
  nothing on the kerb camera.
- shopfront boxes added in `_mass` never appear because their mesh goes into the
  hidden Far node (proven with MASSDBG: `com_-1_1|shopfront@0` is built).
- hiding the merged `M_facade*` meshes drops 361k of 717k primitives, so a large
  part of the frame is those boxes, yet neither builder edit moved a pixel.

Next step must be a same-frame A/B on one camera, hiding one node type at a time
and diffing the pixels, not the primitive counter: (1) merged M_facade meshes,
(2) every `lod_coarse` node, (3) every `lod_kit` node, (4) every `Far_*` node.
Whichever hides the wall is the one to edit. Both attempted changes are reverted.

### Map mission card sized to its text (Dec 22, 01:47)

The card under the legend spanned the whole right column, so a short mission left
a wide empty box beside it. It now measures its title, objective and description,
draws only that wide, and the description wraps inside the card. The width is
computed BEFORE the height, because the height is the wrapped height: measuring
against the full column and then drawing into a narrower card overflows the
bottom. Verified with `--mapshot` at 1600x720.

### Gang places, state at 01:47 Dec 22

Built and dressed: vipers (one-building base: empty garage, bar, mezzanine, wide
bay), marchetti (dressed den: tables, chairs, leader, mirror, wine rack,
chalkboard), scrap (yard, walls, room). That is three of the four in the Gang
Places design (الأفاعي, ماركيتي, ملوك الحديد, الكلاب).

Missing: the fourth gang's place, and whatever interior work the three have left
(marchetti's side elevation and door frame are still on the open list in the top
of this file). A new gang place is a multi-hour build, not something to start in
the last ten minutes of a run: next run should take marchetti's two open items
first (they are small and already diagnosed), then plan the fourth place.

## 0.51 (code 46) - health + hospital + facade work

`https://gofile.io/d/5KEuKDAd` - 98,893,740 bytes, md5 920bff3671ad81cf62513a08da1df96d
(gofile's own report matches both). Version 0.51 / code 46, cert 5c065d15, same key
as 0.50 so it installs over it. Both ABIs real ELF (arm64 68 MB, armv7 72 MB),
zipalign clean, four permissions, updater class present, boot clean at 10188 ms.
Carries: the health system and the hospital, the window sills and shop glass,
the 30 Hz / two-step physics cap, and the perf-panel fix that was overriding it.
Held for him; not sent.

## Standing requirement: partial updates (recorded Dec 30, not started)

His words: «بس خد بالك في سيتي درايف احفظ عشان لما نكمل شغل عليها تكون بتحديث جزئي»
Then: «لا احفظ بس وقتها اشتغل» - record it, do not build it now. It applies the
moment we next work on City Drive.

What it means: the next build installs once as a normal full update; after that an
update downloads only what changed, not the whole APK.

Measured on the 0.50 APK (98,881,084 bytes) so nobody has to measure it again:
- engine libs 48.0 MB compressed (armeabi-v7a 24.7, arm64 23.3) - this is the floor
  inside every APK and can never arrive as a content update
- assets 44.0 MB compressed: megakit 9.8, tex 7.8, models 5.6, weapons 1.3, other 19.4
- classes.dex 1.7 MB, res + signature ~0.5 MB
- a full-project PCK exported from the Android preset is 124.3 MB uncompressed, so
  packs must be built per category and compressed, never as one whole-project pack

Mechanism verified on the box, not assumed: ProjectSettings.load_resource_pack(path,
true) overrides a res:// file at runtime. Probe: baseline file read "from-baseline",
after mounting a pack with the same path it read "from-pack", ok=true. Same API is
what Android uses; the phone-side parts (download to user://, mount in the first
autoload before any scene loads) still need one device run.

Limits to state honestly when we do it:
- an autoload script cannot be replaced by a pack, because autoloads load before any
  of our code can mount anything; code changes to those still need the APK
- the baseline stays inside the APK and packs override it, so first install does not
  grow and a failed download just plays the baseline
- packs need a public host that does not expire and does not sleep; the Render free
  instance sleeps, so it cannot be the content host (GitHub Releases on a public repo
  is the candidate, still waiting on his OK for a public releases repo)

## Performance: where the triangles are (measured Dec 30, 0.51)

Probe: `--primowner` (scripts/main.gd, commit 0a75b94). It sums triangles per surface
by owner, counts each node once, and multiplies a multimesh by its instance count.
Run: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 -- --primowner`

Numbers, standing on the main street at 1280x720:
- 1,996,118 triangles in visible nodes; 928,599 primitives drawn that frame in 481 draw calls
- multimeshes under the root: 1,297,485 tris over 3,978 instances, in 186 nodes, average
  21 instances per node - so the multimeshes are ALREADY tiled small. There is no
  city-wide multimesh, and tiling them buys nothing.
- single meshes under the root (the vehicles): 621,738 tris over 438 meshes
- people and traffic: 389,859; places: 270,860; merged street kit: about 150,000;
  shadow casters: 50,016
- the coarse far tier for the whole city is 15,776 triangles. The far city is not a cost.

Car models, per instance: minivan 4,862 (surfaces 2,602 + 785 + 560 + 451 + 420 + 32 + 12),
sedan 3,380, ambulance 2,652, taxi 2,611, estate 1,956, delivery van 1,817. Every car also
carries a 480-triangle surface, most likely its wheels. There is no lod0/lod1 in the
project; flat_*_lod2.res is the only version and it has been flattened, which discards
the engine's own detail levels.

CONCLUSION: the cost is the car geometry, not the submission. The next move is a real
decimation pass on the glb sources - gltf-transform with the meshoptimizer simplifier
(free, runs from node, quality target instead of a collapse) - as a build-time step, then
swap the parked and background cars to the decimated models. Do not collapse a car to a
box: he walks past these at five metres and notices.

Also learned: a distance-band sum of triangles is meaningless in this project, because a
multimesh is one mesh with one bounding box. Two earlier plans were built on that mistake.

ALTERNATIVE TO DECIMATION, for the same session: 3DTexel, https://3dtexel.com/developers/#public-api
Free CC0 PBR materials, HDRIs, decals and 3D models for games. Listed in public-apis under
Art & Design; reported as no auth, CORS allowed, and the page was opened and confirmed on
29 December. Not verified by me - I have not called it. It matters because Sketchfab is the
usual source, his free account caps at about twenty downloads a day, and our Google sign-in
was rejected there, so he has to fetch models himself.

Why it could beat decimation: if a parked car can be rebuilt from CC0 parts with fewer
triangles than a simplifier would leave while keeping the shape, that is the better route
and it is free. Judge both on the same 5 m / 15 m / 30 m frames before choosing.

## Rule: four checks before any APK goes to him

He has hit "the build you sent does not work" four times in one week across three apps,
every one of them catchable before sending. `tools/verify_apk.sh <apk> <min_version_code>
[permissions...]` runs the four checks on the file about to be uploaded and exits non-zero
on any failure:

1. the content tree is not empty (assets entries > 0, and .godot/assets/scripts present)
2. the shipped manifest parses, and declares every permission the feature needs
3. versionCode is above what he already has, and both armeabi-v7a and arm64-v8a are
   present as real ELF libraries
4. the resource table parses, every res/*.xml parses, and the launcher icon and app theme
   referenced by the manifest resolve in the resource table by id

Verified both ways: 0.51 passes all four, and each check fails correctly when it should
(min versionCode equal, a permission that is not declared, a file that is not an APK).

For anything delivered through an in-app updater, run it on the uploaded artifact, not
the local file, because that is what his phone downloads. Never ship on a warning.
