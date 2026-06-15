@tool
extends EditorScenePostImportPlugin

# Runs automatically for EVERY imported 3D scene (.glb/.gltf/.fbx/...).
# For each material it: (1) downscales textures larger than MAX_SIZE using
# nearest sampling, and (2) sets the material's filter to nearest -> the same
# crunchy "big texel" VotV look we bake by hand, but applied on import.

const MAX_SIZE := 256

# Texture channels worth shrinking (albedo matters most for the look).
const _CHANNELS := [
	BaseMaterial3D.TEXTURE_ALBEDO,
	BaseMaterial3D.TEXTURE_ORM,
	BaseMaterial3D.TEXTURE_NORMAL,
	BaseMaterial3D.TEXTURE_EMISSION,
]

func _post_process(scene: Node) -> void:
	var seen := {}
	_walk(scene, seen)

func _walk(node: Node, seen: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		if mesh:
			for i in mesh.get_surface_count():
				_process_material(mesh.surface_get_material(i), seen)
		for i in node.get_surface_override_material_count():
			_process_material(node.get_surface_override_material(i), seen)
	for child in node.get_children():
		_walk(child, seen)

func _process_material(mat: Material, seen: Dictionary) -> void:
	if mat == null:
		return
	var id := mat.get_instance_id()
	if seen.has(id):
		return
	seen[id] = true
	if mat is BaseMaterial3D:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		for ch in _CHANNELS:
			_shrink(mat, ch)

func _shrink(mat: BaseMaterial3D, channel: int) -> void:
	var tex: Texture2D = mat.get_texture(channel)
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img == null:
		return
	var w := img.get_width()
	var h := img.get_height()
	var big: int = max(w, h)
	if big <= MAX_SIZE:
		return
	var s := float(MAX_SIZE) / float(big)
	if img.is_compressed():
		img.decompress()
	img.resize(int(w * s), int(h * s), Image.INTERPOLATE_NEAREST)
	mat.set_texture(channel, ImageTexture.create_from_image(img))
