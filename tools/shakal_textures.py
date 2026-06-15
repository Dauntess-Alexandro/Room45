"""Headless Blender: "shakal" a .glb's textures.

Downscales every embedded image to a small max size and switches its sampling
to NEAREST (Closest), so the model shows crunchy big texels in Godot — a
Voices-of-the-Void / PS1 style. Geometry and materials are otherwise untouched.

Usage (headless):
    blender --background --python tools/shakal_textures.py -- <in.glb> <out.glb> [max_size]

If <out.glb> equals <in.glb> the file is overwritten in place.
"""
import sys
import os
import bpy


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else []
    if len(argv) < 2:
        print("SHAKAL: need <in.glb> <out.glb> [max_size]")
        return
    in_path = os.path.abspath(argv[0])
    out_path = os.path.abspath(argv[1])
    max_size = int(argv[2]) if len(argv) > 2 else 256

    # Clean scene.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=in_path)

    # 1) Downscale every image.
    for img in bpy.data.images:
        if img.size[0] == 0 or img.size[1] == 0:
            continue
        w, h = img.size[0], img.size[1]
        big = max(w, h)
        if big > max_size:
            scale = max_size / float(big)
            nw, nh = max(1, int(w * scale)), max(1, int(h * scale))
            print(f"SHAKAL: {img.name} {w}x{h} -> {nw}x{nh}")
            img.scale(nw, nh)
            img.pack()

    # 2) Set every texture node to NEAREST (Closest) sampling.
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE":
                node.interpolation = "Closest"

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
    )
    print(f"SHAKAL: wrote {out_path}")


main()
