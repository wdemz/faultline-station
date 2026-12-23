extends RefCounted
## Each source sprite owns its own repair canvas, including repeated atlas regions.
## Unedited objects are pickable handles only. No texture readback in normal play.
const Catalog = preload("res://scripts/pcg/PaintCatalog.gd")
const Repair = preload("res://scripts/pcg/PaintRepair.gd")
const MAX_POINTS := 512
var layers := {}
var pieces := {}

func register(index, sprite: Sprite2D, path: String) -> void:
    if sprite.hframes != 1 or sprite.vframes != 1: return
    var tex := sprite.texture
    var asset := tex.resource_path.trim_prefix("res://assets/descent/").trim_suffix(".png")
    if tex is AtlasTexture:
        asset = tex.atlas.resource_path.get_file().get_basename()+str(tex.region.position)
    elif not tex.resource_path.ends_with(".png"): return
    var region := sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO,tex.get_size())
    var rect := sprite.get_rect()
    var mirror := Vector2(-1 if sprite.flip_h else 1,-1 if sprite.flip_v else 1)
    var map := Transform2D(Vector2(mirror.x,0),Vector2(0,mirror.y),rect.get_center()-region.get_center()*mirror)
    var layer := _layer(path,sprite,tex,region,map,"")
    _catalog(index,layer,asset)
    # These two shelves are sampled from an atlas inside Masonry.gdshaderinc.
    if asset=="details/clinic_floor" or asset=="parallax/07/far":
        var material := sprite.material as ShaderMaterial
        if not material: return
        var sheet := material.get_shader_parameter("inlay") as Texture2D
        if not sheet: return
        var clinic := asset=="details/clinic_floor"
        var center := Vector2(595,263) if clinic else Vector2(326,80)
        var extent := Vector2(760,451) if clinic else Vector2(386,196)
        var pivot := Vector2(1.48,1.61) if clinic else Vector2(0.41,1.14)
        var scale := extent*2.0/sheet.get_size()
        var mapping := Transform2D(Vector2(scale.x,0),Vector2(0,scale.y),center-extent*pivot)
        var window := Rect2(494,162,202,171) if clinic else Rect2(192,80,285,86)
        var inset := _layer(path+"@inlay",sprite,sheet,mapping.affine_inverse()*window,map*mapping,"inlay")
        _catalog(index,inset,"clinic-inlay" if clinic else "bench-inlay")
    if asset=="passages/05_street_repaint":
        var material := sprite.material as ShaderMaterial
        if not material: return
        var sheet := material.get_shader_parameter("street_vista") as Texture2D
        if not sheet: return
        var scale := Vector2(590,231/0.599)/sheet.get_size()
        var mapping := Transform2D(Vector2(scale.x,0),Vector2(0,scale.y),Vector2(215,80))
        var inset := _layer(path+"@quay",sprite,sheet,mapping.affine_inverse()*Rect2(303,80,402,231),map*mapping,"street_vista")
        _catalog(index,inset,"quay-inlay")

func _layer(path: String, sprite: Sprite2D, texture: Texture2D, region: Rect2, map: Transform2D, parameter: String) -> Dictionary:
    var pivot := Node2D.new()
    pivot.transform = map
    pivot.modulate = sprite.self_modulate
    sprite.add_child(pivot)
    if parameter=="street_vista" or texture.resource_path.ends_with("far_unlit.png"):
        sprite.set_meta(&"pcg_parallax",pivot)
    var layer := {"key":path,"host":sprite,"texture":texture,"region":region,"pivot":pivot,
        "parameter":parameter,"image":null,"active":{}}
    layers[path] = layer
    return layer

func _catalog(index,layer: Dictionary,asset: String) -> void:
    for row in Catalog.list(asset):
        var outline: PackedVector2Array = row[2]
        var region: Rect2 = layer.region
        if not region.has_point(_bounds(outline).get_center()): continue
        var key: String = "paint:"+layer.key+":"+row[0]
        _add(index,layer,key,row[1],outline,row[3])

func _bounds(points: PackedVector2Array) -> Rect2:
    var box := Rect2(points[0],Vector2.ZERO)
    for p in points: box = box.expand(p)
    return box

func _add(index,layer: Dictionary,key: String,label: String,points: PackedVector2Array,fill: Variant) -> void:
    var box := _bounds(points)
    var pivot := (box.position.floor()+box.end.ceil())*0.5
    var node := Sprite2D.new()
    node.position = pivot
    node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    layer.pivot.add_child(node)
    var local := Transform2D(0.0,-pivot)*points
    index.add(key,node,label,Rect2(box.position-pivot,box.size))
    pieces[key] = {"layer":layer,"points":points,"local":local,"node":node,"fill":fill,"split":{}}

