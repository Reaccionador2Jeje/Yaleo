# Updated for Yaleo 0.2: collision query and managed Fiddle buffers.
require "fiddle"
require "fiddle/import"

module Yaleo
  module Native
    extend Fiddle::Importer

    candidates = [
      ENV["YALEO_CORE"],
      File.expand_path("../../zig-out/lib/libyaleo_core.so", __dir__),
      File.expand_path("../../zig-out/bin/yaleo_core.dll", __dir__),
      File.expand_path("../../zig-out/bin/libyaleo_core.dll", __dir__),
      File.expand_path("../../zig-out/lib/yaleo_core.dll", __dir__),
      File.expand_path("../../zig-out/lib/libyaleo_core.dylib", __dir__)
    ].compact

    library = candidates.find { |path| File.file?(path) }
    raise LoadError, "Yaleo native core not found. Run: zig build" unless library

    dlload library

    extern "unsigned int yaleo_version_major()"
    extern "unsigned int yaleo_version_minor()"
    extern "void yaleo_reset()"
    extern "unsigned long long yaleo_entity_create()"
    extern "unsigned char yaleo_entity_destroy(unsigned long long)"
    extern "unsigned int yaleo_entity_count()"
    extern "unsigned char yaleo_transform_set_position(unsigned long long, float, float, float)"
    extern "unsigned char yaleo_transform_get_position(unsigned long long, void*, void*, void*)"

    extern "unsigned char yaleo_aabb_overlap(void*, void*, unsigned int)"

    def self.overlap?(a,b,dimensions)
      yaleo_aabb_overlap((a["position"] + a["size"]).pack("f6"), (b["position"] + b["size"]).pack("f6"), dimensions) == 1
    end

    def self.version
      "#{yaleo_version_major}.#{yaleo_version_minor}"
    end

    def self.create_entity
      handle = yaleo_entity_create
      raise "Yaleo entity capacity reached" if handle.zero?
      handle
    end

    def self.destroy_entity(handle)
      yaleo_entity_destroy(handle) == 1
    end

    def self.entity_count
      yaleo_entity_count
    end

    def self.set_position(handle, x, y, z)
      result = yaleo_transform_set_position(handle, x.to_f, y.to_f, z.to_f)
      raise ArgumentError, "Invalid or expired entity handle" unless result == 1
      true
    end

    def self.position(handle)
      pointers = 3.times.map { Fiddle::Pointer.malloc(Fiddle::SIZEOF_FLOAT, Fiddle::RUBY_FREE) }
      result = yaleo_transform_get_position(handle, *pointers)
      raise ArgumentError, "Invalid or expired entity handle" unless result == 1
      pointers.map { |pointer| pointer[0, Fiddle::SIZEOF_FLOAT].unpack1("f") }
    end
  end
end
