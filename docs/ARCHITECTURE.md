# Architecture (updated in 0.2)

| Layer | Responsibility |
| --- | --- |
| Zig core | Entity handles with generation checks, positions, 2D/3D axis-aligned overlap |
| Ruby scene/project | Validation, safe relative paths, JSON persistence, bounded undo/redo |
| Ruby runtime | Fixed 120 Hz steps, controller input, axis-separated collisions, trigger events, score, scene changes |
| SDL3 ABI | Window, logical coordinates, input, textures, filled geometry, resource lifetime |
| View | Camera, 2D polygons/sprites, orthographic 3D primitive projection, picking |
| Editor | Scene inspection, properties, immediate-mode controls, scene management, isolated play mode |
| Player | Standalone game window using the same runtime and rendering path |

The native library is built independently of SDL3. Ruby opens SDL3 dynamically, so headless JSON and simulation tests need neither SDL nor the native library. Graphical commands require both. Runtime mirrors entities to Zig and uses the native AABB query for collisions. Fiddle buffers use native float packing and the SDL3 ABI; native world state is process-global and only one game runtime can own it at once.

The editor has a fixed logical canvas with resize/letterbox support. The 3D view is orthographic, renders primitive faces via SDL_RenderGeometry sorted by average depth, and does not implement depth testing or imported meshes. Rotations are visual; physics remains axis-aligned.
