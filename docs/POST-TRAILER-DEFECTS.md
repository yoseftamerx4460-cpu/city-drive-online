# Defects seen in the trailer footage, to fix after the trailer

Logged 15 Dec, after the launch-trailer capture. All three were seen in real
rendered frames during the shoot. None of them is fixed, and none of them was
touched while the trailer was being captured. Nothing here is authorized work
yet - each item is a change to the game and needs its own go-ahead.

Order below is the order they were noticed, not priority.

---

## 1. Showroom bay name-and-price labels sit inside tall vehicles

**What it looks like.** Pueblo 74, Tanner 72 and Graveler 84 each show a yellow
floating label above the car: the name, and the price under it (950, 1200).
The French delivery van shows no label at all, in any framing, in any take.

**Where.** `scripts/main.gd`, the showroom tag block after
`showroom.build(...)` (around line 6483).

```gdscript
var tag := Label3D.new()            # the name
...
tag.global_position = node2.global_position + Vector3(0.0, 2.02, 0.0)
var ptag := Label3D.new()           # the price
...
ptag.global_position = node2.global_position + Vector3(0.0, 1.52, 0.0)
```

**Why.** The offset is a fixed 2.02 m (name) and 1.52 m (price) above the bay
floor, which clears the roof of a low car. The van's box body is about 2.7 m
tall, so the labels end up inside the body and the van's own mesh hides them.
Label3D depth-tests by default, so they are occluded rather than drawn over.

Confirmed by measurement, not by eye: the van's orbit was re-shot twice with a
wider lens and a higher aim, and the labels still never appear in any frame,
while the labels of the two neighbouring bays come into frame at the edges of
the same shots. Frame scan for the label colour found zero label pixels on the
van in every sampled frame.

**Fix.** Put the label above the vehicle instead of at a fixed height: take the
bay car's model AABB top (`mesh.get_aabb()` transformed, or
`node2.get_aabb()` equivalent at build time) and place the name at
`top + 0.35` and the price at `top + 0.05`, with a small minimum so low cars
keep the height they have today. This is the same class of bug as the wheel
positions below: a fixed offset tuned on one body size applied to every body.

**Verify.** Walk the showroom with all four bay cars in frame; every bay shows
its name and price clear of the body.

---

## 2. The drawn wheels do not sit on the body's arches from the side

**What it looks like.** From a profile (side-on) view the car looks like it is
hovering: the drawn wheel sits off the arch, and in one frame a black disc
sits completely detached behind the rear arch. It does not show from behind
or from a rear three-quarter, which is why the trailer ended up with one
front-on shot and three rear angles and no profile.

Seen at 8.5 m with a wide, high lens as well as close in, so it is not a camera
artefact. It is the game.

**Where.** `scripts/car.gd`, `use_tevy_body()`, the wheel fit around lines
156-180.

```gdscript
var r: float = clampf(ab.size.y * 0.115, 0.26, 0.48)
var wy: float = -0.62 + r - 0.10
var zf: float = -(hl - ab.size.z * 0.17)
var zr: float =  hl - ab.size.z * 0.17
var xs: float = maxf(0.2, hw - 0.20)
...
var s2: float = (r * 1.10) / Spec.CAR_WHEEL_RADIUS   # drawn 10% oversize
```

**Why.** The wheel centres come from the model's bounding box (a fixed 17%
inset from each end, and half-width minus 20 cm), not from where the model's
arches actually are. The drawn wheel is then scaled 10% larger than the
physics wheel so it covers the model's baked-in wheel. Where the baked wheel
and the drawn wheel do not coincide, the oversize disc shows: at the front it
pokes past the arch, at the rear the gap between them reads as a detached
disc. Every body that is not the sedan the numbers were tuned on is off by a
different amount.

**Fix direction.** Take the arch centres from the model where the asset has
them - `scripts/car_registry.gd` already carries a `wheel` node name per car
(`"wheel_0"` on the van) - and size the drawn wheel to the arch rather than to
a percentage of the physics radius. Where the model's own wheel is accurate,
hide the drawn one instead of covering it, the way long vehicles already do
(`ab.size.z <= 7.0` check, added for the bus).

**Verify.** A profile still of each car in the registry, drawn wheel centre and
radius against the arch, plus a profile frame from the game.

---

## 3. Trees read as big flat green blobs

**What it looks like.** From a low camera a street tree fills a large part of
the frame as one flat green mass with no shape or light in it. One dominated
the side-follow shot and had to be framed out.

**Where.** `scripts/city.gd`, `_gen_tree()` (line 1177) and `_trees()`
(line 1234), drawn as MultiMesh instances by `_tree_multimesh()` (line 1082).

**Why.** The canopy is four low-poly spheres (9 radial segments, 6 rings) at
0.28-0.55 x spread radius, each with one flat albedo colour from a two-colour
pair, roughness 0.92, shadows off on the MultiMesh, no variation in colour
between instances. The fat tree is 7.4 m tall with a canopy about 4.3 m across,
so at kerb height it is a large untextured surface, and a single flat colour on
a large surface with no shadow reads as a blob rather than a tree.

**Fix direction.** Cheap wins first: two or three leaf colours per instance
instead of one, darker undersides, canopy blobs with flat shading and a little
more vertex noise, and turning shadow casting back on for trees near the road
(costing draw calls, so measure). Bigger change: use a real tree model from the
asset kit instead of the generated spheres.

**Verify.** The same low kerb-height camera as the side-follow shot, before and
after frames.
