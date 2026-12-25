# Updated for Yaleo 0.2: safe paths and scene validation.
require "json"
require "fileutils"
require_relative "scene"

module Yaleo
  class Project
    FORMAT_VERSION = 1

    attr_reader :path, :data

    def initialize(path)
      @path = File.expand_path(path)
      manifest = File.join(@path, "yaleo.json")
      raise ArgumentError, "Not a Yaleo project: #{manifest} was not found" unless File.file?(manifest)

      @data = JSON.parse(File.read(manifest, encoding: "UTF-8"))
      raise ArgumentError, "Project manifest must be an object" unless @data.is_a?(Hash)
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
    end

    def name
      data.fetch("name")
    end

    def main_scene
      resolve(data.fetch("main_scene"), folder: "scenes")
    end

    # Prevent scene and asset paths from escaping the project, including symlinks.
    def resolve(relative, folder:)
      raise ArgumentError, "Invalid project path" unless relative.is_a?(String)
      parts = relative.tr("\\", "/").split("/")
      raise ArgumentError, "Path must stay in #{folder}" unless parts.first == folder && parts.length > 1 && parts.none? { |part| part.empty? || %w[. ..].include?(part) || part.include?(":") }
      root = File.realpath(path)
      candidate = File.join(root, *parts)
      ancestor = candidate
      ancestor = File.dirname(ancestor) until File.exist?(ancestor) || File.symlink?(ancestor)
      resolved = File.realpath(ancestor)
      boundary = root + File::SEPARATOR
      raise ArgumentError, "Path escapes project" unless resolved == root || resolved.start_with?(boundary)
      candidate
    end

    def validate
      errors = []
      errors << "Unsupported project format" unless data["format_version"] == FORMAT_VERSION
      errors << "Invalid engine identifier" unless data["engine"] == "Yaleo"
      errors << "Project name is missing" unless data["name"].is_a?(String) && !data["name"].strip.empty?
      errors << "Dimension must be 2d or 3d" unless %w[2d 3d].include?(data.dig("settings", "dimension"))

      width = data.dig("settings", "window", "width")
      height = data.dig("settings", "window", "height")
      unless width.is_a?(Integer) && height.is_a?(Integer) && width.between?(320, 8192) && height.between?(240, 8192)
        errors << "Window dimensions must be between 320x240 and 8192x8192"
      end

      if File.file?(main_scene)
        Scene.load(main_scene)
        Dir.glob(File.join(path, "scenes", "**", "*.json")).each do |file|
          relative = file.delete_prefix(path + File::SEPARATOR).tr("\\", "/")
          Scene.load(resolve(relative, folder: "scenes")) unless File.expand_path(file) == File.expand_path(main_scene)
        end
      else
        errors << "Main scene does not exist"
      end
      errors
    rescue JSON::ParserError => e
      ["Invalid JSON: #{e.message}"]
    rescue KeyError, NoMethodError, TypeError, ArgumentError, SystemCallError => e
      ["Invalid project structure: #{e.message}"]
    end
  end
end
