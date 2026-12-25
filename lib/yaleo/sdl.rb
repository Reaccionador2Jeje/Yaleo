require "fiddle"
require "fiddle/import"

module Yaleo
  # SDL3 stable C ABI, loaded only by graphical commands.
  module SDL
    extend Fiddle::Importer
    paths = [ENV["YALEO_SDL3"], File.expand_path("../../zig-out/bin/SDL3.dll", __dir__),
             File.expand_path("../../zig-out/lib/libSDL3.so.0", __dir__),
             "libSDL3.so.0", "libSDL3.so", "SDL3.dll"].compact
    library = paths.lazy.map { |path| Fiddle.dlopen(path) rescue nil }.find(&:itself)
    raise LoadError, "SDL3 3.2+ not found. Install SDL3 or set YALEO_SDL3." unless library
    dlload library
    extern "unsigned char SDL_Init(unsigned int)"
    extern "void SDL_Quit()"
    extern "char* SDL_GetError()"
    extern "unsigned char SDL_CreateWindowAndRenderer(char*, int, int, unsigned long long, void*, void*)"
    extern "void SDL_DestroyWindow(void*)"
    extern "void SDL_DestroyRenderer(void*)"
    extern "unsigned char SDL_SetWindowMinimumSize(void*, int, int)"
    extern "unsigned char SDL_SetRenderLogicalPresentation(void*, int, int, int)"
    extern "unsigned char SDL_RenderCoordinatesFromWindow(void*, float, float, void*, void*)"
    extern "unsigned char SDL_SetRenderDrawColor(void*, unsigned char, unsigned char, unsigned char, unsigned char)"
    extern "unsigned char SDL_RenderClear(void*)"
    extern "unsigned char SDL_RenderPresent(void*)"
    extern "unsigned char SDL_RenderFillRect(void*, void*)"
    extern "unsigned char SDL_RenderRect(void*, void*)"
    extern "unsigned char SDL_RenderLine(void*, float, float, float, float)"
    extern "unsigned char SDL_RenderDebugText(void*, float, float, char*)"
    extern "unsigned char SDL_SetRenderScale(void*, float, float)"
    extern "unsigned char SDL_SetRenderClipRect(void*, void*)"
    extern "unsigned char SDL_RenderGeometry(void*, void*, void*, int, void*, int)"
    extern "unsigned char SDL_PollEvent(void*)"
    extern "void* SDL_GetKeyboardState(void*)"
    extern "unsigned int SDL_GetMouseState(void*, void*)"
    extern "unsigned char SDL_StartTextInput(void*)"
    extern "unsigned char SDL_StopTextInput(void*)"
    extern "void SDL_Delay(unsigned int)"
    extern "void* SDL_LoadBMP(char*)"
    extern "void* SDL_CreateTextureFromSurface(void*, void*)"
    extern "void SDL_DestroySurface(void*)"
    extern "void SDL_DestroyTexture(void*)"
    extern "unsigned char SDL_RenderTextureRotated(void*, void*, void*, void*, double, void*, int)"

    SCANS = {left: 80, right: 79, up: 82, down: 81, jump: 44, a: 4, d: 7, w: 26, s: 22,
             q: 20, e: 8, z: 29, y: 28, n: 17, enter: 40, escape: 41, backspace: 42, delete: 76,
             f5: 62, f6: 63, ctrl: 224, rctrl: 228, shift: 225, rshift: 229}.freeze

    class Window
      attr_reader :width, :height, :mouse, :pressed, :held, :clicked, :down, :text, :quit, :window

      def initialize(title, width = 1280, height = 720)
        @width, @height = width, height
        raise SDL.SDL_GetError.to_s if SDL.SDL_Init(0x20) == 0
        w, r = [0].pack("J"), [0].pack("J")
        if SDL.SDL_CreateWindowAndRenderer(title, width, height, 0x20, w, r) == 0
          error = SDL.SDL_GetError.to_s
          SDL.SDL_Quit
          raise error
        end
        @window = Fiddle::Pointer.new(w.unpack1("J"))
        @renderer = Fiddle::Pointer.new(r.unpack1("J"))
        SDL.SDL_SetWindowMinimumSize(@window, [width, 960].min, [height, 540].min)
        check(SDL.SDL_SetRenderLogicalPresentation(@renderer, width, height, 2))
        @textures, @held, @down = {}, {}, false
        @event = Fiddle::Pointer.malloc(128, Fiddle::RUBY_FREE)
        @quit = false
      end

      def poll
        @text = ""
        while SDL.SDL_PollEvent(@event) != 0
          type = @event[0,4].unpack1("L")
          @quit = true if type == 0x100
          if type == 0x303
            offset = Fiddle::SIZEOF_VOIDP == 8 ? 24 : 20
            address = @event[offset,Fiddle::SIZEOF_VOIDP].unpack1("J")
            @text << Fiddle::Pointer.new(address).to_s.force_encoding("UTF-8").scrub if address != 0
          end
        end
        count = [0].pack("i")
        state = SDL.SDL_GetKeyboardState(count)
        size = count.unpack1("i")
        current = SCANS.transform_values { |scan| scan < size && state[scan,1].unpack1("C") != 0 }
        current[:ctrl] ||= current[:rctrl]
        current[:shift] ||= current[:rshift]
        @pressed = current.select { |key, value| value && !@held[key] }
        @held = current
        x,y = [0.0].pack("f"), [0.0].pack("f")
        mask = SDL.SDL_GetMouseState(x, y)
        rx, ry = [0.0].pack("f"), [0.0].pack("f")
        SDL.SDL_RenderCoordinatesFromWindow(@renderer, x.unpack1("f"), y.unpack1("f"), rx, ry)
        @mouse = [rx.unpack1("f"), ry.unpack1("f")]
        now = mask & 1 != 0
        @clicked = now && !@down
        @down = now
      end

      def controls
        {left: held[:left] || held[:a], right: held[:right] || held[:d],
         up: held[:up] || held[:w], down: held[:down] || held[:s], jump: held[:jump]}
      end
      def start_text = SDL.SDL_StartTextInput(@window)
      def stop_text = SDL.SDL_StopTextInput(@window)

      def check(result)
        raise SDL.SDL_GetError.to_s if result == 0
        result
      end

      def rgb(color)
        return color if color.is_a?(Array)
        color.delete_prefix("#").scan(/../).map { |str| str.to_i(16) } + [255]
      end

      def color(value)
        values = rgb(value)
        SDL.SDL_SetRenderDrawColor(@renderer, *values.first(3), values[3] || 255)
      end

      def clear(value)
        color(value)
        check(SDL.SDL_RenderClear(@renderer))
      end

      def rect(x,y,w,h,value, border: false)
        return if w <= 0 || h <= 0
        color(value)
        data = [x,y,w,h].pack("f4")
        border ? SDL.SDL_RenderRect(@renderer, data) : SDL.SDL_RenderFillRect(@renderer, data)
      end

      def line(x1,y1,x2,y2,value)
        color(value)
        SDL.SDL_RenderLine(@renderer,x1,y1,x2,y2)
      end

      def label(x,y,value,ink = "#202830", scale: 1.5)
        color(ink)
        SDL.SDL_SetRenderScale(@renderer,scale,scale)
        ascii = value.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").encode("ASCII", invalid: :replace, undef: :replace, replace: "?")
        SDL.SDL_RenderDebugText(@renderer, x / scale, y / scale, ascii.gsub("\0","?"))
      ensure
        SDL.SDL_SetRenderScale(@renderer,1.0,1.0)
      end

      def clip(rect = nil)
        SDL.SDL_SetRenderClipRect(@renderer, rect ? rect.map(&:to_i).pack("i4") : nil)
      end

      def polygon(points, value)
        return if points.length < 3
        rgba = rgb(value).first(3).map { |v| v / 255.0 } + [1.0]
        vertices = points.flat_map { |point| point + rgba + [0.0,0.0] }.pack("f*")
        indices = (1...points.length-1).flat_map { |i| [0,i,i+1] }
        check(SDL.SDL_RenderGeometry(@renderer,nil,vertices,points.length,indices.pack("i*"),indices.length))
      end

      def texture(path,x,y,w,h,angle)
        unless @textures.key?(path)
          surface = SDL.SDL_LoadBMP(path)
          if surface.null?
            @textures[path] = nil
          else
            result = SDL.SDL_CreateTextureFromSurface(@renderer,surface)
            SDL.SDL_DestroySurface(surface)
            @textures[path] = result.null? ? nil : result
          end
        end
        image = @textures[path]
        return false unless image
        SDL.SDL_RenderTextureRotated(@renderer,image,nil,[x,y,w,h].pack("f4"),angle,nil,0) != 0
      end

      def present = check(SDL.SDL_RenderPresent(@renderer))
      def close
        @textures.each_value { |image| SDL.SDL_DestroyTexture(image) if image }
        SDL.SDL_DestroyRenderer(@renderer)
        SDL.SDL_DestroyWindow(@window)
        SDL.SDL_Quit
      end
    end
  end
end
