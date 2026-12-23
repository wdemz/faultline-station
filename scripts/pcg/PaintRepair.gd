extends RefCounted
## Make a pixel mask at the source resolution, independent of viewport size and zoom.
## The source art is immutable. Each edit is computed once, never during a drag.
static func split(source: Image, outline: PackedVector2Array, fill: Variant) -> Dictionary:
    var bounds := Rect2(outline[0],Vector2.ZERO)
    for p in outline: bounds = bounds.expand(p)
    var box := Rect2i(Vector2i(bounds.position.floor()),Vector2i(bounds.end.ceil()-bounds.position.floor()))
    box = box.intersection(Rect2i(Vector2i.ZERO,source.get_size()))
    if not box.has_area(): return {}
    var art := Image.create_empty(box.size.x,box.size.y,false,Image.FORMAT_RGBA8)
    var repair := Image.create_empty(box.size.x,box.size.y,false,Image.FORMAT_RGBA8)
    var mask := Image.create_empty(box.size.x,box.size.y,false,Image.FORMAT_LA8)
    var spans: Array[Vector3i] = []
    for y in range(box.position.y,box.end.y):
        var xs := PackedInt32Array()
        var a := outline[-1]
        for b in outline:
            if (a.y > y+0.5) != (b.y > y+0.5):
                var x := lerpf(a.x,b.x,(y+0.5-a.y)/(b.y-a.y))
                xs.append(clampi(ceili(x-0.5),box.position.x,box.end.x))
            a = b
        xs.sort()
        for i in range(0,xs.size()-1,2):
            if xs[i+1] <= xs[i]: continue
            var dest := Vector2i(xs[i],y)-box.position
            var row := Rect2i(xs[i],y,xs[i+1]-xs[i],1)
            art.blit_rect(source,row,dest)
            mask.fill_rect(Rect2i(dest,row.size),Color.WHITE)
            spans.append(Vector3i(y,xs[i],xs[i+1]))
    if spans.is_empty(): return {}
    if fill is Vector2i:
        # A known clean donor (adjacent shelf, brick course, fabric fold).
        repair.blit_rect(source,Rect2i(box.position+fill,box.size),Vector2i.ZERO)
    elif fill=="sill":
        # The clock straddles glass, the bottom window rail and the desktop.
        # Continue each from its own plane instead of smearing the lit glass.
        for y in range(box.position.y,box.end.y):
            for x in range(box.position.x,box.end.x):
                var donor := Vector2i(x,y-16)
                if y>=233 and x>=828: donor = Vector2i(x,y-20)
                if y>=233 and x<828: donor = Vector2i(x,221)
                if y>=234 and x>=828: donor = Vector2i(x+33,y+1)
                if y>=240 and x>=828: donor = Vector2i(841,244)
                if y>=241 or (y>=238 and x<828):
                    donor = Vector2i(799-(x%2),y)
                if y>=257: donor = Vector2i(798,257+(y-257)/2)
                repair.set_pixel(x-box.position.x,y-box.position.y,source.get_pixelv(donor))
    elif fill != "clear":
        _continue_surface(source,repair,box,spans,str(fill))
    return {"box":box,"art":ImageTexture.create_from_image(art),"mask":mask,"repair":repair}

static func _continue_surface(source: Image, patch: Image, box: Rect2i, spans: Array[Vector3i], mode: String) -> void:
    # Continue horizontal courses or vertical grain across each run. In auto mode
    # prefer the direction whose two boundary colours agree, weighted by distance.
    var top := PackedInt32Array()
    var bottom := PackedInt32Array()
    top.resize(box.size.x)
    top.fill(source.get_height()-1)
    bottom.resize(box.size.x)
    for span in spans:
        for x in range(span.y,span.z):
            var i := x-box.position.x
            top[i] = mini(top[i],span.x-1)
            bottom[i] = maxi(bottom[i],span.x+1)
    var size := source.get_size()
    for span in spans:
        var y := span.x
        var l := maxi(0,span.y-1)
        var r := mini(size.x-1,span.z)
        var a := source.get_pixel(l,y)
        var b := source.get_pixel(r,y)
        if span.y==0: a = b
        if span.z==size.x: b = a
        var across := _difference(a,b)
        for x in range(span.y,span.z):
            var i := x-box.position.x
            var u := maxi(0,top[i])
            var v := mini(size.y-1,bottom[i])
            var c := source.get_pixel(x,u)
            var d := source.get_pixel(x,v)
            if top[i]<0: c = d
            if bottom[i]>=size.y: d = c
            var weight := (v-y+0.5)*(y-u+0.5)*_difference(c,d)
            var other := (r-x+0.5)*(x-l+0.5)*across
            var blend := weight/(other+weight)
            if mode=="row": blend = 1.0
            if mode=="column": blend = 0.0
            var color := c.lerp(d,float(y-u)/maxi(1,v-u)).lerp(a.lerp(b,float(x-l)/maxi(1,r-l)),blend)
            # On transparent furniture, a loose piece can simply reveal the wall.
            if mode=="auto" and minf(a.a,b.a)<0.1 and minf(c.a,d.a)<0.1:
                color = Color.TRANSPARENT
            patch.set_pixel(i,y-box.position.y,color)

static func _difference(a: Color,b: Color) -> float:
    return 0.015+absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)+absf(a.a-b.a)
