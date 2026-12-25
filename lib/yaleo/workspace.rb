require_relative "scene"
require "fileutils"

module Yaleo
  class Workspace
    attr_reader :project, :scene, :relative_path, :selected_id

    def initialize(project)
      @project = project
      @undo, @redo = [], []
      open(project.data.fetch("main_scene"))
    end

    def open(relative)
      path = project.resolve(relative, folder: "scenes")
      @scene = Scene.load(path)
      @relative_path = relative
      @selected_id = nil
      @undo.clear
      @redo.clear
      @saved = snapshot
      @scene
    end

    def selected = scene.find(@selected_id)
    def select(id) = @selected_id = scene.find(id)&.fetch("id")
    def dirty? = snapshot != @saved
    def snapshot = JSON.generate(scene.data)

    def remember
      @undo << snapshot
      @undo.shift if @undo.size > 80
      @redo.clear
    end

    def change
      previous = snapshot
      yield
      Scene.new(scene.data)
      if snapshot != previous
        @undo << previous
        @undo.shift if @undo.size > 80
        @redo.clear
      end
    rescue StandardError
      @scene = Scene.new(JSON.parse(previous))
      raise
    end

    def undo
      return if @undo.empty?
      @redo << snapshot
      @scene = Scene.new(JSON.parse(@undo.pop))
      select(@selected_id)
    end

    def redo
      return if @redo.empty?
      @undo << snapshot
      @scene = Scene.new(JSON.parse(@redo.pop))
      select(@selected_id)
    end

    def add(kind, **options)
      change { select(scene.add(kind, **options)["id"]) }
      selected
    end

    def delete
      change { scene.remove(@selected_id); @selected_id = nil } if selected
    end

    def duplicate
      change { select(scene.duplicate(@selected_id)["id"]) } if selected
    end

    def save
      scene.save(project.resolve(relative_path, folder: "scenes"))
      @saved = snapshot
    end

    def scenes
      Dir.glob(File.join(project.path, "scenes", "**", "*.json")).sort.map { |path| path.delete_prefix(project.path + File::SEPARATOR).tr("\\", "/") }
    end

    def create_scene
      save if dirty?
      index = 2
      index += 1 while File.exist?(File.join(project.path, "scenes", "scene#{index}.json"))
      relative = "scenes/scene#{index}.json"
      Scene.new({"format_version" => 1, "name" => "Scene #{index}", "entities" => []}).save(project.resolve(relative, folder: "scenes"))
      open(relative)
    end

    def textures
      Dir.glob(File.join(project.path, "assets", "textures", "**", "*")).select { |path| File.file?(path) && File.extname(path).downcase == ".bmp" }.sort.map { |path| path.delete_prefix(project.path + File::SEPARATOR).tr("\\", "/") }
    end
  end
end
