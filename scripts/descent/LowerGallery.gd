extends Node2D
## The lower ring is a continuous building. Room art ends on the same sill,
## and the pavement has one vanishing line and tile phase through the wrap.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const ROOMS := preload("res://assets/descent/vistas/abyss.png")
const AISLES := preload("res://assets/descent/vistas/passages.png")
const CRYPT := preload("res://assets/descent/vistas/wells.png")
const PAVING := preload("res://assets/descent/ground/11.png")
const PAVING_SHADER := preload("res://scripts/descent/Paving.gdshader")
const SILL := Layout.FLOOR - 36
const LOOP := Layout.ABYSS_LOOP_PASSAGE_WIDTH
const END := Layout.ABYSS_ROOM_END
const WIDTH := Layout.ROOM_WIDTH
const GAP := Layout.PASSAGE_WIDTH
const STRIDE := Layout.ROOM_STRIDE


func _ready() -> void:
    position.y = Layout.CELLAR_TOP
    z_index = -8
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _build_bays()
    var paving := Sprite2D.new()
    paving.centered = false
    paving.texture = PAVING
    paving.position = Vector2(-LOOP, SILL)
    paving.scale = Vector2(END + 2 * LOOP, 360 - SILL) / PAVING.get_size()
    var stone := ShaderMaterial.new()
    stone.shader = PAVING_SHADER
    stone.set_shader_parameter("stone_art", PAVING)
    stone.set_shader_parameter("sand_art", preload("res://assets/descent/ground/10.png"))
    stone.set_shader_parameter("period", float(Layout.ABYSS_LOOP_LENGTH))
    stone.set_shader_parameter("arena", float(STRIDE + WIDTH / 2))
    stone.set_shader_parameter("altar", float(STRIDE * 2 + WIDTH / 2))
    paving.material = stone
    add_child(paving)


func _bay(x: float, width: float, atlas: Texture2D, cell: int, tint: Color) -> void:
    var half := atlas.get_size() * 0.5
    var tile := Rect2(Vector2(cell % 2, cell / 2) * half, half).grow(-5)
    var bay := Sprite2D.new()
    bay.name = "Bay%d" % int(x)
    bay.centered = false
    bay.texture = atlas
    bay.region_enabled = true
    bay.region_rect = tile
    bay.position.x = x
    bay.scale = Vector2(width,SILL)/tile.size
    bay.modulate = tint
    bay.show_behind_parent = true
    bay.set_meta(&"pcg_surface",true)
    add_child(bay)


func _skirting(x: float,width: float) -> void:
    # Stone skirting follows the back edge of the path, under the column feet.
    draw_rect(Rect2(x, SILL - 5, width, 5), Color("#241323"))
    draw_rect(Rect2(x, SILL - 5, width, 1), Color("#785049"))
    for joint in range(int(x) + 8, int(x + width), 32):
        draw_rect(Rect2(joint, SILL - 5, 1, 5), Color("#110e1c"))


func _build_bays() -> void:
    for x in [-LOOP, END]:
        _bay(x, LOOP, AISLES, 2, Color("#b697b5"))
    _bay(0, WIDTH, ROOMS, 0, Color("#cca9ae"))
    _bay(WIDTH, GAP, AISLES, 0, Color("#b08aa5"))
    _bay(STRIDE, WIDTH, ROOMS, 1, Color("#d0b5b6"))
    _bay(STRIDE + WIDTH, GAP, ROOMS, 3, Color("#c7afc0"))
    _bay(2 * STRIDE, WIDTH, ROOMS, 2, Color("#b697b4"))
    _bay(2 * STRIDE + WIDTH, GAP, AISLES, 1, Color("#a495b3"))
    _bay(Layout.ANATOMY_X, Layout.ANATOMY_WIDTH, CRYPT, 2, Color("#91778f"))


func _draw() -> void:
    for child in get_children():
        if child.get_meta(&"pcg_surface",false):
            _skirting(child.position.x,child.region_rect.size.x*child.scale.x)
