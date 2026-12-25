require_relative "runtime"
require_relative "view"

module Yaleo
  class Player
    def initialize(project,native: nil)
      @project = project
      @scene = Scene.load(project.main_scene)
      @dimension = project.data.dig("settings","dimension")
      @runtime = Runtime.new(@scene,dimension: @dimension,project: project,scene_path: project.data["main_scene"],native: native)
    end

    def run(window,frames: nil)
      view = View.new([0,0,window.width,window.height],@dimension)
      last = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      count = 0
      loop do
        now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        window.poll
        break if window.quit || window.pressed[:escape]
        @runtime.reset if window.pressed[:f6]
        @runtime.update(now-last,window.controls)
        last = now
        if @dimension == "3d"
          view.yaw -= 0.04 if window.held[:q]
          view.yaw += 0.04 if window.held[:e]
        end
        window.clear(@runtime.scene.data["background"])
        view.render(window,@runtime.scene,project: @project)
        window.rect(10,10,180,32,"#25323D")
        window.label(20,20,"Score: #{@runtime.score}","#FFFFFF")
        window.label(20,50,@runtime.message[0,60],"#25323D") unless @runtime.message.empty?
        if @runtime.status == :won
          window.rect(window.width/2-190,window.height/2-35,380,70,"#25323D")
          window.label(window.width/2-155,window.height/2-12,"YOU WIN! F6 to restart","#FFFFFF",scale: 2.0)
        end
        window.present
        count += 1
        break if frames && count >= frames
        SDL.SDL_Delay(8)
      end
    end
  end
end
