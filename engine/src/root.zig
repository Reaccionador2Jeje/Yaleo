// Updated for Yaleo 0.2: native collision queries.
const std = @import("std");

pub const version_major: u32 = 0;
pub const version_minor: u32 = 2;
pub const max_entities: usize = 4096;

const Slot = struct {
    generation: u32 = 1,
    alive: bool = false,
    position: [3]f32 = .{ 0, 0, 0 },
};

var slots: [max_entities]Slot = [_]Slot{.{}} ** max_entities;
var live_count: u32 = 0;

fn makeHandle(index: usize, generation: u32) u64 {
    return (@as(u64, generation) << 32) | (@as(u64, @intCast(index)) + 1);
}

fn findSlot(handle: u64) ?*Slot {
    const encoded_index: u32 = @truncate(handle);
    const generation: u32 = @truncate(handle >> 32);
    if (encoded_index == 0) return null;

    const index: usize = @intCast(encoded_index - 1);
    if (index >= max_entities) return null;

    const slot = &slots[index];
    if (!slot.alive or slot.generation != generation) return null;
    return slot;
}

pub export fn yaleo_version_major() callconv(.C) u32 {
    return version_major;
}

pub export fn yaleo_version_minor() callconv(.C) u32 {
    return version_minor;
}

pub export fn yaleo_reset() callconv(.C) void {
    for (&slots) |*slot| {
        slot.alive = false;
        slot.position = .{ 0, 0, 0 };
        slot.generation +%= 1;
        if (slot.generation == 0) slot.generation = 1;
    }
    live_count = 0;
}

pub export fn yaleo_entity_create() callconv(.C) u64 {
    for (&slots, 0..) |*slot, index| {
        if (!slot.alive) {
            slot.alive = true;
            slot.position = .{ 0, 0, 0 };
            live_count += 1;
            return makeHandle(index, slot.generation);
        }
    }
    return 0;
}

pub export fn yaleo_entity_destroy(handle: u64) callconv(.C) u8 {
    const slot = findSlot(handle) orelse return 0;
    slot.alive = false;
    slot.position = .{ 0, 0, 0 };
    slot.generation +%= 1;
    if (slot.generation == 0) slot.generation = 1;
    live_count -= 1;
    return 1;
}

pub export fn yaleo_entity_count() callconv(.C) u32 {
    return live_count;
}

pub export fn yaleo_transform_set_position(
    handle: u64,
    x: f32,
    y: f32,
    z: f32,
) callconv(.C) u8 {
    const slot = findSlot(handle) orelse return 0;
    slot.position = .{ x, y, z };
    return 1;
}

pub export fn yaleo_transform_get_position(
    handle: u64,
    out_x: *f32,
    out_y: *f32,
    out_z: *f32,
) callconv(.C) u8 {
    const slot = findSlot(handle) orelse return 0;
    out_x.* = slot.position[0];
    out_y.* = slot.position[1];
    out_z.* = slot.position[2];
    return 1;
}

test "entities have valid generation handles" {
    yaleo_reset();
    const first = yaleo_entity_create();
    try std.testing.expect(first != 0);
    try std.testing.expectEqual(@as(u32, 1), yaleo_entity_count());
    try std.testing.expectEqual(@as(u8, 1), yaleo_entity_destroy(first));
    try std.testing.expectEqual(@as(u8, 0), yaleo_entity_destroy(first));
    const second = yaleo_entity_create();
    try std.testing.expect(second != 0);
    try std.testing.expect(second != first);
}

test "transforms can be stored and retrieved" {
    yaleo_reset();
    const entity = yaleo_entity_create();
    try std.testing.expectEqual(@as(u8, 1), yaleo_transform_set_position(entity, 10, 20, 30));

    var x: f32 = 0;
    var y: f32 = 0;
    var z: f32 = 0;
    try std.testing.expectEqual(@as(u8, 1), yaleo_transform_get_position(entity, &x, &y, &z));
    try std.testing.expectEqual(@as(f32, 10), x);
    try std.testing.expectEqual(@as(f32, 20), y);
    try std.testing.expectEqual(@as(f32, 30), z);
}

test "entity capacity is bounded" {
    yaleo_reset();
    for (0..max_entities) |_| {
        try std.testing.expect(yaleo_entity_create() != 0);
    }
    try std.testing.expectEqual(@as(u32, max_entities), yaleo_entity_count());
    try std.testing.expectEqual(@as(u64, 0), yaleo_entity_create());
}

// Bounds use center coordinates followed by width, height, depth.
pub export fn yaleo_aabb_overlap(a: *const [6]f32, b: *const [6]f32, dimensions: u32) callconv(.C) u8 {
    if (dimensions != 2 and dimensions != 3) return 0;
    const count: usize = @intCast(dimensions);
    for (0..count) |axis| {
        if (!std.math.isFinite(a[axis]) or !std.math.isFinite(b[axis]) or
            !std.math.isFinite(a[axis + 3]) or !std.math.isFinite(b[axis + 3]) or
            a[axis + 3] <= 0 or b[axis + 3] <= 0) return 0;
        if (@abs(a[axis] - b[axis]) >= (a[axis + 3] + b[axis + 3]) / 2) return 0;
    }
    return 1;
}

test "AABB collision respects depth and excludes touching edges" {
    const a = [6]f32{ 0, 0, 0, 10, 10, 10 };
    const b = [6]f32{ 4, 0, 30, 10, 10, 10 };
    const c = [6]f32{ 10, 0, 0, 10, 10, 10 };
    try std.testing.expectEqual(@as(u8, 1), yaleo_aabb_overlap(&a, &b, 2));
    try std.testing.expectEqual(@as(u8, 0), yaleo_aabb_overlap(&a, &b, 3));
    try std.testing.expectEqual(@as(u8, 0), yaleo_aabb_overlap(&a, &c, 2));
    try std.testing.expectEqual(@as(u8, 0), yaleo_aabb_overlap(&a, &c, 4));
}
