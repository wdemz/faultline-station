extends Control
## The portrait occupies the left side of the knight's pause overlay. Keep
## the existing menu nodes and focus order for saves and the chapter ending.
const ART := preload("res://assets/descent/player/knight_portrait.png")
const GOLD := Color("#e8c68d")
const BRASS := Color("#99734c")


func install(pause_menu: CanvasLayer) -> void:
    var overlay: Control = pause_menu.panel
    var center: CenterContainer = overlay.get_node("Center")
    var card: PanelContainer = center.get_node("Card")
    var menu: VBoxContainer = card.get_node("Menu")
    name = "KnightPortrait"
    mouse_filter = MOUSE_FILTER_IGNORE
    texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    var portrait := TextureRect.new()
    portrait.name = "Portrait"
    portrait.mouse_filter = MOUSE_FILTER_IGNORE
    portrait.texture = ART
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    var cloth := ShaderMaterial.new()
    cloth.shader = preload("res://scripts/ui/PortraitCloth.gdshader")
    portrait.material = cloth
    add_child(portrait)
    overlay.add_child(self)
    overlay.move_child(self, center.get_index())
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    center.anchor_left = 0.40
    center.offset_right = -16
    overlay.get_node("Shade").color = Color("#080c1aee")
    card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
    pause_menu.heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pause_menu.heading.add_theme_color_override("font_color", GOLD)
    pause_menu.message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pause_menu.message.add_theme_color_override("font_color", Color("#a6e7ee"))
    pause_menu.message.add_theme_font_size_override("font_size", 13)
    pause_menu.pause_hint = "J  普攻    U  五连    I  蓄力    L  格挡\n精准格挡后按 J 反击"

    var normal := StyleBoxFlat.new()
    normal.bg_color = Color("#171d30e6")
    normal.border_color = Color("#665543")
    normal.border_width_bottom = 1
    var active := normal.duplicate() as StyleBoxFlat
    active.bg_color = Color("#552338")
    active.border_color = GOLD
    active.border_width_top = 1
    var focus := active.duplicate() as StyleBoxFlat
    focus.draw_center = false
    focus.border_width_left = 3
    focus.border_width_right = 3
    for button in menu.get_children():
        if button is Button:
            button.add_theme_stylebox_override("normal", normal)
            button.add_theme_stylebox_override("disabled", normal)
            button.add_theme_stylebox_override("focus", focus)
            button.add_theme_stylebox_override("hover", active)
            button.add_theme_stylebox_override("pressed", active)
            button.add_theme_color_override("font_color", Color("#e6e1d6"))
            button.add_theme_color_override("font_focus_color", GOLD)


func _draw() -> void:
    # A brass dial from the belfry sits behind the plume and shoulders.
    var height := minf(size.y - 16, size.x * 0.60)
    var origin := Vector2(size.x * 0.23, size.y * 0.5).round()
    var pivot := origin - Vector2(0, height * 0.127)
    var radius := height * 0.315
    draw_circle(pivot, radius, Color("#232a40cc"))
    for r in [radius, radius - 6, radius - 18]:
        draw_arc(pivot, r, 0, TAU, 128, Color(BRASS, 0.67), 1.0, true)
    for i in 60:
        var ray := Vector2.from_angle(TAU * i / 60.0)
        var major := i % 5 == 0
        draw_line(pivot + ray * (radius - 7), pivot + ray * (radius - (17 if major else 10)),
            GOLD if major else BRASS, 1.0, true)
    var extent := Vector2(height * ART.get_width() / ART.get_height(), height).round()
    $Portrait.position = origin - extent * 0.5
    $Portrait.size = extent

