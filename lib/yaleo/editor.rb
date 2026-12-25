require_relative "workspace"
require_relative "runtime"
require_relative "templates"
require_relative "view"

module Yaleo
  class Editor
    WIDTH = 1280
    HEIGHT = 720
    CANVAS = [228,88,790,550].freeze
    BG = "#D7DBDD"
    PANEL = "#EFF0F0"
    INK = "#25323D"
    ACCENT = "#387BAB"
    BORDER = "#A9B0B5"
    RULES = ["None","Collect +1","Win","Restart","Welcome","Move right","Next scene"].freeze

    def initialize(project, native: nil)
      @workspace = Workspace.new(project)
      @dimension = project.data.dig("settings","dimension")
      @view = View.new(CANVAS,@dimension)
      @native = native
      @message = "Add an object, then press Play to try your game."
      @scroll = 0
      @field = nil
      @runtime = nil
      @drag = nil
      @running = true
    end

    def run(window, frames: nil)
      @window = window
      last = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      count = 0
      while @running
        now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        elapsed = now-last
        last = now
        window.poll
        break if window.quit
        handle_keys
        handle_drag
        @runtime&.update(elapsed,window.controls)
        render
        window.present
        count += 1
        break if frames && count >= frames
        SDL.SDL_Delay(8)
      end
      finish_field
      @workspace.save if @workspace.dirty?
    end

    def scene = @workspace.scene
    def selected = @workspace.selected
    def playing? = !@runtime.nil?
    def note(text) = @message = text

    def safe
      yield
    rescue StandardError => error
      note(error.message)
    end

    def button(x,y,w,h,title,active: false,enabled: true,&action)
      hovered = hit?(x,y,w,h)
      color = active ? ACCENT : (enabled && hovered ? "#F9FBFC" : "#E5E8EA")
      @window.rect(x,y,w,h,color)
      @window.rect(x,y,w,h,active ? ACCENT : BORDER,border: true)
      @window.label(x+7,y+(h-12)/2,title.to_s[0,[(w-12)/12,0].max],active ? "#FFFFFF" : (enabled ? INK : "#858D94"))
      safe(&action) if enabled && hovered && @window.clicked && !@click_used && action
      @click_used = true if hovered && @window.clicked
    end

    def hit?(x,y,w,h)
      mx,my = @window.mouse
      mx >= x && mx < x+w && my >= y && my < y+h
    end

    def text_field(y,label,value,&action)
      @window.label(1030,y+6,label,INK,scale: 1.0)
      active = @field && @field[:label] == label
      button(1093,y,177,24,active ? @field[:text] + "|" : value,active: active,enabled: !playing?) do
        finish_field if @field
        @field = {label: label,text: value.to_s,action: action, fresh: true}
        @window.start_text
      end
    end

    def finish_field(cancel: false)
      return unless @field
      field = @field
      @field = nil
      @window.stop_text
      safe { field[:action].call(field[:text]) } unless cancel
    end

    def edit_value(key,value,index: nil)
      return unless selected
      @workspace.change do
        index ? selected[key][index] = value : selected[key] = value
      end
    end

    def cycle(key,values)
      edit_value(key, values[((values.index(selected[key]) || -1)+1)%values.size])
    end

    def handle_keys
      pressed,held = @window.pressed,@window.held
      if @field
        unless @window.text.empty?
          @field[:text] = "" if @field.delete(:fresh)
          @field[:text] = (@field[:text]+@window.text)[0,100]
        end
        if pressed[:backspace]
          @field.delete(:fresh)
          @field[:text] = @field[:text][0...-1]
        end
        finish_field if pressed[:enter]
        finish_field(cancel: true) if pressed[:escape]
        return
      end
      if pressed[:f5]
        playing? ? stop : play
      elsif pressed[:f6] && playing?
        @runtime.reset
      elsif pressed[:escape] && playing?
        stop
      end
      return if playing?
      safe do
        @workspace.save && note("Scene saved.") if held[:ctrl] && pressed[:s]
        @workspace.undo if held[:ctrl] && pressed[:z]
        @workspace.redo if held[:ctrl] && pressed[:y]
        @workspace.duplicate if held[:ctrl] && pressed[:d]
        @workspace.delete if pressed[:delete]
        @view.yaw -= 0.06 if @dimension == "3d" && held[:q]
        @view.yaw += 0.06 if @dimension == "3d" && held[:e]
      end
    end

    def play
      finish_field
      @runtime = Runtime.new(scene,dimension: @dimension,project: @workspace.project,scene_path: @workspace.relative_path,native: @native)
      @drag = nil
      note("Play mode: arrows / WASD, Space to jump. Esc to stop.")
    end

    def stop
      @runtime = nil
      note("Play stopped. Your original scene is unchanged.")
    end

    def add(kind)
      x,y = @view.world(CANVAS[0]+CANVAS[2]/2.0,CANVAS[1]+CANVAS[3]/2.0)
      pos = @dimension == "3d" ? [0,0,0] : [x,y,0]
      @workspace.add(kind,position: pos)
      @scroll = [scene.entities.size-21,0].max
      note("Object added. Drag it or edit its properties.")
    end

    def handle_drag
      return if playing?
      if @window.clicked && @view.inside?(*@window.mouse)
        finish_field
        id = @view.hit(*@window.mouse)
        @workspace.select(id)
        if selected
          @workspace.remember
          @drag = [@window.mouse.dup,selected["position"].dup]
        end
      end
      if @drag && @window.down && selected
        old_mouse,old_position = @drag
        dx,dy = @window.mouse.zip(old_mouse).map { |a,b| (a-b)/@view.scale }
        if @dimension == "3d"
          # Drag in the ground plane, preserving height.
          c,s = Math.cos(@view.yaw),Math.sin(@view.yaw)
          dz = -dy/Math.sin(@view.pitch)
          selected["position"][0] = (old_position[0]+dx*c+dz*s).round.clamp(-100_000,100_000)
          selected["position"][2] = (old_position[2]-dx*s+dz*c).round.clamp(-100_000,100_000)
        else
          selected["position"][0] = (old_position[0]+dx).round.clamp(-100_000,100_000)
          selected["position"][1] = (old_position[1]+dy).round.clamp(-100_000,100_000)
        end
      elsif !@window.down
        @drag = nil
      end
    end

    def render
      @click_used = false
      @window.clear(BG)
      @window.rect(0,0,WIDTH,31,"#35424D")
      @window.label(12,9,"YALEO   /   #{@workspace.project.name[0,65]}","#FFFFFF")
      @window.label(1022,9,"#{@dimension.upcase}  |  #{Yaleo::VERSION}","#E4E9ED")
      @window.rect(0,31,WIDTH,53,PANEL)
      button(10,40,76,32,"Save",enabled: !playing?) { finish_field; @workspace.save; note("Scene saved.") }
      button(92,40,72,32,"Undo",enabled: !playing?) { finish_field; @workspace.undo }
      button(170,40,72,32,"Redo",enabled: !playing?) { finish_field; @workspace.redo }
      button(250,40,112,32,"Duplicate",enabled: selected && !playing?) { finish_field; @workspace.duplicate }
      button(368,40,94,32,"Delete",enabled: selected && !playing?) { finish_field; @workspace.delete }
      button(480,40,92,32,playing? ? "Stop" : "Play",active: playing?) { playing? ? stop : play }
      button(578,40,108,32,"Restart",enabled: playing?) { @runtime.reset }
      button(704,40,76,32,"Zoom -") { @view.zoom = [@view.zoom/1.2,0.3].max }
      button(786,40,76,32,"Zoom +") { @view.zoom = [@view.zoom*1.2,3.0].min }
      button(868,40,72,32,"Reset") { @view.zoom = 1; @view.offset_x = @view.offset_y = 0 }
      @window.label(962,51,playing? ? "PLAY TEST" : (@workspace.dirty? ? "UNSAVED" : "EDIT MODE"),INK)
      hierarchy
      @view.render(@window,playing? ? @runtime.scene : scene,project: @workspace.project,selected: playing? ? nil : @workspace.selected_id,editing: !playing?)
      if playing?
        @window.rect(234,94,210,28,"#25323D")
        @window.label(243,102,"Score: #{@runtime.score}","#FFFFFF")
        @window.rect(430,330,380,65,"#25323D") if @runtime.status == :won
        @window.label(462,350,"YOU WIN! Restart or Stop.","#FFFFFF",scale: 2.0) if @runtime.status == :won
        @window.label(240,614,@runtime.message[0,60],"#FFFFFF") unless @runtime.message.empty?
      end
      inspector
      @window.rect(0,644,WIDTH,50,PANEL)
      @window.label(10,651,"Add:",INK)
      kinds = @dimension == "3d" ? %w[cube pyramid plane] : %w[rectangle circle sprite]
      kinds.each_with_index { |kind,i| button(68+i*135,648,129,36,kind.capitalize,enabled: !playing?) { finish_field; add(kind) } }
      button(490,648,130,36,"New scene",enabled: !playing?) { finish_field; @workspace.create_scene; @scroll=0; note("Created scene.") }
      button(626,648,110,36,"Next scene",enabled: !playing?) do
        finish_field
        @workspace.save if @workspace.dirty?
        paths = @workspace.scenes
        @workspace.open(paths[(paths.index(@workspace.relative_path).to_i+1)%paths.length])
        @scroll = 0
      end
      @window.label(754,660,@dimension == "3d" ? "Q / E: orbit view" : "Drag objects to move them",INK)
      @window.rect(0,694,WIDTH,26,"#35424D")
      @window.label(10,702,@message.to_s[0,116],"#FFFFFF",scale: 1.0)
    end

    def hierarchy
      @window.rect(0,88,222,550,PANEL)
      @window.label(12,100,"SCENE OBJECTS",INK)
      @window.label(12,121,scene.name[0,24],INK,scale: 1.0)
      button(10,140,96,22,"Up",enabled: @scroll.positive?) { @scroll=[@scroll-10,0].max }
      button(112,140,96,22,"Down",enabled: @scroll+21<scene.entities.size) { @scroll+=10 }
      scene.entities.slice(@scroll,21).to_a.each_with_index do |entity,i|
        button(10,166+i*21,202,20,entity["name"],active: entity["id"] == @workspace.selected_id,enabled: !playing?) do
          finish_field
          @workspace.select(entity["id"])
        end
      end
      @window.label(12,615,"#{scene.entities.size} objects",INK,scale: 1.0)
    end

    def inspector
      @window.rect(1024,88,256,550,PANEL)
      @window.label(1034,100,"PROPERTIES",INK)
      unless selected && !playing?
        @window.label(1034,133,playing? ? "Game is running." : "Select an object.",INK)
        return
      end
      e = selected
      text_field(127,"Name",e["name"]) { |v| edit_value("name",v) }
      y = 158
      %w[position size rotation].each do |key|
        axes = @dimension == "3d" ? [0,1,2] : (key == "rotation" ? [2] : [0,1])
        axes.each do |axis|
          field = "#{key[0,3].capitalize} #{"XYZ"[axis]}"
          text_field(y,field,e[key][axis].round(2).to_s) { |v| edit_value(key,Float(v),index: axis) }
          y += 26
        end
      end
      button(1032,y+2,238,26,"Color: #{e["color"]}") { cycle("color",Scene::COLORS) }
      @window.rect(1244,y+7,17,15,e["color"])
      y += 31
      button(1032,y,238,26,"Body: #{e["body"]}") { cycle("body",Scene::BODIES) }
      y += 29
      controllers = @dimension == "3d" ? %w[none topdown] : Scene::CONTROLLERS
      button(1032,y,238,26,"Control: #{e["controller"]}") do
        finish_field
        @workspace.change do
          e["controller"] = controllers[((controllers.index(e["controller"]) || -1)+1)%controllers.size]
          e["body"] = "dynamic" if e["controller"] == "platformer"
        end
      end
      y += 29
      button(1032,y,238,26,e["visible"] ? "Visible: yes" : "Visible: no") { edit_value("visible",!e["visible"]) }
      y += 30
      pattern = rule_presets.index(e["rules"]) || -1
      button(1032,y,238,26,"Rule: #{pattern >= 0 ? RULES[pattern] : "Custom"}") do
        edit_value("rules",rule_presets[(pattern+1)%RULES.length])
      end
      y += 30
      if @dimension == "2d"
        button(1032,y,238,26,"Texture: #{e["texture"].empty? ? "none" : File.basename(e["texture"])}") { cycle("texture",[""]+@workspace.textures) }
        y += 29
        text_field(y,"Speed",e["speed"]) { |v| edit_value("speed",Float(v)) }
        y += 26
        text_field(y,"Jump",e["jump"]) { |v| edit_value("jump",Float(v)) }
        y += 26
      else
        text_field(y,"Speed",e["speed"]) { |v| edit_value("speed",Float(v)) }
        y += 26
      end
      @window.label(1033,[y+10,620].min,"Click a value to edit it.",INK,scale: 1.0)
    end

    def rule_presets
      paths = @workspace.scenes
      next_path = paths[(paths.index(@workspace.relative_path).to_i+1)%paths.length]
      [
        [], Templates.collect_rules, [{"event"=>"touch","action"=>"win"}],
        [{"event"=>"touch","action"=>"restart"}], [{"event"=>"start","action"=>"message","value"=>"Welcome to my game!"}],
        [{"event"=>"tick","action"=>"move","x"=>1}], [{"event"=>"touch","action"=>"scene","value"=>next_path}]
      ]
    end
  end
end
