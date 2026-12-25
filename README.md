# Yaleo 0.2

Yaleo is AtDev's open-source, native desktop game engine for young creators (ages 9–17). It combines Ruby tools and gameplay with a Zig core and SDL3 graphics. The target platforms are Linux and Windows.

## What is implemented

- Native SDL3 window, keyboard/mouse input, resizable logical display, 2D shapes, rotated sprites and BMP textures.
- Classic desktop scene editor: hierarchy, drag-and-drop movement, properties, zoom, undo/redo, duplication, multiple scenes and live play testing.
- 2D platformer and top-down controls, gravity, static collision, triggers, score, win/restart and scene transitions.
- Visual rule presets; the JSON rule format supports start, tick, touch and key events, without running arbitrary Ruby code.
- Early 3D: shaded cubes, pyramids, planes, orthographic orbit camera, transforms and ground-plane movement with AABB collisions.
- Zig core with generation-safe entity handles, transforms and AABB overlap queries through the Ruby Fiddle bridge.
- Playable platformer and 3D collection templates. Old empty 0.1 scene files remain readable.

This is a development release, not a finished 3D game engine. No skeletal animation, audio, perspective/mesh import, full physics solver, arbitrary Ruby scripts, graphical block editor or standalone executable export yet. Only BMP texture import is supported. The UI uses SDL's internal bitmap font (ASCII), and 3D faces use painter sorting rather than a depth buffer.

## Requirements

- Ruby 3.2+ (Fiddle and JSON).
- Zig 0.13.0.
- SDL3 3.2+ shared library. On Linux install SDL3 from your distribution if available (not SDL2), or build it from the official SDL source. On Windows download the matching architecture SDL3 runtime and set its absolute path as `YALEO_SDL3`, or put SDL3.dll in zig-out/bin.
- Optional: Minitest (`gem install minitest`) to run tests.

Build the core:

```sh
zig build
zig build test
ruby test/project_test.rb
ruby test/runtime_test.rb
ruby test/native_bridge_test.rb
```

If SDL3 lives outside a standard library directory:

```sh
export YALEO_SDL3=/absolute/path/to/libSDL3.so.0
```

On Windows PowerShell: `$env:YALEO_SDL3 = "C:\\path\\SDL3.dll"`.

## Make your first game

```sh
ruby bin/yaleo new "My Island" island --template platformer
ruby bin/yaleo edit island
ruby bin/yaleo play island
```

For 3D:

```sh
ruby bin/yaleo new "Crystal Garden" garden --template collect3d
ruby bin/yaleo edit garden
```

Use `new NAME DIRECTORY` for a blank 2D game, or add `--3d` for blank 3D. Import your own BMP sprites with `ruby bin/yaleo import island picture.bmp`; select a sprite in the inspector and cycle the Texture field.

## Learn

1. Add a rectangle, circle or sprite using the bottom toolbar.
2. Select it in the hierarchy or drag it in the scene.
3. Click the inspector's name or number to type a new value; Enter applies and Escape cancels.
4. Choose a color and body. Static bodies are walls and platforms; dynamic bodies fall in 2D.
5. Set Control to platformer or topdown to create a player. Cycle Rule to add collect, win, restart or scene transition behavior.
6. Press Play/F5 to try it. Use arrows or WASD, Space to jump, F6 to restart, Esc to stop.
7. Save with Ctrl+S; Ctrl+Z/Ctrl+Y undo/redo, Ctrl+D duplicates, Delete removes. Q/E rotates the 3D camera when editing; the standalone 3D player also supports Q/E.
8. New scene creates another scene; Next scene switches between them and saves current edits.

The editor automatically saves changed scenes when closing normally. Play mode uses a copy and never saves simulation changes. See [project format](docs/PROJECT_FORMAT.md) and [architecture](docs/ARCHITECTURE.md).

## License

Apache-2.0. See [LICENSE](LICENSE).
