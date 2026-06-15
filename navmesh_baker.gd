extends NavigationRegion3D
## Bakes a walkable navmesh from the whole apartment's visible geometry at
## runtime, so the cat can roam every room without us hand-baking in the editor.

func _ready() -> void:
	var nav := navigation_mesh
	if nav == null:
		push_warning("navmesh_baker: no NavigationMesh assigned")
		return
	var source := NavigationMeshSourceGeometryData3D.new()
	# Parse geometry from the level root (our parent), i.e. the whole apartment.
	NavigationServer3D.parse_source_geometry_data(nav, source, get_parent())
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	set_navigation_mesh(nav)
	print("navmesh_baker: baked ", nav.get_polygon_count(), " polygons")
