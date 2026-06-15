extends SceneTree

# Headless check: prints the albedo texture size + filter of an imported model,
# to confirm the shakal import plugin downscaled it. Run with:
#   godot --headless --path C:/Room45 --script res://tools/check_shakal.gd

func _init() -> void:
	var path := "res://models/_zztest.glb"
	var ps = load(path)
	if ps == null:
		print("CHECK: FAILED to load ", path)
		quit()
		return
	var inst = ps.instantiate()
	if not _walk(inst):
		print("CHECK: no BaseMaterial3D albedo texture found")
	quit()

func _walk(n: Node) -> bool:
	var found := false
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var m = n.mesh.surface_get_material(i)
			if m is BaseMaterial3D and m.albedo_texture:
				print("CHECK: albedo ", m.albedo_texture.get_width(), "x", m.albedo_texture.get_height(), " filter=", m.texture_filter)
				found = true
	for c in n.get_children():
		if _walk(c):
			found = true
	return found
