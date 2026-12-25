require "minitest/autorun"
require "tmpdir"
require_relative "../lib/yaleo"
require_relative "../lib/yaleo/view"

class RuntimeTest < Minitest::Test
  def test_play_isolated_and_collect_once
    scene = Yaleo::Scene.new
    scene.add("rectangle",controller: "topdown",position: [80,80,0],size: [20,20,1])
    coin = scene.add("circle",position: [80,80,0],size: [20,20,1],rules: Yaleo::Templates.collect_rules)
    game = Yaleo::Runtime.new(scene)
    3.times { game.update(0.05) }
    assert_equal 1, game.score
    assert scene.find(coin["id"])["visible"]
    refute game.scene.find(coin["id"])["visible"]
    game.reset
    assert_equal 0, game.score
    assert game.scene.find(coin["id"])["visible"]
  end

  def test_platformer_lands_and_jumps
    scene = Yaleo::Scene.new
    scene.add("rectangle",controller: "platformer",body: "dynamic",position: [100,50,0],size: [40,40,1])
    scene.add("rectangle",body: "static",position: [100,200,0],size: [200,20,1])
    game = Yaleo::Runtime.new(scene)
    120.times { game.update(1.0/60) }
    assert_in_delta 170,game.player["position"][1],0.001
    game.update(1.0/60,{jump: true})
    assert_operator game.player["position"][1], :<, 170
  end

  def test_3d_moves_in_ground_plane
    game = Yaleo::Runtime.new(Yaleo::Templates.build("collect3d"),dimension: "3d")
    game.update(0.1,{up: true})
    assert_operator game.player["position"][2], :<, 0
    assert_equal 0,game.player["position"][1]
  end

  def test_win_and_restart_rules
    scene = Yaleo::Scene.new
    scene.add("rectangle",controller: "topdown")
    scene.add("circle",rules: [{"event"=>"touch","action"=>"win"}])
    game = Yaleo::Runtime.new(scene)
    game.update(0.1)
    assert_equal :won,game.status
    game.reset
    assert_equal :playing,game.status
  end

  def test_scene_transition_preserves_score
    Dir.mktmpdir do |dir|
      project = Yaleo::Project.create(File.join(dir,"game"),name: "Rooms")
      second = Yaleo::Scene.new
      second.save(project.resolve("scenes/second.json",folder: "scenes"))
      first = Yaleo::Scene.new
      first.add("rectangle",controller: "topdown")
      first.add("circle",rules: [{"event"=>"touch","action"=>"score","value"=>4},{"event"=>"touch","action"=>"scene","value"=>"scenes/second.json"}])
      game = Yaleo::Runtime.new(first,project: project)
      game.update(0.1)
      assert_equal "scenes/second.json",game.scene_path
      assert_equal 4,game.score
      assert_empty game.entities
    end
  end

  def test_undo_redo_save_and_path_validation
    Dir.mktmpdir do |dir|
      project = Yaleo::Project.create(File.join(dir,"game"),name: "Build")
      workspace = Yaleo::Workspace.new(project)
      entity = workspace.add("circle")
      assert workspace.dirty?
      workspace.change { workspace.selected["position"][0] = 42 }
      assert_equal 42,workspace.selected["position"][0]
      workspace.undo
      assert_equal 0,workspace.selected["position"][0]
      workspace.redo
      assert_equal 42,workspace.selected["position"][0]
      workspace.save
      refute workspace.dirty?
      assert_equal 42,Yaleo::Scene.load(project.main_scene).find(entity["id"])["position"][0]
      assert_raises(ArgumentError) { project.resolve("scenes/../../other.json",folder: "scenes") }
      workspace.create_scene
      assert_equal 2,workspace.scenes.size
    end
  end

  def test_invalid_object_rejected
    scene = Yaleo::Scene.new
    assert_raises(ArgumentError) { scene.add("rectangle",size: [0,20,1]) }
    assert_raises(ArgumentError) { scene.add("circle",rules: [{"event"=>"touch","action"=>"ruby"}]) }
  end

  def test_camera_inverse_and_projection
    view = Yaleo::View.new([228,88,790,550],"2d")
    point = view.world(*view.screen(150,430))
    assert_in_delta 150,point[0],0.0001
    assert_in_delta 430,point[1],0.0001
    assert_equal 3,view.project([5,10,20]).length
  end
end
