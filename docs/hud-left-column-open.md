# HUD left column: text paints left of its own control (open)

Symptom, in a real 1600x720 frame (xvfb, opengl3, --vipersshot --lowq --phone):
"كم/س", "على القدمين", "المرحلة 0.5 — الفصل الأول" paint starting at x=0 and are cut by
the screen edge. "الفلوس 250 ج" paints over the stats panel's top edge.

Ruled out:
- Not the canvas: content_scale_size (1280,720), aspect expand, factor 1.0, visible rect 1600x720.
- Not the layout: runtime dump of get_global_rect() shows _speed (40,22) 520x136,
  _unit (44,94), _mode (44,120), _stage (44,144), _money (44,194), panel (28,224) 236x128,
  lab_stamina..lab_stealth at x=38. All inside the screen.
- Not alignment: forcing HORIZONTAL_ALIGNMENT_LEFT and size 300 changed zero pixels.
- Not the safe area: _apply_safe_area only sets root offsets, and the safe area is full screen here.
- Not a duplicate HUD: only one HudScript instance is created (main.gd line 127).

Next: rebuild the left column as one Control that draws its own text with draw_string
(explicit pixel positions, no Control layout), and measure painted pixel bounds from the
captured frame rather than trusting rects. Then move the stats panel below the column.
