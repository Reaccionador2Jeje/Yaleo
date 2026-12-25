require_relative "scene"

module Yaleo
  # Fixed-step simulation; editing never mutates the live game document.
  class Runtime
    STEP = 1.0 / 120
    attr_reader :scene, :score, :status, :message, :elapsed, :dimension, :scene_path

    def initialize(scene, dimension: "2d", project: nil, scene_path: nil, native: nil)
      @dimension, @project, @scene_path, @native = dimension, project, scene_path, native
      @original = scene.copy
      reset
    end

    def reset
      @scene = @original.copy
      @score = 0
      @status = :playing
      @message = ""
      @elapsed = @accumulator = 0.0
      @velocity = {}
      @grounded = {}
      @contacts = {}
      @previous_keys = {}
      @pending_keys = {}
      @pending = nil
      bind_native
      scene.entities.each { |entity| fire(entity, "start") }
      consume_transition
    end

    def entities = scene.entities
    def player = entities.find { |e| e["visible"] && e["controller"] != "none" }

    def bind_native
      return unless @native
      @native.yaleo_reset
      @handles = entities.to_h do |entity|
        handle = @native.create_entity
        @native.set_position(handle, *entity["position"])
        [entity["id"], handle]
      end
    end

    def sync_native
      return unless @native
      entities.each { |entity| @native.set_position(@handles.fetch(entity["id"]), *entity["position"]) }
    end

    def self.overlap?(a, b, dimensions = 2)
      dimensions.times.all? do |axis|
        (a["position"][axis] - b["position"][axis]).abs < (a["size"][axis] + b["size"][axis]) / 2.0
      end
    end

    def overlap?(a,b)
      axes = dimension == "3d" ? 3 : 2
      @native ? @native.overlap?(a,b,axes) : self.class.overlap?(a,b,axes)
    end

    def update(dt, keys = {})
      return unless status == :playing
      return unless dt.is_a?(Numeric) && dt.finite? && dt >= 0
      keys.each { |key, held| @pending_keys[key] = true if held && !@previous_keys[key] }
      @previous_keys = keys.dup
      @accumulator += [dt, 0.1].min
      while @accumulator >= STEP && status == :playing
        @accumulator -= STEP
        pressed = @pending_keys
        @pending_keys = {}
        step(keys, pressed)
      end
      sync_native
    end

    def step(keys, pressed)
      @elapsed += STEP
      solids = entities.select { |e| e["visible"] && e["body"] == "static" }
      entities.each do |entity|
        next unless entity["visible"]
        id = entity["id"]
        velocity = (@velocity[id] ||= [0.0, 0.0, 0.0])
        position = entity["position"]
        controller = entity["controller"]
        horizontal = (keys[:right] ? 1 : 0) - (keys[:left] ? 1 : 0)
        vertical = (keys[:down] ? 1 : 0) - (keys[:up] ? 1 : 0)
        if controller != "none"
          velocity[0] = entity["speed"] * horizontal
          if controller == "topdown"
            velocity[dimension == "3d" ? 2 : 1] = entity["speed"] * vertical
            norm = Math.sqrt(horizontal**2 + vertical**2)
            if norm > 1
              velocity[0] /= norm
              velocity[dimension == "3d" ? 2 : 1] /= norm
            end
          elsif pressed[:jump] && @grounded[id]
            velocity[1] = -entity["jump"]
            @grounded[id] = false
          end
        end
        if entity["body"] == "dynamic" || controller != "none"
          gravity_axis = 1
          if entity["body"] == "dynamic" && controller != "topdown" && dimension == "2d"
            velocity[gravity_axis] += scene.data["gravity"] * STEP
          end
          @grounded[id] = false if controller == "platformer"
          (dimension == "3d" ? [0, 1, 2] : [0, 1]).each do |axis|
            delta = velocity[axis] * STEP
            next if delta.zero?
            position[axis] += delta
            solids.each do |solid|
              next if solid.equal?(entity) || !overlap?(entity, solid)
              extent = (entity["size"][axis] + solid["size"][axis]) / 2.0
              position[axis] = solid["position"][axis] + (delta.positive? ? -extent : extent)
              @grounded[id] = true if axis == 1 && delta.positive?
              velocity[axis] = 0.0
            end
            position[axis] = position[axis].clamp(-100_000, 100_000)
          end
        end
        fire(entity, "tick")
        pressed.each_key { |key| fire(entity, "key", key: key.to_s) }
      end
      hero = player
      if hero
        entities.each do |entity|
          next if entity.equal?(hero) || !entity["visible"]
          id = entity["id"]
          touching = overlap?(hero, entity)
          fire(entity, "touch") if touching && !@contacts[id]
          @contacts[id] = touching
        end
        @pending ||= [:restart] if dimension == "2d" && hero["position"][1] > 2400
      end
      consume_transition
    end

    def fire(entity, event, key: nil)
      entity["rules"].each do |rule|
        next unless rule["event"] == event && (event != "key" || rule["key"] == key)
        case rule["action"]
        when "score" then @score += rule.fetch("value", 1)
        when "hide" then entity["visible"] = false
        when "win" then @status = :won
        when "restart" then @pending ||= [:restart]
        when "scene" then @pending ||= [:scene, rule["value"]]
        when "message" then @message = rule["value"]
        when "move"
          %w[x y z].each_with_index do |axis, index|
            entity["position"][index] = (entity["position"][index] + rule.fetch(axis, 0)).clamp(-100_000, 100_000)
          end
        end
      end
    end

    def consume_transition
      return unless @pending
      type, value = @pending
      @pending = nil
      # A start rule that loads/restarts itself must not recurse forever.
      return if @transitioning
      @transitioning = true
      begin
        if type == :scene
          raise ArgumentError, "Scene transitions need a project" unless @project
          next_scene = Scene.load(@project.resolve(value, folder: "scenes"))
          previous_score = @score
          @original = next_scene
          @scene_path = value
          reset
          @score += previous_score
        else
          reset
        end
      rescue ArgumentError, SystemCallError, JSON::ParserError => e
        @message = "Scene error: #{e.message}"
      ensure
        @transitioning = false
      end
    end
  end
end
