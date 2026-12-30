class_name NxUI
## Piezas de interfaz compartidas.

static func box(c: Color, border := Color(0, 0, 0, 0), pad := 14.0, w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.border_color = border; s.set_border_width_all(w if border.a > 0 else 0); s.set_corner_radius_all(3); s.content_margin_left = pad; s.content_margin_right = pad; s.content_margin_top = pad * .55; s.content_margin_bottom = pad * .55; return s

static func button(parent: Node, text: String, cb: Callable, size := 18, left := true) -> Button:
	var b := Button.new(); b.text = text; b.alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER; b.add_theme_font_size_override("font_size", size); b.add_theme_color_override("font_color", Color("dfe9ea")); b.add_theme_color_override("font_hover_color", Color("ffffff")); b.add_theme_color_override("font_disabled_color", Color("7d9096"))
	b.add_theme_stylebox_override("normal", box(Color(.04, .09, .11, .72))); b.add_theme_stylebox_override("hover", box(Color(.08, .2, .22, .92))); b.add_theme_stylebox_override("pressed", box(Color(.1, .3, .31, .95))); b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), Color("55e9df"), 14, 2)); b.add_theme_stylebox_override("disabled", box(Color(.03, .06, .07, .6)))
	b.pressed.connect(cb); parent.add_child(b); return b

static func wrap(l: Label, w: float) -> Label: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; return l
