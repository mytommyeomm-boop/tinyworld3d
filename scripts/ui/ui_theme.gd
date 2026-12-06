class_name UiTheme
extends RefCounted
## Dark charcoal theme with orange + cyan accents. All styling is generated in code.

const BG := Color(0.106, 0.114, 0.125)
const PANEL := Color(0.157, 0.169, 0.188)
const PANEL_LIGHT := Color(0.22, 0.235, 0.26)
const ORANGE := Color(1.0, 0.541, 0.122)
const CYAN := Color(0.133, 0.827, 0.933)
const WHITE := Color(0.96, 0.97, 0.98)


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 4,
        pad: int = 10) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(bw)
    s.set_corner_radius_all(radius)
    s.content_margin_left = pad
    s.content_margin_right = pad
    s.content_margin_top = 6
    s.content_margin_bottom = 6
    return s


static func _dot(radius: int, col: Color) -> ImageTexture:
    var size := radius * 2
    var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
    for y in size:
        for x in size:
            var d := Vector2(x + 0.5 - radius, y + 0.5 - radius).length()
            img.set_pixel(x, y, col if d <= radius else Color(0, 0, 0, 0))
    return ImageTexture.create_from_image(img)


static func build() -> Theme:
    var t := Theme.new()
    t.default_font_size = 22
    _button_styles_on_theme(t, 10)
    t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
        t.set_color(c, "Button", WHITE)
    t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.4))
    t.set_color("font_color", "Label", WHITE)
    t.set_stylebox("panel", "PanelContainer", box(Color(PANEL.r, PANEL.g, PANEL.b, 0.95), Color(1, 1, 1, 0.1), 2, 8, 12))
    t.set_stylebox("normal", "LineEdit", box(BG, CYAN, 2, 4, 10))
    t.set_stylebox("focus", "LineEdit", box(BG, ORANGE, 2, 4, 10))
    t.set_color("font_color", "LineEdit", WHITE)
    t.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.4))
    t.set_constant("separation", "HBoxContainer", 8)
    t.set_constant("separation", "VBoxContainer", 8)
    t.set_constant("h_separation", "GridContainer", 8)
    t.set_constant("v_separation", "GridContainer", 8)
    var sl := box(BG, Color(1, 1, 1, 0.15), 1, 4, 0)
    sl.content_margin_top = 6
    sl.content_margin_bottom = 6
    t.set_stylebox("slider", "HSlider", sl)
    t.set_stylebox("grabber_area", "HSlider", box(CYAN, Color(0, 0, 0, 0), 0, 4, 0))
    t.set_stylebox("grabber_area_highlight", "HSlider", box(CYAN.lightened(0.2), Color(0, 0, 0, 0), 0, 4, 0))
    var dot := _dot(16, ORANGE)
    t.set_icon("grabber", "HSlider", dot)
    t.set_icon("grabber_highlight", "HSlider", dot)
    t.set_icon("grabber_disabled", "HSlider", dot)
    return t


static func _button_styles_on_theme(t: Theme, pad: int) -> void:
    t.set_stylebox("normal", "Button", box(PANEL_LIGHT, Color(1, 1, 1, 0.12), 2, 4, pad))
    t.set_stylebox("hover", "Button", box(Color(0.27, 0.29, 0.32), CYAN, 2, 4, pad))
    t.set_stylebox("pressed", "Button", box(ORANGE.darkened(0.2), ORANGE, 2, 4, pad))
    t.set_stylebox("hover_pressed", "Button", box(ORANGE.darkened(0.1), ORANGE, 2, 4, pad))
    t.set_stylebox("disabled", "Button", box(PANEL, Color(1, 1, 1, 0.05), 2, 4, pad))


static func _override_styles(b: Button, normal: StyleBox, hover: StyleBox, pressed: StyleBox) -> void:
    b.add_theme_stylebox_override("normal", normal)
    b.add_theme_stylebox_override("hover", hover)
    b.add_theme_stylebox_override("pressed", pressed)
    b.add_theme_stylebox_override("hover_pressed", pressed)


static func button(text: String, small: bool = false) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(0, 52 if small else 58)
    if small:
        b.add_theme_font_size_override("font_size", 17)
        _override_styles(b,
            box(PANEL_LIGHT, Color(1, 1, 1, 0.12), 2, 4, 6),
            box(Color(0.27, 0.29, 0.32), CYAN, 2, 4, 6),
            box(ORANGE.darkened(0.2), ORANGE, 2, 4, 6))
    return b


static func item_button(text: String, accent: Color) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(136, 64)
    b.add_theme_font_size_override("font_size", 18)
    b.clip_text = true
    _override_styles(b,
        box(PANEL_LIGHT, accent, 3, 4, 8),
        box(Color(0.27, 0.29, 0.32), CYAN, 3, 4, 8),
        box(ORANGE.darkened(0.2), ORANGE, 3, 4, 8))
    return b


static func menu_button(text: String, primary: bool) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.custom_minimum_size = Vector2(380, 84)
    b.add_theme_font_size_override("font_size", 34)
    var base := ORANGE.darkened(0.25) if primary else Color(0.13, 0.14, 0.16, 0.95)
    _override_styles(b,
        box(base, Color(0, 0, 0, 0), 0, 0, 24),
        box(ORANGE.darkened(0.1) if primary else Color(0.2, 0.22, 0.25), CYAN, 3, 0, 24),
        box(ORANGE, Color(0, 0, 0, 0), 0, 0, 24))
    return b
