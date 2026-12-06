extends CanvasLayer


signal closed
signal changed

var player: Node3D
var _font: Font

const SLOTS: = ["skin", "jacket", "jeans", "shoe", "hair"]
const PALETTES: = {
	"skin": ["c29470ff", "a9765aff", "8a5a3eff", "6e4530ff", "e0b090ff"], 
	"jacket": ["1a476cff", "8c2f39ff", "2f6b3aff", "5a3a8cff", "c9a227ff", "22262aff", "d45d2aff", "f0f0f0ff"], 
	"jeans": ["29334cff", "1c1e22ff", "4a5462ff", "6b4a2fff", "2f4f4fff", "808080ff"], 
	"shoe": ["e0e0dcff", "1c1c1cff", "8c2f39ff", "2f4f8cff", "c9a227ff"], 
	"hair": ["0f0d0cff", "3a2415ff", "6e4a23ff", "8a8a8aff"], 
}

var _idx: = {}
var _chips: = {}

func _ready() -> void :
	layer = 6
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	visible = false
	for s in SLOTS:
		_idx[s] = 0
	var root: = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg: = ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var panel: = PanelContainer.new()
	panel.position = Vector2(330, 120)
	panel.custom_minimum_size = Vector2(620, 480)
	root.add_child(panel)
	var vb: = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	panel.add_child(vb)
	var title: = Label.new()
	title.text = Locale.t("look_title")
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.layout_direction = Control.LAYOUT_DIRECTION_RTL
	vb.add_child(title)
	for s in SLOTS:
		vb.add_child(_row(s))
	var close_btn: = Button.new()
	close_btn.text = Locale.t("look_done")
	close_btn.add_theme_font_override("font", _font)
	close_btn.add_theme_font_size_override("font_size", 28)
	close_btn.custom_minimum_size = Vector2(220, 60)
	close_btn.pressed.connect( func() -> void :
		visible = false
		closed.emit())
	var cc: = CenterContainer.new()
	cc.add_child(close_btn)
	vb.add_child(cc)

func _row(slot: String) -> HBoxContainer:
	var hb: = HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 24)
	hb.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var name_l: = Label.new()
	name_l.text = Locale.t("look_" + slot)
	name_l.add_theme_font_override("font", _font)
	name_l.add_theme_font_size_override("font_size", 26)
	name_l.custom_minimum_size = Vector2(150, 50)
	hb.add_child(name_l)
	var prev: = Button.new()
	prev.text = "◀"
	prev.add_theme_font_size_override("font_size", 26)
	prev.custom_minimum_size = Vector2(60, 50)
	prev.pressed.connect( func() -> void : _cycle(slot, -1))
	hb.add_child(prev)
	var chip: = ColorRect.new()
	chip.custom_minimum_size = Vector2(90, 44)
	hb.add_child(chip)
	_chips[slot] = chip
	var next: = Button.new()
	next.text = "▶"
	next.add_theme_font_size_override("font_size", 26)
	next.custom_minimum_size = Vector2(60, 50)
	next.pressed.connect( func() -> void : _cycle(slot, 1))
	hb.add_child(next)
	return hb

func open() -> void :

	var look: Dictionary = Story.saved.get("look", {})
	for s in SLOTS:
		var cur: = str(look.get(s, PALETTES[s][0]))
		var i: int = (PALETTES[s] as Array).find(cur)
		_idx[s] = maxi(i, 0)
		(_chips[s] as ColorRect).color = Color.html(PALETTES[s][_idx[s]])
	visible = true

func _cycle(slot: String, dir: int) -> void :
	var n: int = (PALETTES[slot] as Array).size()
	_idx[slot] = posmod(int(_idx[slot]) + dir, n)
	(_chips[slot] as ColorRect).color = Color.html(PALETTES[slot][_idx[slot]])
	_apply()

func _apply() -> void :
	var look: = {}
	for s in SLOTS:
		look[s] = PALETTES[s][_idx[s]]
	if player != null and player.rig != null:
		player.rig.set_look(look)
		player.rig.pose_stand()
	Story.saved["look"] = look
	changed.emit()
