module Yaleo
  # A camera maps world units to the editor's clipped viewport.
  class View
    attr_reader :bounds, :dimension
    attr_accessor :zoom, :yaw, :pitch, :offset_x, :offset_y

    def initialize(bounds, dimension)
      @bounds, @dimension = bounds, dimension
      @zoom, @yaw, @pitch, @offset_x, @offset_y = 1.0, -0.55, 0.55, 0, 0
      @hits = []
    end

    def scale
      width, height = bounds[2], bounds[3]
      [width / 1280.0, height / 720.0].min * zoom
    end

    def screen(x,y)
      [bounds[0]+bounds[2]/2.0+(x-640+offset_x)*scale,
       bounds[1]+bounds[3]/2.0+(y-360+offset_y)*scale]
    end

    def world(x,y)
      [(x-bounds[0]-bounds[2]/2.0)/scale+640-offset_x,
       (y-bounds[1]-bounds[3]/2.0)/scale+360-offset_y]
    end

    def project(point)
      x,y,z = point
      cx = x*Math.cos(yaw) - z*Math.sin(yaw)
      cz = x*Math.sin(yaw) + z*Math.cos(yaw)
      cy = y*Math.cos(pitch) - cz*Math.sin(pitch)
      depth = y*Math.sin(pitch) + cz*Math.cos(pitch)
      [bounds[0]+bounds[2]/2.0+(cx+offset_x)*scale, bounds[1]+bounds[3]/2.0+(cy+offset_y)*scale, depth]
    end

    def inside?(x,y)
      bx,by,bw,bh = bounds
      x.between?(bx,bx+bw) && y.between?(by,by+bh)
    end

    def grid(window)
      if dimension == "2d"
        left,top = world(bounds[0],bounds[1])
        right,bottom = world(bounds[0]+bounds[2],bounds[1]+bounds[3])
        step = zoom < 0.6 ? 128 : 64
        (left.floor.div(step)*step).step(right.ceil,step) { |x| window.line(*screen(x,top),*screen(x,bottom),"#526070") }
        (top.floor.div(step)*step).step(bottom.ceil,step) { |y| window.line(*screen(left,y),*screen(right,y),"#526070") }
      else
        (-640..640).step(80) do |i|
          window.line(*project([i,50,-640]).first(2),*project([i,50,640]).first(2),"#87949D")
          window.line(*project([-640,50,i]).first(2),*project([640,50,i]).first(2),"#87949D")
        end
      end
    end

    def render(window,scene,project: nil,selected: nil,editing: false)
      window.rect(*bounds,scene.data["background"])
      window.clip(bounds)
      grid(window) if editing
      @hits = []
      if dimension == "3d"
        draw3d(window,scene,selected)
      else
        scene.entities.each do |entity|
          next unless entity["visible"] || (editing && entity["id"] == selected)
          draw2d(window,entity,project)
          outline(window,@hits.last[1]) if entity["id"] == selected
        end
      end
    ensure
      window.clip
    end

    def hit(x,y)
      return unless inside?(x,y)
      @hits.reverse.find { |_, b| x.between?(b[0],b[0]+b[2]) && y.between?(b[1],b[1]+b[3]) }&.first
    end

    def outline(window,rect)
      x,y,w,h = rect
      window.rect(x-2,y-2,w+4,h+4,"#F7E37D",border: true)
      [[x,y],[x+w,y],[x,y+h],[x+w,y+h]].each { |px,py| window.rect(px-3,py-3,6,6,"#F7E37D") }
    end

    def draw2d(window,entity,project)
      cx,cy = screen(*entity["position"].first(2))
      w,h = entity["size"].first(2).map { |size| size*scale }
      angle = entity["rotation"][2]
      rotate = lambda do |x,y|
        radians = angle*Math::PI/180
        [cx+x*Math.cos(radians)-y*Math.sin(radians),cy+x*Math.sin(radians)+y*Math.cos(radians)]
      end
      points = if entity["kind"] == "circle"
                 24.times.map { |i| a=i*Math::PI/12; rotate.call(Math.cos(a)*w/2,Math.sin(a)*h/2) }
               else
                 [[-w/2,-h/2],[w/2,-h/2],[w/2,h/2],[-w/2,h/2]].map { |x,y| rotate.call(x,y) }
               end
      textured = false
      if project && !entity["texture"].empty?
        begin
          file = project.resolve(entity["texture"],folder: "assets")
          textured = window.texture(file,cx-w/2,cy-h/2,w,h,angle) if File.file?(file)
        rescue ArgumentError, SystemCallError
          # Missing or unsafe textures render as the underlying shape.
        end
      end
      unless textured
        window.polygon(points,entity["color"])
        points.each_with_index { |p,i| window.line(*p,*points[(i+1)%points.length],"#344050") }
      end
      @hits << [entity["id"], bounding(points)]
    end

    def bounding(points)
      xs,ys = points.map(&:first),points.map { |p| p[1] }
      [xs.min,ys.min,xs.max-xs.min,ys.max-ys.min]
    end

    def mesh(entity)
      sx,sy,sz = entity["size"].map { |v| v/2.0 }
      if entity["kind"] == "pyramid"
        [[[-sx,sy,-sz],[sx,sy,-sz],[sx,sy,sz],[-sx,sy,sz],[0,-sy,0]],[[0,1,2,3],[0,1,4],[1,2,4],[2,3,4],[3,0,4]]]
      else
        [[[-sx,-sy,-sz],[sx,-sy,-sz],[sx,sy,-sz],[-sx,sy,-sz],[-sx,-sy,sz],[sx,-sy,sz],[sx,sy,sz],[-sx,sy,sz]],
         [[0,1,2,3],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]]
      end
    end

    def rotate3d(vertex,angles)
      x,y,z = vertex
      ax,ay,az = angles.map { |a| a*Math::PI/180 }
      y,z = y*Math.cos(ax)-z*Math.sin(ax), y*Math.sin(ax)+z*Math.cos(ax)
      x,z = x*Math.cos(ay)+z*Math.sin(ay), -x*Math.sin(ay)+z*Math.cos(ay)
      x,y = x*Math.cos(az)-y*Math.sin(az), x*Math.sin(az)+y*Math.cos(az)
      [x,y,z]
    end

    def draw3d(window,scene,selected)
      faces = []
      entities = scene.entities.select { |e| e["visible"] }
      entities.each do |entity|
        vertices,indices = mesh(entity)
        projected = vertices.map do |vertex|
          point = rotate3d(vertex,entity["rotation"]).zip(entity["position"]).map { |a,b| a+b }
          project(point)
        end
        @hits << [entity["id"], bounding(projected), projected.sum { |p| p[2] }/projected.size]
        indices.each_with_index do |indices_for_face,index|
          points = indices_for_face.map { |i| projected[i] }
          depth = points.sum { |v| v[2] } / points.size
          base = window.rgb(entity["color"])
          shade = [0.72,0.82,1.0,0.78,0.63,0.9][index]
          faces << [depth,points.map { |p| p.first(2) },base.first(3).map { |v| (v*shade).round }]
        end
      end
      faces.sort_by(&:first).reverse_each do |_,points,color|
        window.polygon(points,color)
        points.each_with_index { |p,i| window.line(*p,*points[(i+1)%points.length],"#424B55") }
      end
      @hits.sort_by! { |hit| [scene.find(hit[0])["kind"] == "plane" ? 0 : 1, -hit[2]] }
      hit = @hits.find { |id,*| id == selected }
      outline(window,hit[1]) if hit
    end
  end
end
