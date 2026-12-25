# Updated engine package for Yaleo 0.2.
require_relative "lib/yaleo/version"

Gem::Specification.new do |spec|
  spec.name = "yaleo"
  spec.version = Yaleo::VERSION
  spec.authors = ["AtDev"]
  spec.summary = "A Ruby and Zig game development engine"
  spec.description = "Yaleo is an open-source 2D and 3D game engine for desktop platforms."
  spec.license = "Apache-2.0"
  spec.required_ruby_version = ">= 3.2"
  spec.files = Dir["lib/**/*.rb", "bin/*", "engine/src/*.zig", "build.zig", "docs/*.md", "README.md", "LICENSE"]
  spec.bindir = "bin"
  spec.executables = ["yaleo"]
  spec.require_paths = ["lib"]
end
