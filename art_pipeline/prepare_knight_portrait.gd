extends SceneTree
## Offline palette pass for the existing 640×360 pause layout. At 230×344
## the texture occupies whole pixels, including the center of its dial.
const SOURCE := "res://art_pipeline/knight_source/soul.png"
const OUT := "res://assets/descent/player/knight_portrait.png"
const RAMPS := [
    "0e0a12", "1c141f", "2a1e29", "392831", "52383b", "735047", "90665a",
    "272334", "343040", "444052", "554f60", "655e6b", "817684", "92858a",
    "ac9992", "c5afa0", "d6bfad", "e8cfb9", "f3dfc0", "fff8df",
    "351326", "531b26", "6a222b", "812b30", "a63a37", "bb4c3c", "da6043",
    "61352c", "814637", "a45b3e", "b57a44", "cc9053", "edb766", "ffde9c",
    "a7664c", "c17752", "dc9063", "f4ad72", "ffc799",
    "0d4856", "127383", "33b7bf", "21e5ed", "d8ffff",
    "16162f", "23213f", "302952", "493f6a", "756a93", "a097c1", "dcd8ee",
    "e5ac87", "ffe1bf", "bc2543", "ec4752", "06445c", "059caa", "53ffe9"
]


func _initialize() -> void:
    var art := Image.load_from_file(SOURCE)
    if art == null or not art.detect_alpha():
        push_error("Expected a transparent knight portrait")
        quit(1)
        return
    var palette: Array[Color] = []
    for value in RAMPS:
        palette.append(Color(value))
    art.convert(Image.FORMAT_RGBA8)
    art.resize(230, 344, Image.INTERPOLATE_LANCZOS)
    for y in art.get_height():
        for x in art.get_width():
            var pixel := art.get_pixel(x, y)
            if pixel.a < 0.5:
                art.set_pixel(x, y, Color.TRANSPARENT)
                continue
            var best := INF
            var nearest := Color.BLACK
            for swatch in palette:
                var delta := swatch - pixel
                var distance := delta.r * delta.r + delta.g * delta.g + delta.b * delta.b
                if distance < best:
                    nearest = swatch
                    best = distance
            art.set_pixel(x, y, nearest)
    var error := art.save_png(OUT)
    print("portrait  ", error_string(error), "  ", art.get_size(), "  ", palette.size(), " colors")
    quit(error)