func contains(key: String, point: Vector2) -> bool:
    var part: Dictionary = pieces[key]
    if not Geometry2D.is_point_in_polygon(point,part.local): return false
    var node: Sprite2D = part.node
    if node.texture: return node.is_pixel_opaque(point)
    var layer: Dictionary = part.layer
    if layer.parameter!="": return true
    return layer.host.is_pixel_opaque(layer.pivot.transform*(node.position+point))

func _source(layer: Dictionary) -> Image:
    if not layer.image:
        var image: Image = layer.texture.get_image()
        if image==null: return null
        if image.is_compressed() and image.decompress()!=OK: return null
        image.clear_mipmaps()
        image.convert(Image.FORMAT_RGBA8)
        layer.image = image
    return layer.image

func activate(key: String, enabled: bool) -> void:
    var part: Dictionary = pieces[key]
    var layer: Dictionary = part.layer
    if layer.active.has(key)==enabled: return
    if enabled:
        var image := _source(layer)
        if not image: return
        if part.split.is_empty():
            part.split = Repair.split(image,part.points,part.fill)
        if part.split.is_empty(): return
        part.node.texture = part.split.art
        layer.active[key] = part.split
    else:
        part.node.texture = null
        layer.active.erase(key)
    var texture: Texture2D = layer.texture
    if not layer.active.is_empty():
        var work: Image = layer.image.duplicate()
        for patch in layer.active.values():
            work.blit_rect_mask(patch.repair,patch.mask,Rect2i(Vector2i.ZERO,patch.box.size),patch.box.position)
        texture = ImageTexture.create_from_image(work)
    if layer.parameter=="":
        layer.host.texture = texture
    else:
        layer.host.material.set_shader_parameter(layer.parameter,texture)

func _depth(node: CanvasItem) -> int:
    var depth := 0
    while node:
        depth += node.z_index
        if not node.z_as_relative: break
        node = node.get_parent() as CanvasItem
    return depth

func trace(points: PackedVector2Array) -> Dictionary:
    if points.size()<3: return {}
    var box := _bounds(points)
    if box.size.x<3 or box.size.y<3: return {}
    var best := -100000
    var result := {}
    for layer in layers.values():
        var host: Sprite2D = layer.host
        if not is_instance_valid(host) or not host.is_visible_in_tree(): continue
        var t: Transform2D = layer.pivot.get_global_transform_with_canvas()
        if is_zero_approx(t.determinant()): continue
        var inv := t.affine_inverse()
        var center := inv*box.get_center()
        if not layer.region.has_point(center): continue
        if layer.parameter=="" and not host.is_pixel_opaque(layer.pivot.transform*center): continue
        var depth := _depth(host)
        if host.get_canvas_layer_node(): depth += host.get_canvas_layer_node().layer*8192
        if depth<best: continue
        var coords := []
        var area: Rect2 = layer.region.intersection(Rect2(Vector2.ZERO,layer.texture.get_size()))
        for point in points:
            var q := (inv*point).clamp(area.position,area.end).round()
            coords.append(int(q.x))
            coords.append(int(q.y))
        result = {"source":layer.key,"outline":coords}
        best = depth
    return result

func restore(index,key: String,edit: Dictionary) -> bool:
    var source: Variant = edit.get("source")
    var coords: Variant = edit.get("outline")
    if not source is String or not layers.has(source) or not coords is Array: return false
    if coords.size()<6 or coords.size()>MAX_POINTS*2 or coords.size()%2: return false
    var layer: Dictionary = layers[source]
    var points := PackedVector2Array()
    for i in range(0,coords.size(),2):
        for value in [coords[i],coords[i+1]]:
            if not (value is int or value is float) or not is_finite(value): return false
        var point := Vector2(coords[i],coords[i+1])
        if not layer.region.grow(1).has_point(point): return false
        points.append(point)
    var size := _bounds(points).size
    if size.x<2 or size.y<2 or size.x*size.y>1000000: return false
    _add(index,layer,key,"手动拆分 · "+key.trim_prefix("cut:"),points,"auto")
    return true

func remove(index,key: String) -> void:
    if not pieces.has(key): return
    activate(key,false)
    pieces[key].node.free()
    pieces.erase(key)
    index.entries.erase(key)
