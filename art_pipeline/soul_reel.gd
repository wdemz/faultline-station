extends SceneTree
## Render 30 fps reference frames from the same atlas cells as Knight.gd.
var Knight
const DIR := "res://.godot/soul-reel/"
const BASE := Vector2i(116,148)
var stage := Image.create_empty(276,166,false,Image.FORMAT_RGBA8)
var count := 0
var sheets := []

func _initialize() -> void:
    _build.call_deferred()

func _build() -> void:
    Knight = load("res://scripts/player/Knight.gd")
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
    for tex in [Knight.IDLE_SHEET,Knight.STRIKE_SHEET,Knight.STANCE_SHEET]:
        sheets.append(tex.get_image())
    var pivot := BASE - Vector2i(0,66)
    for y in 166:
        for x in 276:
            var v := Vector2(Vector2i(x,y)-pivot)
            var d := v.length()
            var c := Color("121428").lerp(Color("414365"),maxf(0,1-d/136))
            if absf(d-57)<0.46 or absf(d-61)<0.45:
                c = Color("675463")
            if y>=148:
                c = Color("161429") if y>148 else Color("857068")
            if y==152 and x%19<14:
                c = Color("45374b")
            stage.set_pixel(x,y,c)
    for i in 60:
        var ray := Vector2.from_angle(i*TAU/60)
        for j in (6 if i%5==0 else 2):
            stage.set_pixelv(pivot+Vector2i((ray*(56-j)).round()),Color("ab8464" if i%5==0 else "68556a"))
    for i in 48: pose("idle",i/2)
    for i in 3: pose("start_run",i*2)
    for i in 36: pose("run",(6+i*2)%24)
    for i in 2: pose("brake",8+i*2)
    for i in 5: pose("idle",i/2)
    # Slow the five strokes to half speed so the contact frames are visible.
    for i in 5:
        var beats: int = Knight.Player.CHAIN_BEATS[i]
        var hit := ceili(0.49*beats)
        for j in beats:
            var cell := 15*j/hit if j<hit else 15+12*(j-hit)/(beats-hit)
            pose("draw_chain" if i==0 else "chain_"+str(i+1),cell)
    for i in 6: pose("sheathe",0)
    for i in 14: pose("sheathe",2*i)
    for i in 12: pose("guard",roundi(i*26.0/11))
    for i in 14: pose("parry",i*2)
    for i in 12: pose("guard",26-roundi(i*26.0/11))
    for i in 36: pose("bow",i*2/3)
    print(count," frames")
    quit()

func pose(clip:StringName, cell:int) -> void:
    var page := stage.duplicate() as Image
    var k := 0 if clip in Knight.ROWS else (1 if clip in Knight.STRIKES else 2)
    var row: int = [Knight.ROWS,Knight.STRIKES,Knight.STANCES][k].find(clip)
    var rect := Rect2i(cell*144,row*112,144,112) if k==0 else Rect2i(row*264,cell*150,264,150)
    var anchor := Vector2i(Knight.FOOT if k==0 else Knight.STRIKE_FOOT)
    page.blend_rect(sheets[k],rect,BASE-anchor)
    page.save_png(DIR+"%03d.png"%count)
    count+=1

