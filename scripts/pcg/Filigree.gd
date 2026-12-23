extends Node2D
## Tiny pixel ornaments. Drawn in world space, with no collision or gameplay RNG.
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Recipe = preload("res://scripts/pcg/RoomRecipe.gd")
var kind := 0
var ink := Color.WHITE
var phase := 0.0
const INK := Color("#13192a")
const BRASS := Color("#c28850")
const WOOD := Color("#6e4031")

func configure(slot: int, recipe: Dictionary) -> void:
    kind = int(recipe.kind)
    ink = Recipe.COLORS[int(recipe.color)]
    phase = fposmod(slot*2.4,TAU)
    scale = Vector2.ONE * recipe.size * 0.01 * (0.65 + 0.35*cos(phase))
    rotation = sin(phase)*0.6
    if kind >= 5:
        scale = Vector2.ONE * recipe.size * 0.01
        rotation = 0.0
    modulate = Color(Color.WHITE,recipe.alpha * 0.01)
    queue_redraw()

func _draw() -> void:
    var tip := ink.lerp(Color.WHITE,0.65)
    for i in range(4,0,-1):
        draw_circle(Vector2.ZERO,i*3,Color(ink,0.043))
    match kind:
        0:
            Style.gem(self,Vector2.ZERO,1.8,ink,3.6)
            Style.gem(self,Vector2.ZERO,1.4,tip,1.8)
            draw_line(Vector2(-5,0),Vector2(5,0),ink)
        1:
            draw_colored_polygon(PackedVector2Array([Vector2(-3,4),Vector2(-3,-2),Vector2(3,-7),
                Vector2(3,-2),Vector2(1,0),Vector2(3,-1),Vector2(1,3)]),ink)
            draw_line(Vector2(-5,7),Vector2(2,-5),tip)
        2:
            for i in 8:
                var ray := Vector2.from_angle(i*PI/4)
                draw_line(ray*4,ray*6,ink,2)
            draw_arc(Vector2.ZERO,4,0,TAU,16,ink,1.5)
            draw_circle(Vector2.ZERO,1.5,tip)
        3:
            Style.gem(self,Vector2.ZERO,3.5,ink,2.2)
            draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(3,0),Vector2(0,2)]),tip)
            Style.gem(self,Vector2(-6,4),1.3,ink,2)
        4:
            for i in 5:
                var ray := Vector2.from_angle(i*TAU/5)
                draw_circle(ray*3,2.3,ink)
            draw_circle(Vector2.ZERO,1.6,tip)
        5:
            draw_arc(Vector2(0,-10),3,0,TAU,12,BRASS,1.5)
            draw_rect(Rect2(-6,-7,12,16),INK)
            draw_rect(Rect2(-4,-6,8,13),ink.darkened(0.38))
            draw_rect(Rect2(-3,-5,6,11),ink)
            Style.gem(self,Vector2(0,1),2,tip,2.2)
            for y in [-8,7]:
                draw_rect(Rect2(-7,y,14,2),WOOD)
                draw_rect(Rect2(-6,y,12,1),BRASS)
            draw_rect(Rect2(-3,9,6,2),BRASS)
            Style.gem(self,Vector2(0,12),1.5,ink,1.6)
        6:
            for i in 6:
                var p := Vector2(roundf(sin(phase+i)*3),-13+i*5)
                var side := 1 if i%2==0 else -1
                var stem := Vector2(roundf(sin(phase+i+1)*3),p.y+5)
                draw_line(p,stem,Color("#214d46"),2)
                var leaf := p+Vector2(7*side,6)
                draw_colored_polygon(PackedVector2Array([p,p+Vector2(5*side,0),
                    leaf,p+Vector2(0,4)]),Color("#478464"))
                draw_line(p,leaf,ink)
                if i%3==0: draw_circle(p+Vector2(-3*side,2),2,tip)
        7:
            draw_rect(Rect2(-10,0,20,11),INK)
            draw_circle(Vector2.ZERO,10,INK)
            draw_circle(Vector2.ZERO,9,BRASS)
            draw_circle(Vector2.ZERO,8,WOOD)
            draw_circle(Vector2.ZERO,7,ink)
            for i in 12:
                var ray := Vector2.from_angle(i*PI/6)
                draw_line(ray*5,ray*7,WOOD)
            draw_line(Vector2.ZERO,Vector2(-3,-2),INK,1.5)
            draw_line(Vector2.ZERO,Vector2(2,-5),INK,1.5)
            draw_circle(Vector2.ZERO,1.5,tip)
            draw_rect(Rect2(-12,10,24,3),WOOD)
            draw_rect(Rect2(-11,10,22,1),BRASS)
    if kind>=5: return
    for i in 3:
        var p := Vector2.from_angle(phase+i*2.2)*(8+i*3)
        draw_rect(Rect2(p.round(),Vector2.ONE*1.5),tip)
