extends RefCounted
## All caps begin on the collision plane. Lower details are silhouettes only.
const SHEET = preload("res://assets/descent/details/moonstone.png")
const SPIRE := Rect2(36,160,1182,244)
const RUIN := Rect2(36,520,1182,196)
const QUAY := Rect2(40,839,1174,290)
const DARK := Color("#090d21")
const WALLS = preload("res://assets/descent/details/arcade_facades.png")
const SPANS = preload("res://assets/descent/details/bridge_spans.png")
const CHAPEL := Rect2(3,3,620,621)
const STORE := Rect2(631,3,620,621)
const PIPES := Rect2(3,630,620,620)
const SPRING := Rect2(631,630,620,620)
const VELVET := Rect2(42,216,1170,174)
const IVY := Rect2(39,528,1176,231)
const STEEL := Rect2(42,920,1170,239)
const DOOR = preload("res://assets/descent/details/stair_doorway.png")

## Keep the same scale of carving on a short ledge and a long floor.
## Crop shallow foundations from the top of the bay instead of squashing it.
static func facade(c: CanvasItem, area: Rect2, source: Rect2, tint := Color.WHITE, bays := 1) -> void:
    var width := area.size.x/bays
    var height := minf(area.size.y,roundf(width*1.42))
    var crop := source
    crop.size.y *= minf(1.0,height/width)
    c.draw_rect(area,DARK)
    for i in bays:
        var origin := area.position+Vector2(i*width,0)
        c.draw_texture_rect_region(WALLS,Rect2(origin,Vector2(width,height)),crop,tint)
        # Continue down into an unlit foundation, with no second walkable rim.
        var rest := area.size.y-height
        if rest>0:
            var low := Rect2(origin+Vector2(0,height),Vector2(width,rest))
            var inset := Rect2(source.position+Vector2(0,56),Vector2(source.size.x,564*minf(1,rest/width)))
            c.draw_texture_rect_region(WALLS,low,inset,tint.darkened(0.45))
    var a := area.position
    var b := area.end
    c.draw_polygon([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)],
        [Color(DARK,0),Color(DARK,0),Color(DARK,0.48),Color(DARK,0.48)])

static func span(c: CanvasItem, face: Rect2, region: Rect2, tint := Color.WHITE) -> void:
    c.draw_texture_rect_region(SPANS,Rect2(face.position+Vector2(0,3),face.size),region,Color(DARK,0.72))
    c.draw_texture_rect_region(SPANS,face,region,tint)

static func pier(c: CanvasItem, x: int, top: int, bottom: int, source: Rect2, tint: Color, width := 24) -> void:
    var shaft := Rect2(source.position+Vector2(10,27),Vector2(84,556))
    c.draw_texture_rect_region(WALLS,Rect2(x-width/2,top,width,bottom-top),shaft,tint)

static func arch(c: CanvasItem, foot: Vector2, tint: Color) -> void:
    c.draw_texture_rect_region(WALLS,Rect2(foot-Vector2(36,8),Vector2(72,8)),Rect2(6,4,610,64),tint.darkened(0.35))
    c.draw_texture_rect(DOOR,Rect2(foot-Vector2(43,121),Vector2(86,121)),false,tint)
    for i in 3:
        c.draw_rect(Rect2(foot-Vector2(16+4*i,12-4*i),Vector2(32+8*i,3)),Color("#39455b"))
        c.draw_rect(Rect2(foot-Vector2(16+4*i,12-4*i),Vector2(32+8*i,1)),Color(tint,0.5))

static func ledge(c: CanvasItem, deck: Rect2, light: Color, broken := false) -> void:
    var width := deck.size.x
    var height := clampf(roundf(width * 0.21),26,43)
    var face := Rect2(deck.position,Vector2(width,height))
    var region := RUIN if broken else SPIRE
    c.draw_texture_rect_region(SHEET,Rect2(face.position+Vector2(0,2),face.size),region,Color(DARK,0.74))
    c.draw_texture_rect_region(SHEET,face,region)
    rim(c,deck,light)

static func rim(c: CanvasItem, deck: Rect2, light: Color) -> void:
    var p := deck.position
    c.draw_rect(Rect2(p,Vector2(deck.size.x,1)),light)
    for x in [p.x,deck.end.x-3]:
        c.draw_rect(Rect2(x,p.y,3,4),light)
        c.draw_rect(Rect2(x,p.y,2,2),Color.WHITE)

static func masonry(c: CanvasItem, area: Rect2, light: Color) -> void:
    var count := maxi(1,roundi(area.size.x/264))
    var width := area.size.x/count
    var cap := Rect2(area.position,Vector2(width,area.size.y))
    for i in count:
        c.draw_texture_rect_region(SHEET,cap,QUAY)
        cap.position.x += width
    rim(c,area,light)

static func chain(c: CanvasItem, x: int, top: int, bottom: int, metal: Color) -> void:
    c.draw_rect(Rect2(x-2,top,4,bottom-top),DARK)
    for y in range(bottom-8,top-1,-8):
        c.draw_rect(Rect2(x-2,y,5,6),metal,false,1)
        c.draw_rect(Rect2(x,y+4,1,5),metal.lightened(0.25))
    c.draw_rect(Rect2(x-5,bottom-5,10,5),DARK)
    c.draw_rect(Rect2(x-4,bottom-4,8,4),metal)
    c.draw_rect(Rect2(x-2,bottom-3,4,3),DARK)
