require "json"
require "securerandom"
require "tempfile"
require "fileutils"

module Yaleo
  # Scene files remain compatible with empty 0.1 scenes.
  class Scene
    KINDS = %w[rectangle circle sprite cube pyramid plane]
    BODIES = %w[none static dynamic trigger]
    CONTROLLERS = %w[none platformer topdown]
    EVENTS = %w[start tick touch key]
    ACTIONS = %w[score hide win restart move message scene]
    COLORS = %w[#4C9CD6 #F4BD47 #66AB75 #DE6868 #9D83C8 #E8E8EA #4C566A]
    attr_reader :data

    def self.entity(kind = "rectangle", **options)
      raise ArgumentError, "Unknown object type" unless KINDS.include?(kind)
      default_size = %w[cube pyramid plane].include?(kind) ? [80, 80, 80] : [64, 64, 1]
      {
        "id" => SecureRandom.hex(8), "name" => kind.capitalize, "kind" => kind,
        "position" => [0, 0, 0], "size" => default_size, "rotation" => [0, 0, 0],
        "color" => COLORS[0], "body" => "none", "controller" => "none",
        "visible" => true, "texture" => "", "speed" => 260, "jump" => 500, "rules" => []
      }.merge(options.transform_keys(&:to_s))
    end

    def self.load(path)
      new(JSON.parse(File.read(path, encoding: "UTF-8")))
    end

    def initialize(data = {"format_version" => 1, "name" => "Main Scene", "entities" => []})
      raise ArgumentError, "Scene must be an object" unless data.is_a?(Hash)
      @data = JSON.parse(JSON.generate(data))
      raise ArgumentError, "Unsupported scene format" unless @data["format_version"] == 1
      raise ArgumentError, "Scene name is required" unless @data["name"].is_a?(String) && !@data["name"].strip.empty?
      raise ArgumentError, "Entities must be an array" unless @data["entities"].is_a?(Array)
      raise ArgumentError, "Scene is limited to 4096 objects" if @data["entities"].length > 4096
      @data["background"] ||= "#263345"
      @data["gravity"] ||= 1200
      validate_color(@data["background"])
      number(@data["gravity"], 0, 10_000)
      ids = {}
      @data["entities"].map! do |entity|
        raise ArgumentError, "Object must be a record" unless entity.is_a?(Hash)
        kind = entity.fetch("kind", "rectangle")
        normalized = self.class.entity(kind).merge(entity)
        validate_entity(normalized)
        id = normalized["id"]
        raise ArgumentError, "Repeated object ID: #{id}" if ids[id]
        ids[id] = true
        normalized
      end
    end

    def entities = @data["entities"]
    def name = @data["name"]
    def copy = self.class.new(@data)
    def find(id) = entities.find { |entity| entity["id"] == id }

    def add(kind, **options)
      raise ArgumentError, "Scene is full" if entities.length >= 4096
      entity = self.class.entity(kind, **options)
      validate_entity(entity)
      raise ArgumentError, "Repeated ID" if find(entity["id"])
      entities << entity
      entity
    end

    def remove(id)
      entities.reject! { |entity| entity["id"] == id }
    end

    def duplicate(id)
      entity = find(id)
      return unless entity
      duplicate = JSON.parse(JSON.generate(entity))
      duplicate["id"] = SecureRandom.hex(8)
      duplicate["name"] += " copy"
      duplicate["position"][0] += 24
      duplicate["position"][1] += 24
      raise ArgumentError, "Scene is full" if entities.length >= 4096
      validate_entity(duplicate)
      entities << duplicate
      duplicate
    end

    def save(path)
      verified = self.class.new(data)
      FileUtils.mkdir_p(File.dirname(path))
      Tempfile.create([".yaleo-", ".json"], File.dirname(path)) do |file|
        file.write(JSON.pretty_generate(verified.data) + "\n")
        file.flush
        file.fsync
        file.close
        File.rename(file.path, path)
      end
    end

    def validate_entity(entity)
      %w[id name].each do |field|
        raise ArgumentError, "Invalid #{field}" unless entity[field].is_a?(String) && !entity[field].strip.empty? && entity[field].length <= 200
      end
      raise ArgumentError, "Unknown object type" unless KINDS.include?(entity["kind"])
      raise ArgumentError, "Unknown body" unless BODIES.include?(entity["body"])
      raise ArgumentError, "Unknown controller" unless CONTROLLERS.include?(entity["controller"])
      raise ArgumentError, "Invalid visibility" unless [true, false].include?(entity["visible"])
      %w[position size rotation].each do |field|
        vector = entity[field]
        raise ArgumentError, "#{field} needs three numbers" unless vector.is_a?(Array) && vector.length == 3
        vector.each { |value| number(value, field == "size" ? 1 : -100_000, 100_000) }
      end
      validate_color(entity["color"])
      number(entity["speed"], 0, 10_000)
      number(entity["jump"], 0, 10_000)
      raise ArgumentError, "Invalid texture" unless entity["texture"].is_a?(String) && entity["texture"].length <= 300
      rules = entity["rules"]
      raise ArgumentError, "Invalid rules" unless rules.is_a?(Array) && rules.length <= 100
      rules.each do |rule|
        raise ArgumentError, "Invalid event/action" unless rule.is_a?(Hash) && EVENTS.include?(rule["event"]) && ACTIONS.include?(rule["action"])
        raise ArgumentError, "Unknown control key" if rule["event"] == "key" && !%w[left right up down jump].include?(rule["key"])
        case rule["action"]
        when "score" then number(rule.fetch("value", 1), -1_000_000, 1_000_000)
        when "move"
          %w[x y z].each { |axis| number(rule.fetch(axis, 0), -10_000, 10_000) }
        when "message", "scene"
          raise ArgumentError, "Missing rule value" unless rule["value"].is_a?(String) && rule["value"].length <= 300
        end
      end
      true
    end

    def number(value, min, max)
      raise ArgumentError, "Number outside supported range: #{value.inspect}" unless value.is_a?(Numeric) && value.finite? && value.between?(min, max)
    end

    def validate_color(value)
      raise ArgumentError, "Use a color such as #4C9CD6" unless value.is_a?(String) && value.match?(/\A#[0-9a-fA-F]{6}\z/)
    end
  end
end
