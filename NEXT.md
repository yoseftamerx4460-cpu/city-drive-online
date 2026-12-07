# Next pass (Marchetti)

Open, in order:

1. Office frame: the office behind the curtain (big table, neighbourhood map on
   the wall, safe at local (-5.5, 0.39, -4.5)) has no honest frame yet. Cameras
   keep landing on the neighbouring block. Fix: print the place origin and the
   room node's global transform at runtime, then convert local office
   coordinates with to_global() instead of guessing world positions.
2. Side-street face: the side elevation (green/gold band, lit window, service
   door) is built on both z faces of the shell. Same camera problem.
3. Door frame: mar_door is not square to the frontage, the building sits at the
   left edge.
4. Build: no Marchetti-only APK. One build carrying the dressed den and
   Marchetti, then checks (orientation / gl_compatibility / both ABIs /
   versionCode) and upload. Held Vipers build: https://gofile.io/d/DIYhN0Ym

Done and committed (do not redo): boards floor laid as geometry above the tile
(the floor texture falls back to grey tile in the --lowq gl_compatibility render
path, and a slab a few mm above the floor plane never draws), cloth tables with
skirts/hem/plates, chairs with legs and a pull-out, seated leader with hands to
the table, standing man's arms down, brown hair and skin on the gang rig, shirt
placket instead of the white chest patch, gold MARCHETTI board, banded window
light with silhouettes, aged mirror, wine rack, photographs, chalkboard, dark
ceiling, no shared yellow interior sign, floating kerb slab deleted.

Shot rig: `--marchettishot` writes /tmp/shots4/mar_*.png; the camera pose is
re-asserted before each capture because the player can drift after a teleport.
