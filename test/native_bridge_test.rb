require "minitest/autorun"
require_relative "../lib/yaleo"
require_relative "../lib/yaleo/native"

class NativeBridgeTest < Minitest::Test
  def test_native_runtime
    scene = Yaleo::Scene.new
    scene.add("rectangle",controller: "topdown")
    scene.add("circle",rules: Yaleo::Templates.collect_rules)
    runtime = Yaleo::Runtime.new(scene,native: Yaleo::Native)
    runtime.update(0.02)
    assert_equal 1,runtime.score
    assert_equal 2,Yaleo::Native.entity_count
    entity = Yaleo::Native.create_entity
    Yaleo::Native.set_position(entity,3,5,8)
    assert_equal [3.0,5.0,8.0],Yaleo::Native.position(entity)
    assert Yaleo::Native.destroy_entity(entity)
    assert_raises(ArgumentError) { Yaleo::Native.position(entity) }
  end
end
