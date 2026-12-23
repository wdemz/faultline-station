extends RefCounted
## Index world art once, after the level has finished constructing its dynamic children.
const Recipe = preload("res://scripts/pcg/RoomRecipe.gd")
const Detail = preload("res://scripts/pcg/Filigree.gd")
var entries := {}
var painted := preload("res://scripts/pcg/PaintedProps.gd").new()

static func mark(node: Node2D, id: String, label: String, bounds: Rect2) -> void:
    node.set_meta(&"pcg_prop",[id,label,bounds])

func scan(parent: Node, prefix := "") -> void:
    var counts := {}
    for node in parent.get_children():
        if node is CanvasLayer and node.name=="Backdrop":
            scan(node,prefix+"/Backdrop")
            continue
        if node is CanvasLayer or node is Control or node is CharacterBody2D or node is SubViewport:
            continue
        if node.has_meta(&"pcg_prop"):
            var info: Array = node.get_meta(&"pcg_prop")
            add(info[0],node,info[1],info[2])
            continue
        # Godot's @Sprite2D@123 names change on every visit. Use the source asset
        # and a sibling-local occurrence number, independent of unrelated spawns.
        var label := str(node.name)
        if label.begins_with("@"):
            label = node.get_class()
            if node.get_script():
                label = node.get_script().resource_path.get_file().get_basename()
            elif node is Sprite2D and node.texture:
                label = node.texture.resource_path.get_file().get_basename()
            if label.is_empty(): label = "Sprite"
            counts[label] = counts.get(label,0)+1
            label += "-" + str(counts[label])
        var key := prefix + "/" + label
        if node is Sprite2D and node.texture:
            var box: Rect2 = node.get_rect()
            var size: Vector2 = box.size * node.global_scale.abs()
            # Painted panoramas are edited through the room controls.
            if not node.get_meta(&"pcg_surface",false) and not node.get_canvas_layer_node() and (size.x < 500 or size.y < 260):
                add(key,node,label,box)
        scan(node,key)
        if node is Sprite2D and node.texture:
            painted.register(self,node,key)

func add(key: String, node: Node2D, label: String, box: Rect2, room := "") -> void:
    entries[key] = {"node":node,"label":label,"box":box,"room":room,
        "tint":node.modulate, "depth":node.z_index, "applied":Recipe.NEUTRAL}

func live(key: String) -> bool:
    if not entries.has(key): return false
    var node: Variant = entries[key].node
    return is_instance_valid(node) and node.is_inside_tree() and node.is_visible_in_tree()

func apply(key: String, edit: Dictionary) -> void:
    var item: Dictionary = entries[key]
    if not is_instance_valid(item.node): return
    if painted.pieces.has(key): painted.activate(key,not edit.is_empty())
    var node: Node2D = item.node
    var before: Dictionary = item.applied
    var after := Recipe.NEUTRAL.duplicate()
    after.merge(edit,true)
    # Apply only the delta, preserving the pose of animated sprites.
    var pivot: Node2D = node.get_parent() if key.begins_with("item/") else node
    pivot.position += Vector2(after.x-before.x,after.y-before.y)
    node.scale *= Vector2(after.sx,after.sy) / Vector2(before.sx,before.sy)
    node.rotation_degrees += after.angle-before.angle
    node.set_meta(&"pcg_angle",float(after.angle))
    node.set_meta(&"pcg_shift",Vector2(after.x,after.y))
    node.z_index = clampi(item.depth + after.z,-4096,4096)
    var warm: float = after.warm * 0.005
    var light: float = after.light * 0.01
    node.modulate = item.tint * Color((1+warm)*light,light,(1-warm)*light,after.alpha*0.01)
    if key.begins_with("sign/"): node.get_parent().get_parent().queue_redraw()
    if key.begins_with("lamp/"): node.reference = node.to_global(Vector2(0,node.length))
    if pivot.is_inside_tree() and pivot.get_tree().physics_interpolation: pivot.reset_physics_interpolation()
    item.applied = after

func polygon(key: String) -> PackedVector2Array:
    var item: Dictionary = entries[key]
    var box: Rect2 = item.box
    var t: Transform2D = item.node.get_global_transform_with_canvas()
    return t * PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),
        box.end,Vector2(box.position.x,box.end.y),box.position])

func hits(point: Vector2) -> Array:
    var result := []
    for key in entries:
        if not live(key): continue
        var item: Dictionary = entries[key]
        var node: Node2D = item.node
        var t := node.get_global_transform_with_canvas()
        if is_zero_approx(t.determinant()): continue
        var local := t.affine_inverse()*point
        if node is Detail:
            if point.distance_to(t.origin)>maxf(7,10*maxf(t.x.length(),t.y.length())): continue
        elif not item.box.has_point(local): continue
        elif painted.pieces.has(key):
            if not painted.contains(key,local): continue
        elif node is Sprite2D and not node.is_pixel_opaque(local): continue
        var depth := node.z_index
        var parent := node.get_parent()
        while parent is Node2D:
            depth += parent.z_index
            parent = parent.get_parent()
        if node.get_canvas_layer_node(): depth += node.get_canvas_layer_node().layer*8192
        result.append([key,depth,painted.pieces.has(key),item.box.get_area()])
    result.reverse()
    result.sort_custom(func(a,b):
        if a[1]!=b[1]: return a[1]>b[1]
        if a[2]!=b[2]: return a[2]
        return a[3]<b[3])
    return result.map(func(row): return row[0])
