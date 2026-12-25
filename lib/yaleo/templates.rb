require_relative "scene"

module Yaleo
  module Templates
    module_function

    def build(type)
      scene = Scene.new
      case type
      when "platformer"
        scene.data["background"] = "#89C4D9"
        scene.add("rectangle", name: "Hero", position: [140, 450, 0], size: [44, 56, 1], controller: "platformer", body: "dynamic", color: "#397AB9")
        [[640, 650, 1280], [360, 550, 220], [660, 470, 240], [960, 390, 230]].each_with_index do |(x,y,w), i|
          scene.add("rectangle", name: "Platform #{i+1}", position: [x,y,0], size: [w,28,1], body: "static", color: "#557C4B")
        end
        [[360,500], [660,420], [955,340]].each_with_index do |(x,y), i|
          scene.add("circle", name: "Coin #{i+1}", position: [x,y,0], size: [30,30,1], body: "trigger", color: "#F4BD47", rules: collect_rules)
        end
        scene.add("rectangle", name: "Goal", position: [1180,600,0], size: [45,65,1], color: "#9475C8", body: "trigger", rules: [{"event"=>"touch","action"=>"win"}])
        scene.add("rectangle", name: "Puddle", position: [790,622,0], size: [120,26,1], color: "#DB6565", body: "trigger", rules: [{"event"=>"touch","action"=>"restart"}])
      when "collect3d"
        scene.data["background"] = "#D4E0E7"
        scene.add("plane", name: "Garden", position: [0, 45, 0], size: [740, 8, 740], color: "#86AD79")
        scene.add("cube", name: "Explorer", position: [0, 0, 0], size: [64, 64, 64], controller: "topdown", color: "#4C9CD6")
        [[-200,-150], [200,-180], [-130,170], [210,190]].each_with_index do |(x,z), i|
          scene.add("pyramid", name: "Crystal #{i+1}", position: [x,0,z], size: [45,60,45], color: "#E7AC3D", body: "trigger", rules: collect_rules)
        end
        scene.add("cube", name: "Goal", position: [0,0,-310], size: [72,72,72], color: "#9D83C8", rules: [{"event"=>"touch","action"=>"win"}])
        scene.add("cube", name: "Rock", position: [120,0,40], size: [70,80,100], color: "#8B8E9A", body: "static")
      when "blank"
        # Empty canvas.
      else
        raise ArgumentError, "Template must be blank, platformer or collect3d"
      end
      scene
    end

    def collect_rules
      [{"event"=>"touch","action"=>"score","value"=>1}, {"event"=>"touch","action"=>"hide"}]
    end

    def create(path, name:, type:, dimension: nil)
      scene = build(type)
      expected = type == "collect3d" ? "3d" : "2d"
      raise ArgumentError, "Template dimension must be #{expected}" if type != "blank" && dimension && dimension != expected
      project = Project.create(path, name: name, dimension: dimension || expected)
      scene.save(project.main_scene)
      project
    end
  end
end
