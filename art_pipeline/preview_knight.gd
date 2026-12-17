extends SceneTree
## Run with a rendering driver after importing the atlases. No player or save is loaded.
var Knight
const Ballerina = preload("res://scripts/descent/TreasuryBallerina.gd")
const Score = preload("res://scripts/descent/TreasuryCanonScore.gd")
const Layout = preload("res://scripts/descent/DescentLayout.gd")
var Canon
const OUT := "res://art_pipeline/previews/knight-"
const SWING := [0, 5, 10, 13, 15, 18, 22, 26]
const STEP := [0, 3, 6, 9, 12, 15, 18, 23]
const REACH := [0, 1, 2, 3, 4, 5, 6, 7]
var board := SubViewport.new()


func _initialize() -> void:
    _run.call_deferred()


func _run() -> void:
    Knight = load("res://scripts/player/Knight.gd")
    Canon = load("res://scripts/descent/TreasuryCanon.gd")
    root.add_child(board)
    board.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    await _page("force", 256, 163, {
        "attack": SWING, "rising_cut": SWING, "thrust": SWING, "bell": SWING,
        "hammer": STEP, "interact": STEP, "hurt": [0, 3, 6, 9, 13, 16, 19, 23]})
    await _page("grips", 155, 126, {
        "climb": REACH, "ascent": [8, 10, 12, 14, 16, 18, 20, 22],
        "release": [0, 1, 2, 3, 4, 5, 6, 7], "wall": REACH,
        "traverse": STEP, "lever": STEP, "vault": [0, 2, 5, 7, 11, 14, 18, 23]})
    await _page("duet", 205, 142, {
        "offer": STEP, "glide": STEP, "lead": STEP, "twirl": STEP, "sway": STEP})
    await _page("stride", 155, 126, {
        "idle": STEP, "run": STEP, "jump": STEP, "double_jump": STEP,
        "swing": STEP, "mantle": STEP, "dash": STEP})
    await _page("swordplay", 256, 163, {
        "air_attack": SWING, "chain_1": SWING, "chain_2": SWING, "chain_3": SWING,
        "chain_4": SWING, "chain_5": SWING, "charge": SWING, "guard": SWING, "parry": SWING})
    await _contrast()
    quit()


func _page(title: String, width: int, height: int, rows: Dictionary) -> void:
    board.size = Vector2i(width * 8 + 112, height * rows.size())
    var page := Node2D.new()
    board.add_child(page)
    var y := 0
    for clip: String in rows:
        var panel := ColorRect.new()
        panel.color = Color("#30404c") if y % (height * 2) == 0 else Color("#25343f")
        panel.position.y = y
        panel.size = Vector2(board.size.x, height)
        panel.z_index = -6
        page.add_child(panel)
        var label := Label.new()
        label.text = clip
        label.position = Vector2(12, y + height / 2.0 - 10)
        label.modulate = Color("#eed7a6")
        page.add_child(label)
        var x := 112
        for n: int in rows[clip]:
            var action := clip
            if clip == "ascent":
                action = "climb"
            elif clip == "release":
                action = ["climb", "jump", "fall", "land", "land", "land", "land", "idle"][n]
                n = [6, 3, 15, 1, 6, 11, 18, 0][n]
            var sprite := Sprite2D.new()
            page.add_child(sprite)
            sprite.position = Vector2(x + (110 if width == 256 else 81), y + height - 10)
            _set_frame(sprite, action, n)
            if title == "duet":
                var dancer := Ballerina.new()
                page.add_child(dancer)
                dancer.scale = Vector2.ONE * Canon.DANCER_SCALE
                var dance := dancer.duet
                dance.begin(8 * Score.BEAT_SECONDS, 0)
                var beat: float = {"offer": 0, "glide": 1, "lead": 2, "twirl": 3, "sway": 5}[clip]
                dance.sample((beat + (2 if clip == "sway" else 1) * n / 23.0) / 8.0)
                dancer.position = sprite.position + Vector2.RIGHT * dance.spacing()
                dance.glove = sprite.to_global(dance.glove_offset())
                dancer.animate(Ballerina.Pose.DUET, -1.0, 0.0, false, 0.0)
            x += width
        y += height
    await RenderingServer.frame_post_draw
    var result := board.get_texture().get_image().save_png(OUT + title + ".png")
    print(title, "  ", error_string(result))
    page.queue_free()
    await process_frame


func _set_frame(sprite: Sprite2D, clip: String, n: int) -> void:
    if clip in Knight.STRIKES:
        Knight.configure_sprite(sprite, Knight.STRIKE_SHEET)
        sprite.frame_coords = Vector2i(Knight.STRIKES.find(clip), n)
    elif clip in Knight.STANCES:
        Knight.configure_sprite(sprite, Knight.STANCE_SHEET)
        sprite.frame_coords = Vector2i(Knight.STANCES.find(clip), n)
    else:
        Knight.configure_sprite(sprite)
        sprite.frame_coords = Vector2i(n, Knight.ROWS.find(clip))


# Two native 640×360 crops with the same five poses and in-game shader.
func _contrast() -> void:
    board.size = Vector2i(640, 720)
    var page := Node2D.new()
    board.add_child(page)
    for row in 2:
        var room: String = ["01", "10"][row]
        var background := Sprite2D.new()
        background.texture = load("res://assets/descent/parallax/%s/far.png" % room)
        background.region_enabled = true
        background.region_rect = Rect2(192, 80, 640, 360)
        background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        background.position = Vector2(320, 360 * row + 180)
        page.add_child(background)
        var floor_y := 360 * row + (315 if row == 0 else 290)
        for pose in [["idle", 0, 64], ["run", 8, 171], ["double_jump", 13, 286],
                ["guard", 26, 388], ["chain_3", 15, 500]]:
            var sprite := Sprite2D.new()
            var clip: String = pose[0]
            var light := ShaderMaterial.new()
            light.shader = preload("res://scripts/player/KnightLight.gdshader")
            light.set_shader_parameter("bounce", Layout.PALETTE["heaven" if row == 0 else "abyss"])
            sprite.material = light
            sprite.position = Vector2(pose[2], floor_y - (60 if clip == "double_jump" else 0))
            _set_frame(sprite, clip, pose[1])
            page.add_child(sprite)
    await RenderingServer.frame_post_draw
    var result := board.get_texture().get_image().save_png(OUT + "contrast.png")
    print("contrast  ", error_string(result))
    page.queue_free()
