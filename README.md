# Yaleo

Yaleo is an open-source game engine project built with **Ruby and Zig**.

The goal is a native desktop editor and runtime for making 2D and 3D games on Linux and Windows. The project is being developed in public under the Apache-2.0 license.

## Current development

The first foundation includes:

- A Zig native library with generation-safe entity handles.
- Position transforms for 3D entities.
- A Ruby project manager and command-line interface.
- A JSON project and scene format.
- Automated Ruby and Zig checks through GitHub Actions.

Rendering, physics, audio, the native editor and export pipelines are planned as subsequent engine systems; they are not represented as completed features yet.

## Technology

- **Zig:** native engine and performance-sensitive systems.
- **Ruby:** project tools, editor logic and game scripting.
- **JSON:** project and scene data.
- **Apache-2.0:** project license.

## Requirements

- Zig 0.13.0 for the initial native build.
- Ruby 3.2 or newer.

## Build

```sh
zig build
zig build test
```

## Create a project

Run from the repository root:

```sh
ruby bin/yaleo new "My First Game"
ruby bin/yaleo new "My 3D Game" --3d
ruby bin/yaleo validate "My First Game"
ruby bin/yaleo info "My First Game"
```

## Native Ruby bridge

After building the Zig library, set `YALEO_CORE` to its path and load:

```ruby
require_relative "lib/yaleo/native"

entity = Yaleo::Native.create_entity
Yaleo::Native.set_position(entity, 2.0, 4.0, 0.0)
puts Yaleo::Native.position(entity).inspect
```

## Project layout

A game created by Yaleo contains:

```text
my-game/
├── yaleo.json
├── assets/
│   ├── audio/
│   ├── models/
│   └── textures/
├── scenes/
│   └── main.json
└── scripts/
```

## License

Apache-2.0. See [LICENSE](LICENSE).
