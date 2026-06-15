@tool
extends EditorPlugin

# Registers the scene post-import hook so every imported 3D model gets the
# "shakal" treatment (low-res textures + nearest filter) automatically.

var _hook: EditorScenePostImportPlugin

func _enter_tree() -> void:
	_hook = preload("res://addons/shakal/shakal_post_import.gd").new()
	add_scene_post_import_plugin(_hook)

func _exit_tree() -> void:
	if _hook:
		remove_scene_post_import_plugin(_hook)
		_hook = null
