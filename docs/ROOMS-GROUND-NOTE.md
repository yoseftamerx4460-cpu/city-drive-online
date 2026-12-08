# Why the city ground shows inside a room

Measured 8 Dec, after the 5 cm raise test.

- The city asphalt is one box at y -0.06, height 0.1, so its top is -0.01. That is
  below every room floor (slab top 0.01), so the asphalt is not the culprit.
- The pale surfaces that cross room interiors are the block sidewalks
  (`scripts/city.gd` line 351, and the plaza slab at line 370): their tops sit
  around 0.22, well above a room floor. A sidewalk ring runs under the building
  the room stands in, so it crosses the room at an angle and reads as a pale plane
  with a hard diagonal edge.
- Raising the room floor 5 cm cleared the den (the sidewalk there is a little
  lower) and turned the garage floor pale (the sidewalk there wins at that
  height). The two are not at one offset, so no single raise fixes all rooms.

The fix: a room interior must never see the city ground. Give city.gd the room
rects before it builds and skip any sidewalk or plaza box whose XZ rect overlaps
one, the same way `in_frontage_keepout` keeps street furniture off a frontage.

## Tried and reverted: lifting the room node

Raising the whole room node by 0.28 m (floor, walls, furniture and NPCs together)
is the contained version of the fix, and it was reverted because the entry path
was not moved with it: `enter_instant` and the door dest still drop the player at
y 0.18-0.25, which is inside the raised floor. Anyone trying this again has to
move, in the same change: the room node y, both door `dest` y values, the inside
door spot y, and `enter_instant`'s player y.
