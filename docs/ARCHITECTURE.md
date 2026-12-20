# Architecture

Yaleo uses a native engine core and a Ruby tooling layer.

## Native core (Zig)

The first native subsystem owns entity slots, generation-checked handles, entity lifetime and position transforms. Future native modules will own rendering, input, audio, physics and resource lifetime.

## Ruby layer

Ruby currently owns project creation, manifest validation and the command-line interface. It is also the planned language for editor tooling and game scripts.

## Boundary

The Ruby/native boundary uses a small C ABI. Public functions return explicit success values, and entity handles combine a slot index with a generation counter to reject stale handles.

## Platform strategy

The project targets Linux and Windows desktops. Platform-specific windowing, graphics and packaging will be introduced behind engine interfaces rather than spread through game code.
