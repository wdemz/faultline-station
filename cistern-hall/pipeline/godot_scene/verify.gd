extends SceneTree
## Node 7 verification - load the baked .tscn standalone, render a frame, and
## report mesh/material/light counts so we know nothing was lost in the bake.
##
##   godot --path godot_scene --script res://verify.gd -- --scene=res://cistern_scene.tscn --out=res://verify.png

var frames := 0
var scene_path := "res://cistern_scene.tscn"
var out_path := "res://verify.png"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("VERIFY: tscn load failed " + scene_path)
		quit(1)
		return
	var inst := packed.instantiate()
	root.add_child(inst)
	print("VERIFY_STATS ", JSON.stringify(_stats(inst)))


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 16:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(out_path)
		print("VERIFY_RENDER ", out_path, " ", img.get_width(), "x", img.get_height())
		return true
	return false


func _stats(root_node: Node) -> Dictionary:
	var tris := 0
	var meshes := 0
	var mats := {}
	var lights := 0
	var stack: Array[Node] = [root_node]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is Light3D:
			lights += 1
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			meshes += 1
			var mi := n as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var idx: int = mi.mesh.surface_get_array_index_len(s)
				tris += int(idx / 3.0) if idx > 0 else int(mi.mesh.surface_get_array_len(s) / 3.0)
				var m := mi.mesh.surface_get_material(s)
				if m:
					mats[m.resource_name] = true
		stack.append_array(n.get_children())
	return {"triangles": tris, "mesh_instances": meshes, "materials": mats.size(), "lights": lights}
