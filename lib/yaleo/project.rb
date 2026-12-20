require "json"
require "fileutils"

module Yaleo
  class Project
    FORMAT_VERSION = 1

    attr_reader :path, :data

    def initialize(path)
      @path = File.expand_path(path)
      manifest = File.join(@path, "yaleo.json")
      raise ArgumentError, "Not a Yaleo project: #{manifest} was not found" unless File.file?(manifest)

      @data = JSON.parse(File.read(manifest))
    end

    def self.create(path, name:, dimension: "2d")
      root = File.expand_path(path)
      raise ArgumentError, "Project already exists: #{root}" if File.exist?(root)
      raise ArgumentError, "Project name cannot be empty" if name.strip.empty?
      raise ArgumentError, "Dimension must be 2d or 3d" unless %w[2d 3d].include?(dimension)

      FileUtils.mkdir_p([
        root,
        File.join(root, "assets", "textures"),
        File.join(root, "assets", "models"),
        File.join(root, "assets", "audio"),
        File.join(root, "scenes"),
        File.join(root, "scripts")
      ])

      manifest = {
        "format_version" => FORMAT_VERSION,
        "engine" => "Yaleo",
        "name" => name,
        "settings" => {
          "dimension" => dimension,
          "window" => { "width" => 1280, "height" => 720, "resizable" => true }
        },
        "main_scene" => "scenes/main.json"
      }

      File.write(File.join(root, "yaleo.json"), JSON.pretty_generate(manifest) + "\n")
      scene = { "format_version" => 1, "name" => "Main Scene", "entities" => [] }
      File.write(File.join(root, "scenes", "main.json"), JSON.pretty_generate(scene) + "\n")
      new(root)
    rescue
      FileUtils.remove_entry(root) if defined?(root) && root && File.directory?(root)
      raise
    end

    def name
      data.fetch("name")
    end

    def main_scene
      File.join(path, data.fetch("main_scene"))
    end

    def validate
      errors = []
      errors << "Unsupported project format" unless data["format_version"] == FORMAT_VERSION
      errors << "Invalid engine identifier" unless data["engine"] == "Yaleo"
      errors << "Project name is missing" unless data["name"].is_a?(String) && !data["name"].strip.empty?
      errors << "Dimension must be 2d or 3d" unless %w[2d 3d].include?(data.dig("settings", "dimension"))

      width = data.dig("settings", "window", "width")
      height = data.dig("settings", "window", "height")
      unless width.is_a?(Integer) && height.is_a?(Integer) && width.positive? && height.positive?
        errors << "Window dimensions must be positive integers"
      end

      errors << "Main scene does not exist" unless File.file?(main_scene)
      errors
    rescue JSON::ParserError => e
      ["Invalid JSON: #{e.message}"]
    rescue KeyError, NoMethodError => e
      ["Invalid project structure: #{e.message}"]
    end
  end
end
